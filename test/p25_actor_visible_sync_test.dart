// ============================================================
// p25_actor_visible_sync_test.dart — v2.51.7 回归护栏
//
// 用户问题（2026-12-05）：
//   ① 玩家发起对抗时，看不到「已显示给玩家」的 NPC（怪物也可能只剩一只）
//   ② 玩家发起对抗、KP 同意后应由 KP 输入怪物/NPC 的检定数值再结算广播
//
// 根因：`RoomHost._actorRecords()` 用 `jsStr(rec['actorId']).isNotEmpty`
//   判断是否有 actorId —— 但 `jsStr(null)` 返回字符串 'null'（非空），
//   导致所有缺 actorId 的记录 id 都被算成 'null'：
//     · 被 `seen` 去重 → 玩家 actors 视图只剩第一条；
//     · id 变成不可解析的 'null' → 选择器出 `a:null` / 报「找不到对抗单位」。
//   → NPC 也就不可能出现、补值链路永远到不了。
//
// 本测试锁死：可见 NPC/怪物都下发、id 正确、kind 正确、可选择，
//   且「KP 补值 → 真胜负 → PUBLIC 广播」链路可用。
// ============================================================
import 'package:dice_realm/domain/js_compat.dart' show asList, asMap, jsStr;
import 'package:dice_realm/domain/room_types.dart';
import 'package:dice_realm/ui/room/widgets/unit_picker.dart'
    show RoomUnitOption, collectUnitOptions;
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart';

Map<String, Object?> _actor(
  String id,
  String name,
  String kind, {
  bool visible = true,
}) =>
    <String, Object?>{
      'id': id,
      'name': name,
      'kind': kind,
      'dex': 50,
      'hp': 10,
      'hpMax': 10,
      'actionsPerRound': 1,
      'visibleToPlayers': visible,
    };

void main() {
  group('A · 玩家裁剪态 actors：可见的怪物与 NPC 都下发、id/kind 正确', () {
    test('两只可见单位（monster+npc）→ 都出现在 makeSync(p1) 且 id 不丢', () {
      final f = RoomUiFixture()..bootSync(inGame: true);
      f.host.localActors
        ..add(_actor('la1', '哥布林', 'monster'))
        ..add(_actor('la2', '村民', 'npc'));

      final List<Object?> actors =
          asList(asMap(f.host.makeSync('p1').state)['actors']);
      expect(actors.length, 2,
          reason: '★ 两只可见单位都要下发（旧 bug 只剩一条）');
      final Map<String, Object?> a1 = asMap(actors[0]);
      final Map<String, Object?> a2 = asMap(actors[1]);
      expect(jsStr(a1['id']), 'la1');
      expect(jsStr(a1['kind']), 'monster');
      expect(jsStr(a2['id']), 'la2',
          reason: '★ id 必须是 la2，不能是字符串 "null"');
      expect(jsStr(a2['kind']), 'npc');
    });

    test('未显示给玩家的单位不下发', () {
      final f = RoomUiFixture()..bootSync(inGame: true);
      f.host.localActors
        ..add(_actor('la1', '哥布林', 'monster', visible: true))
        ..add(_actor('la9', '隐藏怪', 'monster', visible: false));
      final List<Object?> actors =
          asList(asMap(f.host.makeSync('p1').state)['actors']);
      expect(actors.length, 1);
      expect(jsStr(asMap(actors.first)['id']), 'la1');
    });
  });

  group('B · 玩家选择器：可见 NPC 以 a:<id> 出现且标为 NPC', () {
    test('collectUnitOptions 同时列出怪物与 NPC，kind 正确', () async {
      final f = RoomUiFixture()..bootSync(inGame: true);
      // 走真实链路：KP 下发候选池 → 补推 sync 给玩家
      await f.kpSession.hostAction('combat.pool.set', <String, Object?>{
        'actors': <Object?>[
          _actor('la1', '哥布林', 'monster'),
          _actor('la2', '村民', 'npc'),
        ],
      });
      final p1 = f.stateOf('p1');
      final List<RoomUnitOption> opts = collectUnitOptions(p1);
      final RoomUnitOption npc = opts.firstWhere(
        (RoomUnitOption o) => o.value == 'a:la2',
        orElse: () => const RoomUnitOption(
            value: '<missing>', label: '<missing>', kind: 'none'),
      );
      expect(npc.value, 'a:la2', reason: '★ NPC 必须可选');
      expect(npc.kind, 'npc');
      expect(npc.label.contains('村民'), isTrue);
      expect(npc.label.contains('NPC'), isTrue,
          reason: '★ 选择器要能区分 NPC 与怪物');
      // 怪物也在
      expect(opts.any((RoomUnitOption o) => o.value == 'a:la1'), isTrue);
    });
  });

  group('C · 玩家对 NPC 发起对抗 → KP 补值 → 真胜负 + 广播', () {
    test('选 NPC 提交 → pending 带 defender(actorId=la2) → 补 60 → 产出「对抗结果」',
        () async {
      final f = RoomUiFixture()..bootSync(inGame: true);
      await f.kpSession.hostAction('combat.pool.set', <String, Object?>{
        'actors': <Object?>[_actor('la2', '村民', 'npc')],
      });
      // 玩家对 NPC 发起主动对抗（auto:true，带 defender 袋）
      await f.plSessions['p1']!.sendIntent(RoomIntent.act, <String, Object?>{
        'op': 'check.opposed',
        'auto': true,
        'skill': '侦查',
        'targetSeat': 'la2',
        'by': 'p1',
        'defender': <String, Object?>{'side': 'monster', 'actorId': 'la2'},
      });
      // KP 待办里应带 defender actorId（补值窗据此弹）
      final Map<String, Object?> pend = asMap(f.host.pending.first);
      final Map<String, Object?> def = asMap(asMap(pend['p'])['defender']);
      expect(jsStr(def['actorId']), 'la2');
      // KP 同意并补输 1–100 检定值
      await f.kpSession.sendIntent(RoomIntent.confirm, <String, Object?>{
        'op': 'check.opposed',
        'by': 'p1',
        'agree': true,
        'value': 60,
      });
      final List<Object?> logs = asList(f.stateOf('p1')['logs']);
      final String text = logs
          .map((Object? l) => jsStr(asMap(l)['text']))
          .where((String t) => t.contains('对抗'))
          .join('\n');
      expect(text.contains('守方对抗值 60'), isTrue,
          reason: '★ KP 补的检定值必须进入结算文本');
      expect(text.contains('对抗结果：'), isTrue,
          reason: '★ 必须给出真胜负结论（而非单方检定）');
      expect(f.host.pending, isEmpty, reason: '同意后待办应摘除');
    });
  });
}
