import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/room_prep.dart';
import '../../../domain/js_compat.dart' show asMap;
import '../../../domain/room_rule_module.dart';
import '../room_controller.dart';
import '../room_prep_source.dart';

Future<void> showPrepImport(
  BuildContext context,
  RoomController controller,
) async {
  if (!controller.canImportPrep) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PrepImportDialog(controller: controller),
  );
}

class _PrepImportDialog extends StatefulWidget {
  const _PrepImportDialog({required this.controller});
  final RoomController controller;

  @override
  State<_PrepImportDialog> createState() => _PrepImportDialogState();
}

class _PrepImportDialogState extends State<_PrepImportDialog> {
  final _key = TextEditingController();
  final _link = TextEditingController();
  RoomPrepDraft? _draft;
  ({RoomPrepAdded added, bool saved})? _result;
  String? _error;
  bool _loading = false;
  bool _saving = false;

  @override
  void dispose() {
    _key.dispose();
    _link.dispose();
    super.dispose();
  }

  bool get dnd =>
      asMap(widget.controller.session.state['meta'])['rules'] == RoomModule.dnd;

  Future<RoomPrepDraft?> fromShelf() async {
    final files = await roomPrepShelf();
    if (!mounted) return null;
    if (files.isEmpty) throw const FormatException('首页还没有保存备团包，请选择本机文件或粘贴链接');
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('本机雾灯资料库'),
        children: [
          for (final row in files.indexed)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, row.$1),
              child: Text(row.$2.title),
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return null;
    return openRoomPrep(files[selected].file, _key.text);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      _link.text = text;
    } else {
      setState(() => _error = '剪贴板没有分享链接');
    }
  }

  Future<void> _load(Future<RoomPrepDraft?> Function() read) async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final draft = await read();
      if (!mounted || draft == null) return;
      if (draft.rules != (dnd ? RoomModule.dnd : RoomModule.coc)) {
        setState(
          () => _error = dnd
              ? '这是 CoC 备团包，请选择 D&D 5E 模组'
              : '这是 D&D 备团包，请选择 CoC 7 模组',
        );
        return;
      }
      if (draft.units.isEmpty &&
          draft.assets.isEmpty &&
          draft.encounters.isEmpty) {
        setState(() => _error = '这份备团包里没有素材图片、NPC 或怪物');
        return;
      }
      setState(() {
        _draft = draft;
        _key.clear();
        _link.clear();
      });
    } on FormatException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.source == null
              ? error.message.toString()
              : '备团包格式有误',
        );
      }
    } on UnimplementedError {
      if (mounted) setState(() => _error = '当前设备的文件选择器不可用，可用分享链接导入');
    } on Exception {
      if (mounted) setState(() => _error = '读取失败，请检查文件或分享链接后重试');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _import() async {
    final draft = _draft;
    if (draft == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.controller.importPrep(draft);
      if (mounted) setState(() => _result = result);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final draft = _draft;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(result != null ? '备团包导入结果' : '导入雾灯备团包'),
        content: SizedBox(
          width: 416,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (result != null)
                _summary(result)
              else if (draft != null)
                _preview(draft)
              else
                _sources(),
              if (_loading || _saving) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(_saving ? '正在保存房间…' : '正在读取并检查备团包…'),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(result == null ? '关闭' : '完成'),
          ),
          if (draft != null && result == null)
            FilledButton(
              onPressed: _saving ? null : _import,
              child: const Text('确认导入'),
            ),
        ],
      ),
    );
  }

  Widget _sources() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('主持人导入 · 使用雾灯「导出备团包」中的恢复码。玩家可从首页菜单解锁资料。'),
      const SizedBox(height: 12),
      TextField(
        controller: _key,
        obscureText: true,
        enableSuggestions: false,
        autocorrect: false,
        decoration: const InputDecoration(labelText: '主持人恢复码'),
      ),
      const SizedBox(height: 12),
      FilledButton.tonalIcon(
        onPressed: _loading ? null : () => _load(() => pickRoomPrep(_key.text)),
        icon: const Icon(Icons.folder_open_outlined),
        label: const Text('选择本机 JSON 或 ZIP'),
      ),
      if (dnd)
        OutlinedButton.icon(
          onPressed: _loading ? null : () => _load(fromShelf),
          icon: const Icon(Icons.collections_bookmark_outlined),
          label: const Text('从首页资料库选择'),
        ),
      const SizedBox(height: 14),
      TextField(
        controller: _link,
        enabled: !_loading,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.url,
        maxLines: 2,
        decoration: InputDecoration(
          labelText: '备团包分享链接',
          hintText: '粘贴包含 # 密钥的完整链接',
          suffixIcon: IconButton(
            tooltip: '粘贴分享链接',
            onPressed: _loading ? null : _paste,
            icon: const Icon(Icons.content_paste_outlined),
          ),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: _loading
              ? null
              : () => _load(() => downloadRoomPrep(_link.text, _key.text)),
          child: const Text('读取分享链接'),
        ),
      ),
    ],
  );

  Widget _preview(RoomPrepDraft draft) {
    final npcs = draft.units
        .where((unit) => unit.kind == PrepUnitKind.npc)
        .length;
    final monsters = draft.units.length - npcs;
    final images = draft.assets.length;
    final incomplete = draft.units.where((unit) => unit.missingStats).length;
    final resized = draft.resizedImages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(draft.title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('NPC $npcs 个 · 怪物 $monsters 个 · 素材 $images 张'),
        const SizedBox(height: 8),
        if (dnd) ...[
          Text('战斗场景 ${draft.encounters.length} 个'),
          for (final e in draft.encounters.take(5))
            Text(
              '· ${e.name} · ${e.actorIds.length} 个预选单位${e.unresolved > 0 ? " · ${e.unresolved} 个关联缺失" : ""}',
            ),
          const SizedBox(height: 8),
          const Text('资料只存入 DM 主持档。部署时可选本房间已准备的角色。图片需另行发布。'),
        ] else
          const Text('确认后添加到候选单位和未公开素材。由 KP 选择何时展示。'),
        if (incomplete > 0) ...[
          const SizedBox(height: 8),
          if (dnd)
            Text(
              '$incomplete 个单位需核对数值。缺少 AC、HP 时默认 10，速度默认 30 尺，先攻按敏捷调整值或 0。部署前可调整。',
            )
          else
            Text('$incomplete 个单位缺 DEX 或 HP。缺失的 DEX 用 50，HP 无法从角色档案获取时用 10。'),
        ],
        if (resized > 0) ...[
          const SizedBox(height: 8),
          Text('$resized 张图已缩小以适配素材舞台。需要缩小的动图会使用首帧。'),
        ],
      ],
    );
  }

  Widget _summary(({RoomPrepAdded added, bool saved}) result) {
    final added = result.added;
    final npcs = added.npcs;
    final monsters = added.monsters;
    final images = added.images;
    final duplicates = added.duplicates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('新增 NPC $npcs 个、怪物 $monsters 个、素材 $images 张'),
        if (dnd) Text('新增战斗场景 ${added.encounters} 个'),
        if (duplicates > 0) Text('已跳过 $duplicates 项重复资料'),
        const SizedBox(height: 8),
        Text(result.saved ? '已保存到当前房间' : '已加入当前房间，存档写入失败。请用房间的保存功能重试。'),
      ],
    );
  }
}
