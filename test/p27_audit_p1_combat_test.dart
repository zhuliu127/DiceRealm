// ============================================================
// test/p27_audit_p1_combat_test.dart — v2.51.8 审计第 2 批（战斗/规则 P1）
//
// 覆盖：
//   F-03 combatEnd 清权威状态（结束后不能再攻击）
//   F-04 多行动槽共享血池（combat.damage 打一个槽，同 actorId 全部同步）
//   F-07 非 KP 的 dice.direct 不能用客户端 base 伪造技能检定
// 说明：F-01/F-02（权威攻击值/槽归属）、F-05（全体场景扣血）、F-06（濒死判死）
//   与 P1-1/2/3 由 oracle + 定向用例覆盖，见各自测试文件。
// ============================================================

import 'dart:convert' show jsonEncode;

import 'package:dice_realm/domain/room_types.dart'
    show RoomIntent, kHostSeat;
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart' show RoomUiFixture;

String _textOf(RoomUiFixture f, [String seat = kHostSeat]) =>
    jsonEncode(f.stateOf(seat));

Future<void> _poolAndStart(RoomUiFixture f,
    {int actionsPerRound = 1, num hp = 10}) async {
  final ctl = f.controllerOf(kHostSeat);
  await ctl.hostAction('combat.pool.set', <String, Object?>{
    'actors': <Object?>[
      <String, Object?>{
        'id': 'm1',
        'name': '深潜者',
        'kind': 'monster',
        'dex': 60,
        'hp': hp,
        'hpMax': hp,
        'actionsPerRound': actionsPerRound,
        'armor': 0,
      },
    ],
  });
  await ctl.hostAction('combat.start', <String, Object?>{
    'actorIds': <Object?>['m1'],
    'actors': <Object?>[
      <String, Object?>{
        'id': 'm1',
        'name': '深潜者',
        'kind': 'monster',
        'dex': 60,
        'hp': hp,
        'hpMax': hp,
        'actionsPerRound': actionsPerRound,
      },
    ],
    'pcSeats': <Object?>[],
  });
}

void main() {
  test('F-03 combatEnd 后权威状态已清空，再攻击被拒绝', () async {
    final f = RoomUiFixture()..bootSync();
    await _poolAndStart(f);
    expect(f.host.state['combat'], isNotNull);
    await f.controllerOf(kHostSeat).hostAction('combat.end');
    expect(f.host.state['combat'], isNull, reason: '结束战斗必须清空 combat');
    expect(f.host.state['opposed'], isNull, reason: '结束战斗必须清空 opposed');
    f.clearSent();
    await f.controllerOf(kHostSeat).hostAction('combat.attack', <String, Object?>{
      'targetId': 'm1',
      'skill': '格斗',
      'damage': '1D3',
    });
    expect(_textOf(f), contains('当前没有战斗'),
        reason: '结束后旧槽不能再被结算');
  });

  test('F-04 多行动槽怪物：打一个槽，所有同 actorId 槽的 HP 同步', () async {
    final f = RoomUiFixture()..bootSync();
    await _poolAndStart(f, actionsPerRound: 2, hp: 10);
    final order = (f.host.state['combat'] as Map<String, Object?>)['order']
        as List<Object?>;
    final monsterSlots = order
        .map((e) => e as Map<String, Object?>)
        .where((s) => s['actorId'] == 'm1')
        .toList();
    expect(monsterSlots.length, 2, reason: '前置：每轮 2 次应生成两个行动槽');
    final firstId = monsterSlots.first['id'];
    await f.controllerOf(kHostSeat)
        .hostAction('combat.damage', <String, Object?>{
      'slotId': firstId,
      'damage': 4,
    });
    final after = ((f.host.state['combat'] as Map<String, Object?>)['order']
            as List<Object?>)
        .map((e) => e as Map<String, Object?>)
        .where((s) => s['actorId'] == 'm1')
        .toList();
    for (final s in after) {
      expect((s['public'] as Map<String, Object?>)['hp'], 6,
          reason: '同 actorId 的每个槽都必须同步为 6');
    }
  });

  test('F-07 非 KP 用未知技能 + base=100 发起有目标检定被拒绝', () async {
    final f = RoomUiFixture()..bootSync();
    await f.sessionOf('p1').sendIntent(RoomIntent.dice, <String, Object?>{
      'direct': true,
      'expr': '1D100',
      'skill': '根本不存在的技能',
      'base': 100,
      'target': 50,
      'kind': 'skill',
      'label': '伪造检定',
    });
    expect(_textOf(f, 'p1'), contains('角色卡未登记该技能'),
        reason: '客户端 base 不得成为权威技能值');
  });

  test('F-07 非 KP 无目标的纯骰仍然可以掷（不误伤快捷骰）', () async {
    final f = RoomUiFixture()..bootSync();
    await f.sessionOf('p1').sendIntent(RoomIntent.dice, <String, Object?>{
      'direct': true,
      'expr': '1D100',
      'label': '随手一掷',
    });
    expect(_textOf(f, 'p1'), isNot(contains('角色卡未登记该技能')));
  });
}
