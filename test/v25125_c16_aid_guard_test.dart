// v25125 — C-16 最小保护：施救（急救/医学）守卫回归
//
//  CoC7：急救/医学只针对「伤口」。本实现为单 HP 池，无法忠实建模离散「伤口」，
//  因此这里只锁两条最小保护：
//    A. 目标生命已满且身体状态「正常」（未濒死/未昏迷）→ 拒绝施救（无伤可救）。
//    B. 同一目标每回合最多被施救一次（多名治疗者同回合不得叠加治疗）。
//  （拒绝提示只在 KP 私聊可见，测试脚手架无 KP 在线端，故以「不掷骰 + HP 不变」断言。）
import 'package:dice_realm/domain/js_compat.dart' show asMap;
import 'package:dice_realm/domain/room_model_actions_sheet.dart'
    show RoomHostActionsSheet;
import 'package:dice_realm/domain/room_model_host_core.dart' show RoomHost;
import 'package:dice_realm/domain/room_model_host_intent.dart'
    show RoomHostIntent;
import 'package:dice_realm/domain/room_types.dart'
    show kHostSeat, RoomEvt, SendPlan;
import 'package:flutter_test/flutter_test.dart';

import 'support/room_fakes.dart';

Map<String, Object?> _sheet({
  num hp = 5,
  num maxHp = 12,
  String body = '轻伤',
}) =>
    <String, Object?>{
      'name': '甲',
      'status': <String, Object?>{
        'currentHP': hp,
        'maxHP': maxHp,
        'currentSAN': 50,
        'maxSAN': 60,
        'body': body,
        'dying': false,
        'unconscious': false,
      },
      'mental': <Object?>['正常'],
      'madness': <Object?>[],
      'tempStatus': <Object?>[],
      'skills': <Object?>[
        <String, Object?>{'name': '急救', 'total': 60, 'base': 60},
        <String, Object?>{'name': '医学', 'total': 50, 'base': 50},
      ],
    };

RoomHost _host({num hp = 5, num maxHp = 12, String body = '轻伤', int round = 1}) {
  final h = RoomHost(roomHostOpts(seed: 3));
  h.attachPeer(<String, Object?>{'seat': 'p1', 'nickname': '甲', 'at': 1});
  h.attachPeer(<String, Object?>{'seat': 'p2', 'nickname': '乙', 'at': 2});
  h.roster.get('p1')!['sheet'] = _sheet(hp: hp, maxHp: maxHp, body: body);
  h.roster.get('p2')!['sheet'] = _sheet();
  asMap(h.state['meta'])['round'] = round;
  return h;
}

Map<String, Object?>? _evt(SendPlan p, String t) {
  final m = p.msg.toJson();
  if (m['k'] != 'evt' || m['t'] != t) return null;
  return asMap(m['p']);
}

bool _hasDice(List<SendPlan> plans) =>
    plans.any((p) => _evt(p, RoomEvt.dice) != null);

num _hp(RoomHost h, String seat) =>
    (asMap(asMap(h.roster.get(seat)!['sheet'])['status'])['currentHP'] as num?) ??
    0;

void main() {
  test('A：目标生命已满且状态正常 → 拒绝施救（不掷骰、不回血）', () {
    final h = _host(hp: 12, maxHp: 12, body: '正常');
    final plans = h.applyAction(kHostSeat, <String, Object?>{
      'op': 'aid.apply',
      'seat': 'p2',
      'targetSeat': 'p1',
      'skill': '急救',
      'base': 999,
    });
    expect(_hasDice(plans), isFalse, reason: '满血正常目标不该被施救（不掷骰）');
    expect(_hp(h, 'p1'), 12, reason: 'HP 不应变化');
  });

  test('B：同一目标每回合只能施救一次（第二次被拒）', () {
    final h = _host(hp: 5, maxHp: 12, body: '轻伤', round: 1);
    final first = h.applyAction(kHostSeat, <String, Object?>{
      'op': 'aid.apply',
      'seat': 'p2',
      'targetSeat': 'p1',
      'skill': '急救',
      'base': 999, // 999 必成功
    });
    expect(_hasDice(first), isTrue, reason: '第一次施救应掷骰');
    final hpAfterFirst = _hp(h, 'p1');
    expect(hpAfterFirst, greaterThan(5), reason: '第一次施救应回血');

    final second = h.applyAction(kHostSeat, <String, Object?>{
      'op': 'aid.apply',
      'seat': 'p2',
      'targetSeat': 'p1',
      'skill': '急救',
      'base': 999,
    });
    expect(_hasDice(second), isFalse, reason: '同回合第二次施救应被拒（不掷骰）');
    expect(_hp(h, 'p1'), hpAfterFirst, reason: '第二次不应再回血');
  });

  test('C：有伤口的角色正常施救不受限（换一回合即可再救）', () {
    final h = _host(hp: 4, maxHp: 12, body: '轻伤', round: 2);
    final plans = h.applyAction(kHostSeat, <String, Object?>{
      'op': 'aid.apply',
      'seat': 'p2',
      'targetSeat': 'p1',
      'skill': '医学',
      'base': 999,
    });
    expect(_hasDice(plans), isTrue, reason: '有伤口应可正常施救');
    expect(_hp(h, 'p1'), greaterThan(4));
  });
}
