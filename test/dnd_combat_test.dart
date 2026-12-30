import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/room_model.dart';
import 'package:dice_realm/domain/room_rule_module.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/dnd5e/room/commands.dart';
import 'package:dice_realm/domain/dnd5e/room/hit_points.dart';
import 'package:dice_realm/domain/dnd5e/room/combat.dart';

import 'dnd_room_stage_test.dart' show state, approve, binding, send;

void main() {
  test('A03 A08 天然1、20与固定加值、重击多骰、抗性', () {
    expect(attackRoll(() => 0, 100, 10)['hit'], false);
    final r = attackRoll(() => .999, -50, 24);
    expect(r['critical'], true);
    expect(r['hit'], true);
    final d = damageRoll(() => 0, '1d8+3+2d6', critical: true);
    expect(d['rolls'], hasLength(6));
    expect(d['raw'], 9);
    expect(() => damageRoll(() => 0, '1d8*5'), throwsFormatException);
    expect(mitigate(29, half: true, resist: true), 7);
    expect(mitigate(29, half: true, resist: true, vulnerable: true), 14);
    expect(mitigate(29, immune: true, vulnerable: true), 0);
  });
  test('A11 溢出即死、临时 HP、稳定与失败重置', () {
    final a = <String, Object?>{
      'hp': 8,
      'maxHp': 12,
      'tempHp': 5,
      'lifeState': 'active',
    };
    hurtUnit(a, 7);
    expect(a['hp'], 6);
    expect(a['tempHp'], 0);
    hurtUnit(a, 18);
    expect(a['lifeState'], 'dead');
    expect(() => healUnit(a, 1), throwsFormatException);
    setLife(a, 'down');
    deathSave(a, 1);
    expect(a['failed'], 2);
    deathSave(a, 20);
    expect(a['hp'], 1);
    expect(a['failed'], 0);
    hurtUnit(a, 2);
    for (int i = 0; i < 3; i++) {
      deathSave(a, 10);
    }
    expect(a['lifeState'], 'stable');
    expect(a['passed'], 0);
    hurtUnit(a, 1, critical: true);
    expect(a['lifeState'], 'down');
    expect(a['failed'], 2);
    hurtUnit(a, 1);
    expect(a['lifeState'], 'dead');
  });
  group('M2 遭遇', () {
    late RoomHost h;
    late String a, b, n;
    Unit unit(String s) => asMap(asMap(state(h)['actors'])[s]);
    Unit battle() => asMap(state(h)['encounter']);
    Unit pending() => asMap(state(h)['combatPending']);
    Unit args(String action, Unit more) => {
      'move': action,
      'revision': state(h)['revision'],
      'pendingId': pending()['id'],
      ...more,
    };
    void run(
      String action, [
      Unit more = const {},
      String seat = 'host',
      bool ok = true,
    ]) {
      final rev = jsNum(state(h)['revision']);
      final plans = send(h, seat, 'dnd.combat', args(action, more));
      expect(
        state(h)['revision'],
        ok ? rev + 1 : rev,
        reason: '$action $seat ${plans.isEmpty ? "" : plans.first.to}',
      );
    }

    String monster([bool hidden = false]) {
      run('npc', {
        'name': '北塔弩手',
        'privateName': '暗哨真名',
        'hidden': hidden,
        'maxHp': 18,
        'ac': 12,
        'initiative': 1,
        'weapon': '矛',
        'hit': 4,
        'dice': '1d6+1',
        'damageType': '穿刺',
        'resist': '冷冻',
      });
      return asMap(state(h)['actors']).keys.last;
    }

    void start({bool surprise = false, bool hidden = false}) {
      n = monster(hidden);
      run('start', {
        'ids': [a, n, b],
        'initiative': {a: 21, n: 16, b: 12},
        'surprise': [if (surprise) n],
      });
    }

    setUp(() {
      h = RoomHost(
        RoomHostOptions(
          meta: RoomModule.create('dnd5e', {
            'code': 'A1B2C3',
            'allowSpectate': true,
            'maxPlayers': 6,
          }),
          rng: () => .999,
        ),
      );
      for (final s in ['a', 'b', 'watch']) {
        h.attachPeer({
          'seat': s,
          'nickname': '玩家$s',
          'cid': 'dev$s',
          'role': s == 'watch' ? 'spectator' : 'player',
        });
        if (s != 'watch') approve(h, s);
      }
      a = jsStr(binding(h, 'a')['actorId']);
      b = jsStr(binding(h, 'b')['actorId']);
      send(h, 'host', 'dnd.start');
      for (final s in [a, b]) {
        run('adjust', {
          'target': s,
          'change': '更正 HP',
          'amount': 10,
          'reason': '初始生命',
        });
      }
    });
    test('A05 A13 隐藏回合、增援、调序、撤出，投影隔离', () {
      start(hidden: true);
      run('next', {'actor': a}, 'a');
      expect(battle()['active'], n);
      for (final s in ['a', 'b', 'watch']) {
        final view = h.syncFor(s).state;
        final shown = asMap(asMap(view['dnd'])['encounter']);
        expect(shown['active'], isNull);
        expect(shown['order'], [a, b]);
        expect(jsonEncode(view), isNot(contains('北塔弩手')));
        expect(jsonEncode(view), isNot(contains(n)));
      }
      run('reveal', {'actor': n});
      final wire = jsonEncode(h.syncFor('a').state);
      expect(wire, contains('北塔弩手'));
      expect(wire, isNot(contains('暗哨真名')));
      expect(wire, isNot(contains('冷冻')));
      run('npc', {'copy': n});
      final id = asMap(state(h)['actors']).keys.last;
      run('join', {
        'actor': id,
        'initiative': {id: 4},
      });
      run('order', {'actor': a, 'index': 3});
      run('leave', {'actor': n});
      expect(battle()['active'], b);
      run('next', {'actor': b});
      expect(battle()['active'], id);
      run('next', {'actor': id});
      expect(battle()['round'], 2);
    });
    test('A06 突袭按单位解除，反应刷新与过期拒绝', () {
      start(surprise: true);
      run('react', {'actor': n}, 'host', false);
      run('next', {'actor': a});
      run('walk', {'actor': n, 'feet': 5}, 'host', false);
      run('next', {'actor': n});
      expect(unit(n)['reaction'], true);
      run('react', {'actor': n});
      final old = pending()['id'];
      run('respond', {'actor': n, 'target': b, 'weapon': 0});
      expect(unit(n)['reaction'], false);
      run('apply');
      run(
        'respond',
        {'actor': n, 'pendingId': old, 'decline': true},
        'host',
        false,
      );
      run('next', {'actor': b});
      expect(unit(n)['reaction'], false);
      run('next', {'actor': a});
      expect(unit(n)['reaction'], true);
    });
    test('A17 不能越权、重复移动、改他人 HP、结束别人的回合或重用旧窗口', () {
      start(hidden: true);
      run('walk', {'actor': a, 'feet': 5}, 'b', false);
      run('attack', {'actor': a, 'target': n, 'weapon': 0}, 'a', false);
      run('order', {'actor': a, 'index': 1}, 'a', false);
      run('next', {'actor': a}, 'watch', false);
      run(
        'adjust',
        {'target': b, 'change': '治疗', 'amount': 10, 'reason': '测试'},
        'a',
        false,
      );
      final rev = state(h)['revision'];
      run('walk', {'actor': a, 'feet': 5, 'difficult': true}, 'a');
      expect(battle()['feet'], jsNum(asMap(unit(a)['stats'])['speed']) - 10);
      run('next', {'actor': a, 'revision': rev}, 'a', false);
      run('action', {'actor': a, 'action': '预备', 'detail': '守卫接近时关门'}, 'a');
      run('action', {'actor': a, 'action': '疾走'}, 'a', false);
      run('next', {'actor': a}, 'a');
      run('react', {'actor': a, 'prepared': true});
      run('respond', {'actor': a}, 'a');
      expect(unit(a)['prepared'], isNull);
      expect(unit(a)['reaction'], false);
    });
    test('A08 攻击预览、暂停读档、修改抗性与回执去重', () {
      start();
      run('next', {'actor': a});
      run('attack', {'actor': n, 'target': b, 'weapon': 0, 'extra': '2d6'});
      final preview = pending();
      expect(preview['critical'], true);
      expect(damageTotal(preview), 37);
      expect(unit(b)['hp'], 10);
      run('next', {'actor': n}, 'host', false);
      send(h, 'host', 'dnd.pause');
      h = restoreHost(h.save())!;
      expect(pending(), preview);
      send(h, 'host', 'dnd.resume');
      run('revise', {
        'lines': [
          {'value': 9, 'resist': true},
        ],
        'reason': '魔法减免',
      });
      expect(damageTotal(pending()), 4);
      expect(pending()['parts'], preview['parts']);
      final p = dndCommand(h.state, 'host', 'dnd.combat', args('apply', {}));
      for (int i = 0; i < 2; i++) {
        h.intent('host', {'op': 'act', 'p': p});
      }
      expect(unit(b)['hp'], 6);
      expect(battle()['action'], false);
      run('finish');
      expect(state(h)['encounter'], isNull);
      expect(unit(b)['hp'], 6);
    });
    test('死亡豁免置顶，天然 20 可行动；战后稳定和苏醒', () {
      run('harm', {
        'target': a,
        'amount': 10,
        'reason': '陷阱',
        'damageType': '穿刺',
      });
      run('apply');
      start();
      expect(battle()['deathDue'], true);
      run('next', {'actor': a}, 'a', false);
      run('death', {'actor': a}, 'a');
      expect(unit(a)['hp'], 1);
      run('action', {'actor': a, 'action': '闪避'}, 'a');
      run('harm', {
        'target': a,
        'amount': 2,
        'reason': '陷阱',
        'damageType': '穿刺',
      });
      run('apply');
      run('finish');
      run('death', {'actor': a, 'manual': 1});
      expect(unit(a)['failed'], 2);
      run('adjust', {'target': a, 'change': '稳定', 'reason': '急救'});
      run('adjust', {'target': a, 'change': '自然苏醒', 'reason': '时间推进'});
      expect(unit(a)['hp'], 1);
      expect(unit(a)['failed'], 0);
    });
    test('回合外应答，未完成前不可跳过；撤出再加入不再获得本轮行动', () {
      start();
      send(h, 'host', 'dnd.check.request', {
        'kind': 'save',
        'key': 'dex',
        'seat': 'b',
        'dc': 12,
      });
      final id = asMap(state(h)['requests']).keys.single;
      run('next', {'actor': a}, 'a', false);
      send(h, 'b', 'dnd.check.answer', {'requestId': id});
      run('next', {'actor': a}, 'a');
      run('leave', {'actor': a});
      run('join', {
        'actor': a,
        'initiative': {a: 20},
      });
      run('next', {'actor': n});
      expect(battle()['active'], b);
      expect(battle()['round'], 1);
    });
    test('额外攻击可穿插移动，并分别选择目标', () {
      asMap(asMap(unit(a)['build'])['dnd5e'])['classId'] = 'fighter';
      start();
      run('attack', {'actor': a, 'target': n, 'weapon': 0}, 'a');
      run('cancel', {'reason': '演练'});
      expect(battle()['strikes'], 1);
      run('walk', {'actor': a, 'feet': 5}, 'a');
      run('attack', {'actor': a, 'target': b, 'weapon': 0}, 'a');
      run('cancel', {'reason': '演练'});
      run('attack', {'actor': a, 'target': b, 'weapon': 0}, 'a', false);
      expect(battle()['strikes'], 0);
    });
    test('伪造待办和破损先攻队列无法恢复', () {
      start();
      final saved = h.save();
      asMap(asMap(saved['dnd'])['encounter'])['active'] = 'missing';
      expect(restoreHost(saved), isNull);
      final bad = h.save();
      asMap(bad['dnd'])['combatPending'] = {
        'id': 'x',
        'kind': 'damage',
        'target': 'unknown',
      };
      expect(restoreHost(bad), isNull);
    });
    test('当前单位退场不清除下一位的死亡豁免', () {
      start();
      run('harm', {
        'target': b,
        'amount': 10,
        'damageType': '穿刺',
        'reason': '陷阱',
      });
      run('apply');
      run('next', {'actor': a});
      run('harm', {
        'target': n,
        'amount': 20,
        'damageType': '挥砍',
        'reason': '落石',
      });
      run('apply');
      expect(battle()['active'], b);
      expect(battle()['deathDue'], true);
      run('death', {'actor': b}, 'b');
      expect(unit(b)['reaction'], true);
    });
  });
}
