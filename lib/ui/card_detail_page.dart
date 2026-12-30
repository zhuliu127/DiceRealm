// ============================================================
// card_detail_page.dart — 角色卡详情（P2-A：可编辑 + 删除 + 导入/导出）
//
// 编辑态语义对齐旧版 `core/store.js` 的 beginEdit / commitEdit / cancelEdit：
//   · 进入编辑 = 深拷贝一份工作副本（`clone()`），原卡一个字都不动
//   · 编辑期间所有改动只落在副本上
//   · 「保存」才 normalize → recalc → 落盘；「取消」直接丢弃副本
//   · 中途返回（系统返回键）也走「放弃」，不会悄悄写回
//
// 撕卡（body='死亡' 或 mental 含「永久疯狂」）的卡**不可编辑**（旧版 v2.1.8
// 同款约束），只能浏览 / 导出 / 删除。
//
// 保存时的撕卡判定与二次确认（硬约束 3）：
//   HP（或上限）归零 → body='死亡'；SAN（或上限）归零 → mental=['永久疯狂']
//   两者都要玩家在弹窗里确认；取消 = 什么都不写、留在编辑态。
// ============================================================

import 'dart:async' show unawaited;
import 'dart:convert' show jsonEncode;

import 'package:flutter/material.dart';

import 'art.dart';
import '../domain/character.dart';
import '../domain/dnd5e/dnd5e_data.dart';
import '../domain/dnd5e/dnd5e_rules.dart';
import '../domain/js_compat.dart';
import '../domain/occupation.dart';
import '../domain/rule_registry.dart' show RuleRegistry;
import '../domain/rules_coc7.dart' show validateBasicInfo;
import '../repo/card_transfer.dart';
import '../repo/character_repo.dart';
import '../repo/avatar_store.dart' show avatarStore;
import '../repo/repo_scope.dart';
import '../theme.dart';
import 'attr_meta.dart';
import 'card_edit/background_editor.dart';
import 'card_edit/basics_editor.dart';
import 'card_edit/dnd5e_editors.dart';
import 'card_edit/skills_editor.dart';
import 'card_edit/status_editor.dart';
import 'card_transfer_io.dart';
import 'card_view.dart';
import 'create/dnd5e/step_dnd5e_attrs.dart';
import 'create/dnd5e/step_dnd5e_background.dart';
import 'create/dnd5e/step_dnd5e_combat.dart';
import 'create/dnd5e/step_dnd5e_gear.dart';
import 'create/steps/step_combat.dart';
import 'create/steps/step_gear.dart';
import 'share_panel.dart';
import 'status_ops.dart';
import 'widgets.dart';
import 'notice.dart';

class CardDetailPage extends StatefulWidget {
  const CardDetailPage({super.key, required this.cardId});

  final String cardId;

  @override
  State<CardDetailPage> createState() => _CardDetailPageState();
}

class _CardDetailPageState extends State<CardDetailPage> {
  /// 编辑中的工作副本（null = 只读态）
  Character? _draft;

  /// 详情页分类标签当前选择（'all' = 全部内容）。
  String _readCategory = 'all';
  String _editCategory = 'all';

  final GlobalKey<StatusEditorState> _statusKey =
      GlobalKey<StatusEditorState>();
  bool _busy = false;

  /// 只读态列表的滚动控制器：顶部 bar 的「分享」按钮靠它滚到页面底部的云分享区。
  final ScrollController _readScroll = ScrollController();

  /// 云分享区的锚点：滚到位后用 `Scrollable.ensureVisible` 精确对齐。
  final GlobalKey _shareKey = GlobalKey();

  @override
  void dispose() {
    _readScroll.dispose();
    super.dispose();
  }

  /// 滚到页面底部的云分享区。
  ///
  /// 只读态是 `ListView(children: …)`，子项**懒构建** —— 分享区在屏幕外时
  /// 根本不在树里，`ensureVisible` 拿不到它的 context。所以分两步：
  ///   1. 先 `jumpTo(maxScrollExtent)` 把最后一段拉出来（懒构建列表的
  ///      maxScrollExtent 是估算值，跳完可能还不够，最多补 4 帧收敛）；
  ///   2. 一旦分享区进入树，用 `Scrollable.ensureVisible` 平滑对齐。
  void _scrollToShare() => _revealShare(4);

  void _revealShare(int attemptsLeft) {
    final BuildContext? ctx = _shareKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
      return;
    }
    if (!_readScroll.hasClients || attemptsLeft <= 0) return;
    _readScroll.jumpTo(_readScroll.position.maxScrollExtent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _revealShare(attemptsLeft - 1);
    });
  }

  bool get _editing => _draft != null;

  void _startEdit(Character card) {
    setState(() {
      _draft = card.clone();
      _editCategory = 'all';
    });
  }

  /// 编辑副本与原卡的差异（点「取消」/系统返回时决定要不要确认）。
  bool get _hasUnsavedChanges {
    final draft = _draft;
    if (draft == null) return false;
    final orig = RepoScope.read(context).get(widget.cardId);
    if (orig == null) return true;
    try {
      return jsonEncode(draft.toJson()) != jsonEncode(orig.toJson());
    } catch (_) {
      return true; // 比不出来就按「有改动」处理，宁可多问一次
    }
  }

  /// ★ 审计 P0-04：取消/系统返回不能静默丢弃整页修改，有改动必须先确认。
  Future<void> _cancelEdit() async {
    if (_draft == null) return;
    if (_hasUnsavedChanges) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('放弃未保存的修改？'),
          content: const Text('当前编辑内容还没有保存，放弃后将无法恢复。'),
          actions: <Widget>[
            TextButton(
              key: const Key('btn_keep_editing'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('继续编辑'),
            ),
            FilledButton(
              key: const Key('btn_discard_edit'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('放弃修改'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() => _draft = null);
  }

  /// 保存：提交暂存 → recalc → 撕卡判定（二次确认）→ normalize+recalc+落盘
  Future<void> _save() async {
    final draft = _draft;
    if (draft == null || _busy) return;
    // ★ P2-15：先占住 _busy 再开对话框/落盘，避免连点两次并发两次保存。
    setState(() => _busy = true);
    _statusKey.currentState?.commitPending();

    final messenger = ScaffoldMessenger.of(context);
    final repo = RepoScope.read(context);

    // ★ P2-15：详情页编辑同样要守 15-90 岁的边界（此前只有建卡向导校验）。
    if (draft.ruleSystemId != Dnd5e.id) {
      final errs = validateBasicInfo(draft);
      if (errs.isNotEmpty) {
        setState(() => _busy = false);
        messenger.showSlot(
          SnackBar(
            content: Text(jsStr(errs.first['text'])),
            backgroundColor: Palette.danger,
          ),
        );
        return;
      }
    } else if (draft.characterName.trim().isEmpty) {
      setState(() => _busy = false);
      messenger.showSlot(
        SnackBar(
          content: const Text('请填写角色姓名'),
          backgroundColor: Palette.danger,
        ),
      );
      return;
    }

    if (draft.ruleSystemId == Dnd5e.id) {
      final original = repo.get(widget.cardId);
      // 允许旧卡只改备注或生命值。变更职业、等级、装备或法术时检查新配置。
      String loadout(Character card) {
        final data = dnd5eData(card);
        return jsonEncode([
          for (final k in [
            'classId',
            'subclassId',
            'level',
            'shieldEquipped',
            'spells',
            'cantrips',
            'raceId',
            'subraceId',
            'baseAttributes',
            'proficiencies',
          ])
            data[k],
          card.raw['armors'],
          card.raw['weapons'],
        ]);
      }

      if (original == null || loadout(original) != loadout(draft)) {
        final error = dndLoadoutError(draft);
        if (error != null) {
          setState(() => _busy = false);
          messenger.showSlot(
            SnackBar(content: Text(error), backgroundColor: Palette.danger),
          );
          return;
        }
      }
    }
    final pending = prepareStatusSave(draft);
    if (pending.hit) {
      final canLive =
          pending.hpDown &&
          !pending.sanDown &&
          !pending.flagged &&
          jsNum(draft.status['maxHP']) > 0;
      final ok = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(canLive ? 'HP 为 0，请确认角色状态' : '保存后角色将被判定撕卡（不可逆）'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final r in pending.reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '· $r',
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                canLive ? '濒死或昏迷的角色可继续存活。仅在确认死亡后撕卡。' : '确定要撕掉这张角色卡吗？',
                style: TextStyle(fontSize: 13, color: Palette.textDim),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('cancel_rip'),
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              child: const Text('取消'),
            ),
            if (canLive)
              TextButton(
                key: const Key('keep_alive'),
                onPressed: () => Navigator.of(ctx).pop('alive'),
                child: const Text('保存为存活'),
              ),
            FilledButton(
              key: const Key('confirm_rip'),
              onPressed: () => Navigator.of(ctx).pop('rip'),
              child: const Text('确认撕卡'),
            ),
          ],
        ),
      );
      // ★ 2.51.8 审计 P2：对话框期间页面可能被销毁。
      if (!mounted) return;
      if (ok != 'rip' && ok != 'alive') {
        setState(() => _busy = false);
        messenger.showSlot(const SnackBar(content: Text('已取消，未保存撕卡判定')));
        return;
      }
      if (ok == 'rip') applyRip(draft, pending);
    }

    try {
      final bool ok = await repo.save(draft);
      if (!mounted) return;
      if (!ok) {
        messenger.showSlot(
          SnackBar(
            content: Text('保存失败：${repo.lastError ?? '写盘错误'}'),
            backgroundColor: Palette.danger,
          ),
        );
        return;
      }
      // ★ 头像清理放在**保存成功之后**：编辑期间换头像只会落一张带变体后缀的
      //   新图（`avatars/<id>_<token>.png`），旧图原封不动 —— 用户点「取消」
      //   时原卡仍然指得到它。这里才是真正可以扔掉旧图的地方。
      unawaited(
        avatarStore
            // ★ 2.51.8 审计 P2：老卡 avatar 可能是 Map/数字，强转会中断保存收尾。
            .pruneExcept(
              draft.id,
              draft.raw['avatar'] is String
                  ? draft.raw['avatar'] as String
                  : null,
            )
            .catchError((Object _) => 0),
      );
      setState(() {
        _draft = null;
        _busy = false;
      });
      // 保存后停留在详情页（与旧版 saveEdit 跳回卡片页一致）
      messenger.showSlot(
        SnackBar(content: Text('已保存「${draft.characterName}」')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(Character card) async {
    final messenger = ScaffoldMessenger.of(context);
    final json = exportCardJson(card);
    // ★ 2.51.8 审计 P2：角色名可能含路径分隔符 / ..，导出前白名单净化。
    final String rawName = card.characterName.trim().isEmpty
        ? 'character'
        : card.characterName.trim();
    final String safeName = rawName
        .replaceAll(RegExp(r'[^A-Za-z0-9_\-\u4e00-\u9fff]'), '_')
        .replaceAll(RegExp(r'^\.+'), '_');
    try {
      final prefix = card.ruleSystemId == Dnd5e.id ? 'dnd5e' : 'coc7';
      final path = await cardTransferIo.export('$prefix-$safeName.json', json);
      if (!mounted) return;
      messenger.showSlot(
        SnackBar(content: Text(path == null ? '已导出' : '已导出到 $path')),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSlot(SnackBar(content: Text('导出失败：$e')));
    }
  }

  Future<void> _delete(Character card) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = RepoScope.read(context);
    final name = card.characterName.trim().isEmpty ? '未命名' : card.characterName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除「$name」？'),
        content: const Text('此操作不可恢复（没有回收站）。'),
        actions: <Widget>[
          TextButton(
            key: const Key('cancel_delete'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const Key('confirm_delete'),
            style: FilledButton.styleFrom(
              backgroundColor: Palette.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    // ★ 2.51.8 审计 P2：对话框期间页面可能被销毁。
    if (!mounted) return;
    if (ok != true) return;
    final bool deleted = await repo.delete(card.id);
    if (!mounted) return;
    if (!deleted) {
      messenger.showSlot(
        SnackBar(
          content: Text('删除失败：${repo.lastError ?? '写盘错误'}'),
          backgroundColor: Palette.danger,
        ),
      );
      return;
    }
    messenger.showSlot(const SnackBar(content: Text('已删除')));
    // 回首页（详情页是从首页 push 上来的）
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final draft = _draft;
    final card = draft ?? repo.get(widget.cardId);

    if (card == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('角色卡')),
        body: Center(
          child: Text('这张卡已经不在了', style: TextStyle(color: Palette.textDim)),
        ),
      );
    }

    final ripped = isRippedCard(card);
    final isDnd = card.ruleSystemId == Dnd5e.id;
    final title = card.characterName.isEmpty
        ? (isDnd ? '无名冒险者' : '无名调查员')
        : card.characterName;

    return PopScope(
      canPop: !_editing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !_editing) return;
        // 编辑态按返回 = 放弃修改（原卡纹丝不动）；有改动时先确认。
        unawaited(_cancelEdit());
      },
      child: Scaffold(
        backgroundColor: Palette.bg,
        appBar: AppBar(
          title: Text(title),
          actions: _editing ? _editActions() : _readActions(card, ripped),
        ),
        body: Column(
          children: <Widget>[
            _DetailCategoryBar(
              categories: _editing
                  ? (isDnd ? _dndEditCategories : _cocEditCategories)
                  : (isDnd ? _dndReadCategories : _cocReadCategories),
              selected: _editing ? _editCategory : _readCategory,
              onSelected: _selectDetailCategory,
            ),
            Expanded(
              child: _editing ? _editBody(card) : _readBody(card, ripped),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _editActions() {
    return <Widget>[
      TextButton(
        key: const Key('btn_cancel_edit'),
        onPressed: _busy ? null : _cancelEdit,
        child: const Text('取消'),
      ),
      Padding(
        padding: const EdgeInsets.only(right: 8, left: 4),
        child: FilledButton(
          key: const Key('btn_save'),
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
          child: const Text('保存'),
        ),
      ),
    ];
  }

  List<Widget> _readActions(Character card, bool ripped) {
    return <Widget>[
      if (!ripped)
        IconButton(
          key: const Key('btn_edit'),
          tooltip: '编辑角色',
          icon: const Icon(Icons.edit_outlined, size: 20),
          onPressed: () => _startEdit(card),
        ),
      // ★ P8：「修改」右边的快捷分享 —— 滚到页面底部的云分享区，
      //   不弹假弹层、不假装分享成功（真正的分享动作仍由 SharePanel 发起）。
      IconButton(
        key: const Key('card_quick_share'),
        tooltip: '分享到云（跳到云分享区）',
        icon: const Icon(Icons.ios_share, size: 20),
        onPressed: _scrollToShare,
      ),
      PopupMenuButton<String>(
        key: const Key('card_menu'),
        icon: const Icon(Icons.more_vert, size: 20),
        onSelected: (v) {
          if (v == 'export') _export(card);
          if (v == 'delete') _delete(card);
        },
        itemBuilder: (_) => <PopupMenuEntry<String>>[
          // P12：⬇ / 🗑 前缀换成矢量图标，文案只留中文。
          PopupMenuItem<String>(
            key: const Key('menu_export_card'),
            value: 'export',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.file_download_outlined,
                  size: 16,
                  color: Palette.textDim,
                ),
                const SizedBox(width: 8),
                const Text('导出 JSON'),
              ],
            ),
          ),
          PopupMenuItem<String>(
            key: const Key('menu_delete_card'),
            value: 'delete',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.delete_outline, size: 16, color: Palette.textDim),
                const SizedBox(width: 8),
                const Text('删除角色'),
              ],
            ),
          ),
        ],
      ),
    ];
  }

  Widget _editBody(Character card) {
    final bool isDnd = card.ruleSystemId == Dnd5e.id;
    final String cat = _editCategory;
    bool show(String id) => cat == 'all' || cat == id;
    return ListView(
      controller: _readScroll,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Palette.goldSoft,
            borderRadius: BorderRadius.circular(Radii.sm),
            border: Border.all(color: Palette.gold.withValues(alpha: 0.4)),
          ),
          // P12：行首 ✎ 换成矢量图标（14dp，跟随提示文字的金色）。
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.edit_note, size: 14, color: Palette.goldStr),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '正在编辑：改动不会自动写回，点右上角「保存」才生效，「取消」则恢复原样。',
                  style: TextStyle(
                    fontSize: 12,
                    color: Palette.goldStr,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (isDnd) ...<Widget>[
          if (show('basic')) ...<Widget>[
            Dnd5eBasicsStatusEditor(card: card, onChanged: _rebuild),
            const SizedBox(height: 12),
          ],
          if (show('attrs')) ...<Widget>[
            StepDnd5eAttrs(draft: card, onChanged: _rebuild, embedded: true),
            const SizedBox(height: 12),
          ],
          if (show('background')) ...<Widget>[
            StepDnd5eBackground(
              draft: card,
              onChanged: _rebuild,
              embedded: true,
            ),
            const SizedBox(height: 12),
          ],
          if (show('combat')) ...<Widget>[
            StepDnd5eCombat(draft: card, onChanged: _rebuild, embedded: true),
            const SizedBox(height: 12),
          ],
          if (show('gear')) ...<Widget>[
            StepDnd5eGear(draft: card, onChanged: _rebuild, embedded: true),
          ],
        ] else ...<Widget>[
          if (show('basic')) ...<Widget>[
            BasicsEditor(card: card, onChanged: _rebuild),
            const SizedBox(height: 12),
          ],
          if (show('status')) ...<Widget>[
            StatusEditor(key: _statusKey, card: card, onChanged: _rebuild),
            const SizedBox(height: 12),
          ],
          if (show('skills')) ...<Widget>[
            SkillsEditor(card: card, onChanged: _rebuild),
            const SizedBox(height: 12),
          ],
          if (show('background')) ...<Widget>[
            BackgroundEditor(
              card: card,
              onChanged: _rebuild,
              showPresets: false,
              showMadnessTable: true,
            ),
            const SizedBox(height: 12),
          ],
          if (show('combat')) ...<Widget>[
            // ---------- 战斗装备（武器 / 防具 / 载具）----------
            StepCombat(draft: card, onChanged: _rebuild, embedded: true),
            const SizedBox(height: 12),
          ],
          if (show('gear')) ...<Widget>[
            // ---------- 随身物品 ----------
            StepGear(draft: card, onChanged: _rebuild, embedded: true),
          ],
        ],
      ],
    );
  }

  void _rebuild() {
    if (!mounted) return;
    // 改了年龄 / 属性会让 HP/MP/SAN 的上限变化，输入框要跟着刷新
    _statusKey.currentState?.syncFromModel();
    setState(() {});
  }

  void _selectDetailCategory(String id) {
    if (_editing) {
      if (_editCategory == id) return;
      setState(() => _editCategory = id);
    } else {
      if (_readCategory == id) return;
      setState(() => _readCategory = id);
    }
    if (_readScroll.hasClients) _readScroll.jumpTo(0);
  }

  Widget _readBody(Character card, bool ripped) {
    if (card.ruleSystemId == Dnd5e.id) {
      return _readDnd5eBody(card, ripped);
    }
    final occSet = occupationalSet(card);
    final rows = skillRows(card, occKeys: occSet.keys.toSet());
    final adj = card.raw['ageAdj'];
    final loss = adj is Map ? asMap(adj['loss']) : <String, Object?>{};
    final String cat = _readCategory;
    bool show(String id) => cat == 'all' || cat == id;

    return ListView(
      controller: _readScroll,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: <Widget>[
        if (ripped) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Palette.dangerSoft,
              borderRadius: BorderRadius.circular(Radii.sm),
              border: Border.all(color: Palette.danger.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: <Widget>[
                // 撕卡印章（美术）：只保留左侧「圆圈 + 骷髅头」这一枚图标。
                // ★ 用户 2026-11-11 真机指出旁边还并排着一个 ☠ emoji，
                //   两个骷髅很怪 → 删掉。它原本是「图缺失时的语义兜底」，
                //   现在改由 ArtImage.fallback 用矢量图标承担，不再用 emoji。
                SizedBox(
                  width: 30,
                  height: 30,
                  child: ArtImage(
                    Art.rippedStamp,
                    fit: BoxFit.contain,
                    fallback: Icon(
                      Icons.dangerous_outlined,
                      size: 26,
                      color: Palette.danger,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    jsStr(card.status['body']) == '死亡'
                        ? '这名调查员已经死亡，卡片已进入英灵殿。'
                        : '永久疯狂 —— 调查员已退场，卡片已进入英灵殿。',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Palette.danger,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (show('overview')) ...<Widget>[
          // ---------- 概要 ----------
          SectionCard(
            title: '概要',
            child: Column(
              children: <Widget>[
                // ★ P7-D：详情里能看到规则徽标（单一真源 RuleRegistry）。
                KeyValueRow(
                  '规则',
                  '${RuleRegistry.shortNameOf(card.ruleSystemId)} · '
                      '${RuleRegistry.resolve(card.ruleSystemId).name}',
                ),
                KeyValueRow('职业', occupationLabel(card)),
                KeyValueRow('年龄', ageLabel(card)),
                KeyValueRow('性别', genderLabel(card)),
                KeyValueRow(
                  '玩家',
                  card.playerName.isEmpty ? '—' : card.playerName,
                ),
                KeyValueRow('时代', jsStr(card.basicInfo['era'])),
                KeyValueRow('居住地', jsStr(card.basicInfo['residence'])),
                KeyValueRow('出生地', jsStr(card.basicInfo['birthplace'])),
                KeyValueRow(
                  '身体状态',
                  bodyView(card),
                  valueColor: bodyView(card) == '正常'
                      ? Palette.success
                      : Palette.danger,
                ),
                KeyValueRow('精神状态', mentalText(card)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (show('stats')) ...<Widget>[
          // ---------- 状态 ----------
          SectionCard(
            title: '状态',
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: StatTile(
                        label: '生命 HP',
                        value: hpLabel(card),
                        color: Palette.danger,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatTile(
                        label: '魔法 MP',
                        value: mpLabel(card),
                        color: Palette.teal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: StatTile(
                        label: '理智 SAN',
                        value: sanLabel(card),
                        color: Palette.arcane,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatTile(
                        label: '幸运 LUCK',
                        value: luckLabel(card),
                        color: Palette.gold,
                      ),
                    ),
                  ],
                ),
                if (jsNum(card.raw['sanLoss']) > 0) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    '理智上限永久减损 −${jsNum(card.raw['sanLoss'])}（未减损时上限 ${jsNum(card.status['baseMaxSAN'])}）',
                    style: TextStyle(fontSize: 11.5, color: Palette.textMute),
                  ),
                ],
                if (madnessCount(card) > 0) ...<Widget>[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '疯狂 ${madnessCount(card)} 条',
                      style: TextStyle(fontSize: 11.5, color: Palette.textMute),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ---------- 属性 ----------
          SectionCard(
            title: '属性',
            subtitle:
                jsNum(loss.values.fold<int>(0, (a, b) => a + jsNum(b))) > 0
                ? '年龄调整：${_lossText(loss)}'
                : null,
            child: Column(
              children: <Widget>[
                for (var i = 0; i < allAttrKeys.length; i += 3)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: <Widget>[
                        for (
                          var j = i;
                          j < i + 3 && j < allAttrKeys.length;
                          j++
                        ) ...<Widget>[
                          if (j > i) const SizedBox(width: 8),
                          Expanded(
                            child: _AttrTile(
                              card: card,
                              attrKey: allAttrKeys[j],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ---------- 派生 ----------
          SectionCard(
            title: '派生',
            child: Row(
              children: <Widget>[
                Expanded(
                  child: StatTile(
                    label: '移动力 MOV',
                    value: '${jsNum(card.derivedStats['mov'])}',
                    compact: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatTile(
                    label: '伤害加值 DB',
                    value: jsStr(card.derivedStats['db']),
                    compact: true,
                    color: Palette.gold,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatTile(
                    label: '体格',
                    value: '${jsNum(card.derivedStats['build'])}',
                    compact: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (show('combat')) ...<Widget>[
          // ---------- 战斗装备 ----------
          SectionCard(
            title: '战斗装备',
            subtitle:
                '武器 ${asList(card.raw['weapons']).length} 件 · '
                '防具 ${asList(card.raw['armors']).length} 项 · '
                '载具 ${asList(card.raw['vehicles']).length} 项',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (asList(card.raw['weapons']).isEmpty &&
                    asList(card.raw['armors']).isEmpty &&
                    asList(card.raw['vehicles']).isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '暂无战斗装备（可在「编辑」中添加武器、防具、载具）',
                      style: TextStyle(fontSize: 12.5, color: Palette.textMute),
                    ),
                  ),
                ..._equipGroup(
                  '武器',
                  asList(card.raw['weapons']),
                  (w) =>
                      '技能 ${jsStr(w['skill'])} · 伤害 ${jsStr(w['damage'])}'
                      '${jsStr(w['pierce']) == '√' ? '（贯穿）' : ''}'
                      ' · 射程 ${jsStr(w['range'])} · 连发 ${jsStr(w['perRound'])}',
                ),
                ..._equipGroup(
                  '防具',
                  asList(card.raw['armors']),
                  (a) => '护甲 ${jsStr(a['armor'])} · 覆盖 ${jsStr(a['cover'])}',
                ),
                ..._equipGroup(
                  '载具',
                  asList(card.raw['vehicles']),
                  (v) => 'MOV ${jsStr(v['mov'])} · 技能 ${jsStr(v['skill'])}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (show('skills')) ...<Widget>[
          // ---------- 技能 ----------
          SectionCard(
            title: '技能',
            subtitle: '共 ${rows.length} 项 · 本职技能优先',
            child: Column(
              children: <Widget>[
                for (final s
                    in rows.where((r) => jsNum(r['total']) > 0).take(40))
                  _SkillRow(
                    skill: s,
                    isOcc:
                        occSet.containsKey(jsStr(s['key'])) ||
                        occSet.containsKey(jsStr(s['id'])),
                  ),
                if (rows.where((r) => jsNum(r['total']) > 0).isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '还没有技能加点',
                      style: TextStyle(fontSize: 12.5, color: Palette.textMute),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (show('background')) ...<Widget>[
          // ---------- 背景 ----------
          SectionCard(
            title: '背景',
            child: Column(
              children: <Widget>[
                KeyValueRow('形象描述', jsStr(card.background['description'])),
                KeyValueRow('思想与信念', jsStr(card.background['ideology'])),
                KeyValueRow(
                  '重要之人',
                  jsStr(card.background['significantPeople']),
                ),
                KeyValueRow('意义之地', jsStr(card.background['meaningfulPlaces'])),
                KeyValueRow(
                  '宝贵之物',
                  jsStr(card.background['treasuredPossessions']),
                ),
                KeyValueRow('特质', jsStr(card.background['traits'])),
                KeyValueRow('伤口与疤痕', jsStr(card.background['wounds'])),
                KeyValueRow('恐惧症 / 狂躁症', jsStr(card.background['phobias'])),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (show('items')) ...<Widget>[
          // ---------- 随身物品 ----------
          SectionCard(
            title: '随身物品',
            subtitle:
                '共 ${asList(card.raw['items']).fold<int>(0, (sum, e) {
                  final q = jsNum(asMap(e)['quantity']);
                  return sum + (q == 0 ? 1 : q.toInt());
                })} 件',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (asList(card.raw['items']).isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '背包是空的',
                      style: TextStyle(fontSize: 12.5, color: Palette.textMute),
                    ),
                  )
                else
                  for (final raw in asList(card.raw['items']))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              jsStr(asMap(raw)['name']),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Palette.text,
                              ),
                            ),
                          ),
                          Text(
                            '×${jsNum(asMap(raw)['quantity']) == 0 ? 1 : jsNum(asMap(raw)['quantity'])}',
                            style: TextStyle(fontSize: 12, color: Palette.gold),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (show('share')) ...<Widget>[
          // ---------- 云分享 ----------
          SharePanel(key: _shareKey, card: card),
        ],
      ],
    );
  }

  /// 只读态「战斗装备」分组：一组标题 + 若干条目（武器/防具/载具共用）。
  static List<Widget> _equipGroup(
    String label,
    List<Object?> items,
    String Function(Map<String, Object?>) detail,
  ) {
    if (items.isEmpty) return <Widget>[];
    final out = <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Palette.gold,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ];
    for (final raw in items) {
      final m = asMap(raw);
      final qty = jsNum(m['qty']);
      out.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${jsStr(m['name'])}${qty > 1 ? ' ×$qty' : ''}',
                style: TextStyle(fontSize: 13.5, color: Palette.text),
              ),
              Text(
                detail(m),
                style: TextStyle(fontSize: 11, color: Palette.textMute),
              ),
            ],
          ),
        ),
      );
    }
    return out;
  }

  static String _lossText(Map<String, Object?> loss) {
    final parts = <String>[];
    const names = <String, String>{
      'str': '力量',
      'con': '体质',
      'siz': '体型',
      'dex': '敏捷',
      'app': '外貌',
    };
    names.forEach((k, v) {
      final n = jsNum(loss[k]);
      if (n > 0) parts.add('$v −$n');
    });
    return parts.join('，');
  }

  Widget _readDnd5eBody(Character card, bool ripped) {
    final d = dnd5eData(card);
    final der = card.derivedStats;
    final mods = asMap(der['modifiers']);
    final saves = asMap(der['savingThrows']);
    final saveProfs = asList(der['saveProficiencies']).map(jsStr).toSet();
    final race = dnd5eRaceById(jsStr(d['raceId']));
    final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
    final cls = dnd5eClassById(jsStr(d['classId']));
    final bg = dnd5eBackgroundById(jsStr(d['backgroundId']));
    final lv = dnd5eLevelOf(card);
    final slots = asMap(der['spellSlots']);
    final cantrips = asList(d['cantrips']).map(jsStr).toList();
    final spells = asList(d['spells']).map(jsStr).toList();
    final cur = asMap(d['currency']);
    final String cat = _readCategory;
    bool show(String id) => cat == 'all' || cat == id;

    var subclassName = '';
    if (cls != null && jsStr(d['subclassId']).isNotEmpty) {
      for (final sc in cls.subclasses) {
        if (sc.id == jsStr(d['subclassId'])) subclassName = sc.name;
      }
    }

    return ListView(
      controller: _readScroll,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: <Widget>[
        if (ripped) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Palette.dangerSoft,
              borderRadius: BorderRadius.circular(Radii.sm),
              border: Border.all(color: Palette.danger.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 30,
                  height: 30,
                  child: ArtImage(
                    Art.rippedStamp,
                    fit: BoxFit.contain,
                    fallback: Icon(
                      Icons.dangerous_outlined,
                      size: 26,
                      color: Palette.danger,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '这名冒险者已阵亡，角色卡已收入英灵殿。',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Palette.danger,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (show('overview')) ...<Widget>[
          SectionCard(
            title: '概要',
            child: Column(
              children: <Widget>[
                KeyValueRow(
                  '规则',
                  '${RuleRegistry.shortNameOf(card.ruleSystemId)} · '
                      '${RuleRegistry.resolve(card.ruleSystemId).name}',
                ),
                KeyValueRow('种族', jsStr(card.basicInfo['raceName'])),
                KeyValueRow(
                  '职业与等级',
                  'Lv.$lv ${jsStr(card.basicInfo['className'])}${subclassName.isNotEmpty ? '（$subclassName）' : ''}',
                ),
                KeyValueRow('背景', jsStr(card.basicInfo['backgroundName'])),
                KeyValueRow('阵营', jsStr(d['alignment'])),
                KeyValueRow(
                  '玩家',
                  card.playerName.isEmpty ? '—' : card.playerName,
                ),
                KeyValueRow('年龄', ageLabel(card)),
                KeyValueRow('性别', genderLabel(card)),
                KeyValueRow(
                  '身体状态',
                  bodyView(card),
                  valueColor: bodyView(card) == '正常'
                      ? Palette.success
                      : Palette.danger,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('stats')) ...<Widget>[
          SectionCard(
            title: '战斗与状态',
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: StatTile(
                        label: '生命 HP',
                        value: hpLabel(card),
                        color: Palette.danger,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatTile(
                        label: '护甲等级 AC',
                        value: acLabel(card),
                        color: Palette.gold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatTile(
                        label: '先攻',
                        value: initiativeLabel(card),
                        color: Palette.teal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: StatTile(
                        label: '熟练加值',
                        value: dnd5eSigned(jsNum(der['proficiencyBonus'])),
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatTile(
                        label: '速度',
                        value: speedLabel(card),
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatTile(
                        label: '生命骰',
                        value: jsStr(der['hitDice']),
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatTile(
                        label: '被动察觉',
                        value: '${jsNum(der['passivePerception'])}',
                        compact: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('attrs')) ...<Widget>[
          SectionCard(
            title: '六维属性与豁免',
            child: Column(
              children: <Widget>[
                for (var i = 0; i < dnd5eAbilityKeys.length; i += 3)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: <Widget>[
                        for (
                          var j = i;
                          j < i + 3 && j < dnd5eAbilityKeys.length;
                          j++
                        ) ...<Widget>[
                          if (j > i) const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Palette.surface2,
                                borderRadius: BorderRadius.circular(Radii.sm),
                                border: Border.all(color: Palette.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${dnd5eAbilityName(dnd5eAbilityKeys[j])} ${dnd5eAbilityAbbr(dnd5eAbilityKeys[j])}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Palette.textMute,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${jsNum(card.attributes[dnd5eAbilityKeys[j]])} (${dnd5eSigned(jsNum(mods[dnd5eAbilityKeys[j]]))})',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Palette.text,
                                    ),
                                  ),
                                  Text(
                                    '${saveProfs.contains(dnd5eAbilityKeys[j]) ? '● ' : ''}豁免 ${dnd5eSigned(jsNum(saves[dnd5eAbilityKeys[j]]))}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color:
                                          saveProfs.contains(
                                            dnd5eAbilityKeys[j],
                                          )
                                          ? Palette.goldStr
                                          : Palette.textMute,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('skills')) ...<Widget>[
          SectionCard(
            title: '18 项技能',
            subtitle: '● 熟练 · ◆ 专精',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final raw in card.skills) ...<Widget>[
                  Builder(
                    builder: (_) {
                      final s = asMap(raw);
                      final prof = s['proficient'] == true;
                      final exp = s['expertise'] == true;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: prof ? Palette.goldSoft : Palette.surface2,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: prof ? Palette.gold : Palette.border,
                          ),
                        ),
                        child: Text(
                          '${exp ? '◆ ' : (prof ? '● ' : '')}${jsStr(s['name'])} ${dnd5eSigned(jsNum(s['total']))}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: prof
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: prof ? Palette.goldStr : Palette.textMute,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
        if (show('spells') &&
            (jsNum(der['spellSaveDC']) > 0 ||
                cantrips.isNotEmpty ||
                spells.isNotEmpty)) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: '施法与法术',
            subtitle:
                '法术豁免 DC ${jsNum(der['spellSaveDC'])} · 法术攻击 ${dnd5eSigned(jsNum(der['spellAttackBonus']))}'
                '${slots.isNotEmpty ? ' · 法术位 ${slots.entries.map((e) => '${e.key}环×${e.value}').join('/')}' : ''}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (cantrips.isNotEmpty)
                  KeyValueRow(
                    '戏法',
                    cantrips
                        .map((id) => dnd5eSpellById(id)?.name ?? id)
                        .join('、'),
                  ),
                if (spells.isNotEmpty)
                  KeyValueRow(
                    '法术',
                    spells
                        .map((id) => dnd5eSpellById(id)?.name ?? id)
                        .join('、'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('features')) ...<Widget>[
          SectionCard(
            title: '种族、职业与背景特性',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (race != null)
                  for (final t in <Dnd5eTraitDef>[
                    ...race.traits,
                    if (sub != null) ...sub.traits,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '【种族】${t.name}：${t.desc}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Palette.textDim,
                          height: 1.5,
                        ),
                      ),
                    ),
                if (cls != null)
                  for (final f in dnd5eUnlockedFeatures(card))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '【职业】${f.name}${f.level > 1 ? '（${f.level}级）' : ''}：${f.desc}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Palette.textDim,
                          height: 1.5,
                        ),
                      ),
                    ),
                if (bg != null)
                  Text(
                    '【背景】${bg.featureName}：${bg.featureDesc}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Palette.textDim,
                      height: 1.5,
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('combat')) ...<Widget>[
          SectionCard(
            title: '战斗装备',
            subtitle:
                '武器 ${asList(card.raw['weapons']).length} 件 · 护甲 ${asList(card.raw['armors']).length} 件'
                '${jsTruthy(d['shieldEquipped']) ? ' · 已持盾' : ''}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (asList(card.raw['weapons']).isEmpty &&
                    asList(card.raw['armors']).isEmpty)
                  Text(
                    '暂无战斗装备（可在「编辑」中添加）',
                    style: TextStyle(fontSize: 12.5, color: Palette.textMute),
                  ),
                ..._equipGroup(
                  '武器',
                  asList(card.raw['weapons']),
                  (w) =>
                      '命中 ${jsStr(w['attackBonus'])} · 伤害 ${jsStr(w['damage'])} ${jsStr(w['damageBonus'])} · ${jsStr(w['properties'])}',
                ),
                ..._equipGroup(
                  '护甲',
                  asList(card.raw['armors']),
                  (a) =>
                      '基础 AC ${jsNum(a['baseAc'])} · ${jsStr(a['category'])}${a['equipped'] != false ? '（穿戴中）' : '（未穿戴）'}',
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('background')) ...<Widget>[
          SectionCard(
            title: '性格与背景',
            child: Column(
              children: <Widget>[
                KeyValueRow('外貌特征', jsStr(card.background['description'])),
                KeyValueRow('性格特征', jsStr(card.background['traits'])),
                KeyValueRow('理想', jsStr(card.background['ideology'])),
                KeyValueRow('牵绊', jsStr(card.background['significantPeople'])),
                KeyValueRow('缺陷', jsStr(card.background['flaws'])),
                KeyValueRow('背景故事', jsStr(card.background['backstory'])),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('items')) ...<Widget>[
          SectionCard(
            title: '随身行囊与金币',
            subtitle:
                'PP ${jsNum(cur['pp'])} · GP ${jsNum(cur['gp'])} · EP ${jsNum(cur['ep'])} · SP ${jsNum(cur['sp'])} · CP ${jsNum(cur['cp'])}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (asList(card.raw['items']).isEmpty)
                  Text(
                    '背包是空的',
                    style: TextStyle(fontSize: 12.5, color: Palette.textMute),
                  )
                else
                  for (final raw in asList(card.raw['items']))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              jsStr(asMap(raw)['name']),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Palette.text,
                              ),
                            ),
                          ),
                          Text(
                            '×${jsNum(asMap(raw)['quantity']) == 0 ? 1 : jsNum(asMap(raw)['quantity'])}',
                            style: TextStyle(fontSize: 12, color: Palette.gold),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (show('share')) SharePanel(key: _shareKey, card: card),
      ],
    );
  }
}

class _DetailCategory {
  const _DetailCategory(this.id, this.label);

  final String id;
  final String label;
}

const List<_DetailCategory> _cocReadCategories = <_DetailCategory>[
  _DetailCategory('all', '全部'),
  _DetailCategory('overview', '概览'),
  _DetailCategory('stats', '状态与属性'),
  _DetailCategory('combat', '战斗装备'),
  _DetailCategory('skills', '技能'),
  _DetailCategory('background', '背景'),
  _DetailCategory('items', '随身物品'),
  _DetailCategory('share', '云分享'),
];

const List<_DetailCategory> _dndReadCategories = <_DetailCategory>[
  _DetailCategory('all', '全部'),
  _DetailCategory('overview', '概览'),
  _DetailCategory('stats', '战斗与状态'),
  _DetailCategory('attrs', '六维属性与豁免'),
  _DetailCategory('skills', '18 项技能'),
  _DetailCategory('spells', '施法与法术'),
  _DetailCategory('features', '种族、职业与背景特性'),
  _DetailCategory('combat', '战斗装备'),
  _DetailCategory('background', '性格与背景'),
  _DetailCategory('items', '随身行囊与金币'),
  _DetailCategory('share', '云分享'),
];

const List<_DetailCategory> _cocEditCategories = <_DetailCategory>[
  _DetailCategory('all', '全部'),
  _DetailCategory('basic', '基本资料'),
  _DetailCategory('status', '状态'),
  _DetailCategory('skills', '技能'),
  _DetailCategory('background', '背景'),
  _DetailCategory('combat', '战斗装备'),
  _DetailCategory('gear', '随身物品'),
];

const List<_DetailCategory> _dndEditCategories = <_DetailCategory>[
  _DetailCategory('all', '全部'),
  _DetailCategory('basic', '基本资料'),
  _DetailCategory('attrs', '属性'),
  _DetailCategory('background', '背景'),
  _DetailCategory('combat', '战斗与法术'),
  _DetailCategory('gear', '装备'),
];

class _DetailCategoryBar extends StatelessWidget {
  const _DetailCategoryBar({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<_DetailCategory> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: <Widget>[
          for (final c in categories)
            ChoiceChip(
              showCheckmark: false,
              key: Key('detail_cat_${c.id}'),
              label: Text(c.label, style: const TextStyle(fontSize: 12)),
              selected: c.id == selected,
              onSelected: (_) => onSelected(c.id),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
        ],
      ),
    );
  }
}

class _AttrTile extends StatelessWidget {
  const _AttrTile({required this.card, required this.attrKey});

  final Character card;
  final String attrKey;

  @override
  Widget build(BuildContext context) {
    final raw = attrText(card, attrKey);
    final eff = effAttr(card, attrKey);
    final changed = raw != '—' && eff != jsNum(card.attributes[attrKey]);
    final label = attrName(attrKey);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.surface2,
        borderRadius: BorderRadius.circular(Radii.sm),
        border: Border.all(color: Palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: TextStyle(fontSize: 11, color: Palette.textMute)),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                changed ? '$eff' : raw,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: changed ? Palette.gold : Palette.text,
                ),
              ),
              if (changed) ...<Widget>[
                const SizedBox(width: 5),
                Text(
                  '← $raw',
                  style: TextStyle(fontSize: 10.5, color: Palette.textMute),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SkillRow extends StatelessWidget {
  const _SkillRow({required this.skill, required this.isOcc});

  final Map<String, Object?> skill;
  final bool isOcc;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          if (isOcc)
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.only(right: 7),
              decoration: BoxDecoration(
                color: Palette.gold,
                shape: BoxShape.circle,
              ),
            )
          else
            const SizedBox(width: 12),
          Expanded(
            child: Text(
              jsStr(skill['name']),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                color: isOcc ? Palette.text : Palette.textDim,
              ),
            ),
          ),
          Text(
            '${jsNum(skill['total'])}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Palette.text,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 62,
            child: Text(
              _breakdown(skill),
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 10.5, color: Palette.textMute),
            ),
          ),
        ],
      ),
    );
  }

  static String _breakdown(Map<String, Object?> s) {
    final parts = <String>[];
    if (jsNum(s['base']) != 0) parts.add('基${jsNum(s['base'])}');
    if (jsNum(s['occ']) != 0) parts.add('职${jsNum(s['occ'])}');
    if (jsNum(s['int']) != 0) parts.add('兴${jsNum(s['int'])}');
    if (jsNum(s['growth']) != 0) parts.add('成${jsNum(s['growth'])}');
    return parts.join(' ');
  }
}
