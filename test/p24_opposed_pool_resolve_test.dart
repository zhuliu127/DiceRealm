// ============================================================
// test/p24_opposed_pool_resolve_test.dart — v2.51.6 需求 #4
//
// 用户原话（m07767 第 4 条）：「KP 视角，通过 KP 工具栏-对抗，发起通用对抗和
// 供给对抗都没有任何反应。私密栏提示『甲方无效：找不到对抗单位「a1」』」。
//
// 根因：KP 左栏「加怪」只写 UI 本地 pendingActors（id 形如 la*），权威端
// localActors 为空 → domain `findActorSlot` 查 combat.order 与 localActors 都
// miss → 报「找不到对抗单位」。修法：加怪/切换可见/移除时把候选池经
// `combat.pool.set` 同步进权威端（UI 层），权威端写入 localActors 后 la* 可解析。
//
// 本测试走真实会话（RoomUiFixture 注入 rules，与线上一致）：候选池落库后，
// 用 a:la* 发起通用对抗，私密栏不得再出现「找不到对抗单位」。
// ============================================================

import 'dart:convert' show jsonEncode;

import 'package:dice_realm/domain/room_types.dart' show kHostSeat;
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart' show RoomUiFixture;

/// 把 KP 自己那份客户端状态整体序列化——`sysTo` 的提示可能落在 logs 也可能
/// 落在 privates，直接搜整个 state 最稳。
String _stateText(RoomUiFixture f) => jsonEncode(f.stateOf(kHostSeat));

Future<void> _seedPool(RoomUiFixture f) =>
    f.kpSession.hostAction('combat.pool.set', <String, Object?>{
      'actors': <Object?>[
        <String, Object?>{
          'id': 'la1',
          'name': '甲怪',
          'kind': 'monster',
          'hp': 10,
          'dex': 50,
          // ★ 2.51.8 P2 F-11：无技能值的单位现在会明确要求 KP 补值，
          //   这里给候选池单位登记技能，保持本条只验证「la* 可解析」。
          'skills': <String, Object?>{'格斗': 50},
        },
        <String, Object?>{
          'id': 'la2',
          'name': '乙怪',
          'kind': 'monster',
          'hp': 10,
          'dex': 50,
          'skills': <String, Object?>{'格斗': 50},
        },
      ],
    });

Future<void> _generalOpposed(RoomUiFixture f, String a, String b) =>
    f.kpSession.hostAction('check.opposed', <String, Object?>{
      'aSeat': a,
      'aSkill': '格斗',
      'aBase': 50,
      'bSeat': b,
      'bSkill': '格斗',
      'bBase': 50,
    });

void main() {
  test('候选池写入 localActors 后，a:la* 通用对抗不再报「找不到对抗单位」', () async {
    final f = RoomUiFixture()..bootSync();
    await _seedPool(f);
    await _generalOpposed(f, 'a:la1', 'a:la2');
    final t = _stateText(f);
    expect(t.contains('找不到对抗单位'), isFalse,
        reason: '候选池内 la* 必须被 findActorSlot 解析（#4 回归）：$t');
    expect(t.contains('对抗'), isTrue, reason: '应产出对抗记录：$t');
  });

  test('候选池已写入，但引用了池里没有的单位仍报「找不到对抗单位」（防误判为全局放行）', () async {
    final f = RoomUiFixture()..bootSync();
    await _seedPool(f); // 池里只有 la1/la2
    await _generalOpposed(f, 'a:la9', 'a:la2'); // la9 不在池
    final t = _stateText(f);
    expect(t.contains('找不到对抗单位'), isTrue,
        reason: '池里没有的单位仍应报找不到（证明修复是「落库后可解析」而非放行一切）：$t');
  });
}
