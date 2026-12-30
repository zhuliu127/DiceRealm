// ============================================================
// sheets/sheet_bind_char.dart — 绑定 / 更换 / 清空角色卡（房间页）
//
// 数据源：本机车卡仓库（经 `RepoScope`），**只读**——本弹层不改车卡。
// 选中一张 → `INTENT.CHAR { id, name, sheet }`，`sheet` 由
// `card_sheet_payload.dart` 搬运键名后交 domain 白名单产出（口径唯一）。
//
// 清空时解除原卡写回关联，用主机回送的提交标识确认。
// ★ 只画、只发 intent：零权威端引用、零规则调用。
// ============================================================

import 'dart:async' show Completer, TimeoutException, unawaited;

import 'package:flutter/material.dart';

import '../../../domain/character.dart' show Character;
import '../../../domain/js_compat.dart' show asMap;
import '../../../domain/room_types.dart' show RoomIntent;
import '../../../repo/repo_scope.dart' show RepoScope;
import '../room_scope.dart' show RoomScope;
import '../view/room_view.dart' show findMe;
import '../widgets/room_panel_kit.dart' show AvatarDot, RoomTap;
import 'card_sheet_payload.dart' show cardDisplayName, cardToRoomSheetForReport;
import 'room_sheet.dart' show showRoomSheet;
import '../room_text.dart';

/// 绑卡弹层内部稳定 key。
class BindCharSheetKeys {
  const BindCharSheetKeys._();

  static const Key root = ValueKey<String>('bindChar/root');
  static const Key empty = ValueKey<String>('bindChar/empty');
  static const Key current = ValueKey<String>('bindChar/current');
  static const Key hint = ValueKey<String>('bindChar/hint');
  static const Key clear = ValueKey<String>('bindChar/clear');

  /// 一张车卡行（`bindChar/row/<卡 id>`）。
  static Key row(String id) => ValueKey<String>('bindChar/row/$id');

  /// 该行的「绑定 / 更换」按钮。
  static Key pick(String id) => ValueKey<String>('bindChar/pick/$id');
}

/// 打开「绑定角色卡」弹层。
Future<void> openBindCharSheet(BuildContext context) => showRoomSheet<void>(
  context: context,
  title: '角色卡',
  body: (BuildContext _) => const BindCharSheet(),
);

/// 绑卡弹层主体。
class BindCharSheet extends StatefulWidget {
  const BindCharSheet({super.key});

  @override
  State<BindCharSheet> createState() => _BindCharSheetState();
}

class _BindCharSheetState extends State<BindCharSheet> {
  bool _asked = false;

  /// 上报中（生成头像缩略图时会有一次异步等待，防止连点发出两次 CHAR）。
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    // 仓库没 load 过就补一次（内存后端，同步完成；失败只记 lastError）。
    final repo = RepoScope.read(context);
    if (!repo.isLoaded) unawaited(repo.load());
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final scope = RoomScope.of(context);
    final theme = Theme.of(context);
    final cards = repo.alive
        .where((c) => (c.raw['ruleSystemId'] ?? 'coc7') == 'coc7')
        .toList();
    final me = findMe(scope.session.state, scope.session.seat);
    final boundId = roomText(asMap(me?['sheet'])['charId']);
    final boundName = roomText(asMap(me?['sheet'])['name']);

    return Column(
      key: BindCharSheetKeys.root,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          '选择 CoC 7 版角色卡。保存进度会更新名册中的角色状态与物品。',
          key: BindCharSheetKeys.hint,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          boundId.isEmpty
              ? '当前：未绑定'
              : '当前：${boundName.isEmpty ? boundId : boundName}',
          key: BindCharSheetKeys.current,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.secondary,
          ),
        ),
        const Divider(height: 16),
        if (cards.isEmpty)
          Text(
            '本机还没有角色卡（先去首页建一张）',
            key: BindCharSheetKeys.empty,
            style: theme.textTheme.bodySmall,
          )
        else
          for (final card in cards) _row(card, boundId, scope),
        const Divider(height: 16),
        Text(
          '房间内没有单独的「解绑」动作：清空 = 用空白房卡覆盖，'
          '数值归零，名字与 KP 发的临时状态由权威端保留。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.disabledColor,
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: RoomTap(
            key: BindCharSheetKeys.clear,
            icon: Icons.layers_clear_outlined,
            label: '清空房卡数值',
            hint: boundId.isEmpty ? '还没有绑定角色卡' : '用空白卡覆盖当前房卡',
            enabled: boundId.isNotEmpty,
            minSize: const Size(140, 40),
            onTap: () => unawaited(_clear(scope)),
          ),
        ),
      ],
    );
  }

  Widget _row(Character card, String boundId, RoomScope scope) {
    final theme = Theme.of(context);
    final name = cardDisplayName(card);
    final bound = card.id == boundId && boundId.isNotEmpty;
    return Padding(
      key: BindCharSheetKeys.row(card.id),
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          AvatarDot(name: name, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  name,
                  style: theme.textTheme.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(_vitalsOf(card), style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
          RoomTap(
            key: BindCharSheetKeys.pick(card.id),
            label: bound ? '已在房间' : '绑定',
            icon: bound ? Icons.check : Icons.link,
            hint: bound ? '当前已绑定这张卡' : '带上这张卡进房间',
            minSize: const Size(88, 40),
            onTap: () => unawaited(_pick(scope, card)),
          ),
        ],
      ),
    );
  }

  /// 一行数值摘要（只读展示；真值仍以权威端为准）。
  String _vitalsOf(Character card) {
    final st = card.status;
    final hp = st['currentHP'] ?? 0;
    final hpMax = st['maxHP'] ?? 0;
    final san = st['currentSAN'] ?? 0;
    return 'HP $hp / $hpMax · SAN $san';
  }

  /// 绑定 / 更换：先把头像压成跨设备缩略图，再发 `INTENT.CHAR`。
  ///
  /// 顺序对齐老 APP `reportSheet`：**生成完缩略图才发** —— 否则广播出去的
  /// sheet 里头像还是一条本机相对路径，远端照样只能看到首字圆点。
  Future<void> _submit(RoomScope scope, Character? card) async {
    if (_busy) return;
    _busy = true;
    final session = scope.session;
    final token = DateTime.now().microsecondsSinceEpoch.toString();
    final ack = Completer<void>();
    void check() {
      final me = findMe(session.state, session.seat);
      if (!ack.isCompleted && asMap(me?['sheet'])['bindingToken'] == token) {
        ack.complete();
      }
    }

    session.addListener(check);
    try {
      final sheet = await cardToRoomSheetForReport(
        card ?? Character(<String, Object?>{'characterName': ''}),
      );
      if (!mounted) return;
      final ok = await scope.controller.sendIntent(RoomIntent.char, {
        'id': card?.id ?? '',
        'name': card?.characterName ?? '',
        'sheet': sheet,
        'bindingToken': token,
      });
      if (!ok || !mounted) return;
      check();
      if (!ack.isCompleted) scope.local.showNotice('已提交，等待主持人端确认');
      await ack.future.timeout(const Duration(seconds: 6));
      if (!mounted) return;
      scope.local.showNotice(
        card == null ? '已清空房卡数值' : '已绑定「${cardDisplayName(card)}」',
      );
      Navigator.of(context).maybePop();
    } on TimeoutException {
      if (mounted) scope.local.showNotice('尚未收到确认，请核对当前绑定或主持人提示');
    } finally {
      session.removeListener(check);
      _busy = false;
    }
  }

  Future<void> _pick(RoomScope scope, Character card) => _submit(scope, card);

  Future<void> _clear(RoomScope scope) => _submit(scope, null);
}
