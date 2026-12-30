import 'dart:convert';

import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/room_model.dart';
import 'package:dice_realm/domain/dnd5e/room/commands.dart';
import 'package:dice_realm/net/lan_server.dart';
import 'package:dice_realm/net/lan_client.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dnd_room_stage_test.dart'
    show table, send, approve, binding, state, card;

void main() {
  const skill = {'kind': 'skill', 'key': 'perception'};
  group('M1 钟楼', () {
    late RoomHost h;
    List history(String seat) =>
        asList(asMap(h.syncFor(seat).state['dnd'])['history']);
    setUp(() {
      h = table();
      for (final s in ['a', 'b', 'watch']) {
        h.attachPeer({
          'seat': s,
          'role': s == 'watch' ? 'spectator' : 'player',
          'cid': 'device-$s',
        });
        if (s != 'watch') approve(h, s);
      }
      send(h, 'host', 'dnd.start');
    });
    test('团体检定中途存档，已作答角色不能退出本批次，按一半通过', () {
      send(h, 'host', 'dnd.check.request', {
        ...skill,
        'seats': ['a', 'b'],
        'groupType': 'group',
        'dc': 12,
      });
      final ids = asMap(state(h)['requests']).keys.toList();
      send(h, 'host', 'dnd.check.answer', {
        'requestId': ids.first,
        'manual': 20,
      });
      send(h, 'a', 'dnd.ready', {
        'ready': false,
        'submission': binding(h, 'a')['submission'],
      });
      expect(binding(h, 'a')['ready'], true);
      h = restoreHost(h.save())!;
      send(h, 'host', 'dnd.check.answer', {'requestId': ids.last, 'manual': 1});
      expect(asMap(asList(state(h)['history']).last)['text'], '团体检定 1/2 · 通过');
      expect(state(h)['groups'], isEmpty);
      expect(state(h)['requests'], isEmpty);
    });
    test('协助提供优势，被动检定基础为 15，豁免不可协助', () {
      send(h, 'host', 'dnd.check.request', {
        ...skill,
        'seat': 'a',
        'helper': 'b',
        'passive': true,
      });
      expect(asMap(history('a').single)['base'], 15);
      send(h, 'host', 'dnd.check.request', {
        'kind': 'save',
        'key': 'wis',
        'seat': 'a',
        'helper': 'b',
      });
      expect(state(h)['requests'], isEmpty);
      send(h, 'host', 'dnd.check.request', {
        ...skill,
        'seat': 'a',
        'helper': 'b',
      });
      final id = asMap(state(h)['requests']).keys.single;
      send(h, 'a', 'dnd.check.answer', {'requestId': id});
      expect(asMap(history('a').last)['rolls'], hasLength(2));
    });
    test('暗骰对抗只给 DM；未答前取消对抗会清除全部关联请求', () {
      final args = {
        ...skill,
        'seats': ['a', 'b'],
        'groupType': 'contest',
        'otherKind': 'skill',
        'otherKey': 'stealth',
      };
      send(h, 'host', 'dnd.check.request', {...args, 'visibility': 'dm'});
      expect(asList(state(h)['history']), hasLength(3));
      for (final s in ['a', 'b', 'watch']) {
        expect(history(s), isEmpty);
      }
      send(h, 'host', 'dnd.check.request', args);
      final id = asMap(state(h)['requests']).keys.first;
      send(h, 'b', 'dnd.cancel', {'requestId': id});
      expect(state(h)['requests'], hasLength(2));
      send(h, 'host', 'dnd.cancel', {'requestId': id});
      expect(state(h)['requests'], isEmpty);
      expect(state(h)['groups'], isEmpty);
    });
    test('灵感只扣一次，附加骰和劣势；私发线索与自由骰权限', () {
      send(h, 'host', 'dnd.inspiration', {'seat': 'a', 'grant': true});
      send(h, 'host', 'dnd.check.request', {
        ...skill,
        'seat': 'a',
        'extra': 4,
        'disadvantage': true,
        'dc': 93,
      });
      final id = asMap(state(h)['requests']).keys.single;
      send(h, 'a', 'dnd.check.answer', {
        'requestId': id,
        'inspiration': true,
        'manual': 20,
      });
      final e = asMap(history('a').last);
      expect(e['rolls'], [1]);
      expect(e['detail'], contains('掷出 1'));
      expect(e, isNot(contains('dc')));
      send(h, 'a', 'dnd.check', {...skill, 'inspiration': true});
      expect(history('a'), hasLength(2));
      send(h, 'host', 'dnd.clue', {'seat': 'b', 'text': '北塔暗门'});
      expect(jsonEncode(history('a')), isNot(contains('北塔暗门')));
      expect(jsonEncode(history('b')), contains('北塔暗门'));
      expect(jsonEncode(history('watch')), isNot(contains('北塔暗门')));
      send(h, 'a', 'dnd.dice', {'dice': '2d6-4'});
      send(h, 'watch', 'dnd.dice', {'dice': '1d20'});
      send(h, 'a', 'dnd.dice', {'dice': '99d20'});
      expect(asMap(history('watch').last)['total'], -2);
    });
    test('地图仅同步已遮罩图，旧版本和越权覆盖均无效', () {
      const map = {
        'version': 0,
        'source': 'data:image/png;base64,SECRET',
        'image': 'data:image/png;base64,SAFE',
        'name': '钟楼',
        'fog': [1, 2],
        'pins': [],
      };
      final plans = send(h, 'host', 'dnd.map', map);
      expect(plans, isNotEmpty);
      expect(jsonEncode(h.save()), contains('SECRET'));
      for (final s in ['a', 'b', 'watch']) {
        final wire = jsonEncode(h.syncFor(s).state);
        expect(wire, contains('SAFE'));
        expect(wire, isNot(contains('SECRET')));
      }
      send(h, 'a', 'dnd.map', {...map, 'version': 1, 'image': ''});
      send(h, 'host', 'dnd.map', {...map, 'image': ''});
      expect(asMap(h.state['scene'])['version'], 1);
      final restored = restoreHost(h.save())!;
      expect(jsonEncode(restored.localAssets), contains('SECRET'));
      expect(
        jsonEncode(restored.syncFor('a').state),
        isNot(contains('SECRET')),
      );
    });
  });
  test('M1–M2 双客户端重连作答、攻击后断线重发只扣一次动作', () async {
    final h = table();
    final server = LanServer(host: h, port: 0);
    await server.start();
    addTearDown(server.stop);
    Future<void> until(bool Function() ok, String step) async {
      for (int i = 0; i < 180 && !ok(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(ok(), true, reason: step);
    }

    Future<LanClient> join(String cid, [String seat = '']) async {
      final c = LanClient(
        base: 'http://127.0.0.1:${server.boundPort}',
        seat: seat,
        code: 'AB12CD',
        cid: cid,
        supportsDnd: true,
      );
      addTearDown(c.dispose);
      expect((await c.connect()).ok, true);
      await until(() => c.syncEpoch > 0, 'sync');
      return c;
    }

    void act(LanClient c, String op, Map<String, Object?> p) =>
        c.sendIntent('act', dndCommand(c.client.state, c.seat, op, p));
    final a = await join('one'), b = await join('two');
    for (final c in [a, b]) {
      act(c, 'dnd.bind', {'card': card('id-${c.seat}')});
      await until(() => binding(h, c.seat)['review'] == 'pending', 'bind');
      final sub = binding(h, c.seat)['submission'];
      server.pump(
        send(h, 'host', 'dnd.review', {
          'seat': c.seat,
          'approve': true,
          'ackIssues': true,
          'submission': sub,
        }),
      );
      await until(
        () =>
            jsonEncode(c.client.state).contains('approved') &&
            asMap(asMap(c.client.state['dnd'])['receipt'])['counter'] == 1,
        'review',
      );
      act(c, 'dnd.ready', {'submission': sub, 'ready': true});
      await until(() => binding(h, c.seat)['ready'] == true, 'ready');
    }
    server.pump(send(h, 'host', 'dnd.start'));
    server.pump(
      send(h, 'host', 'dnd.check.request', {
        ...skill,
        'seat': a.seat,
        'visibility': 'personal',
        'dc': 71,
      }),
    );
    await until(
      () => asMap(asMap(a.client.state['dnd'])['requests']).isNotEmpty,
      'pending',
    );
    final id = asMap(state(h)['requests']).keys.single;
    await a.dispose();
    await until(() => h.roster.get(a.seat)?['online'] == false, 'offline');
    final again = await join('one', a.seat);
    expect(again.seat, a.seat);
    expect(asMap(asMap(again.client.state['dnd'])['requests']), contains(id));
    act(again, 'dnd.check.answer', {'requestId': id});
    await until(
      () => asList(asMap(again.client.state['dnd'])['history']).isNotEmpty,
      'answer',
    );
    expect(state(h)['requests'], isEmpty);
    await until(
      () => asMap(b.client.state['dnd'])['revision'] == state(h)['revision'],
      'peer sync',
    );
    expect(asMap(b.client.state['dnd'])['history'], isEmpty);
    void hostAction(String move, Map<String, Object?> args) {
      server.pump(
        send(h, 'host', 'dnd.combat', {
          'move': move,
          'revision': state(h)['revision'],
          ...args,
        }),
      );
    }

    final actor = jsStr(binding(h, a.seat)['actorId']);
    final target = jsStr(binding(h, b.seat)['actorId']);
    for (final unit in [actor, target]) {
      hostAction('adjust', {
        'change': '更正 HP',
        'amount': 10,
        'target': unit,
        'reason': '治疗',
      });
    }
    hostAction('start', {
      'ids': [actor, target],
      'initiative': {actor: 18, target: 12},
    });
    await until(
      () =>
          asMap(asMap(again.client.state['dnd'])['encounter'])['active'] ==
          actor,
      'initiative',
    );
    final attack = dndCommand(again.client.state, a.seat, 'dnd.combat', {
      'move': 'attack',
      'actor': actor,
      'weapon': 0,
      'target': target,
      'revision': state(h)['revision'],
    });
    again.sendIntent('act', attack);
    await until(
      () => asMap(state(h)['encounter'])['action'] == false,
      'pay attack',
    );
    final after = state(h)['revision'];
    final count = asList(state(h)['history']).length;
    await again.dispose();
    await until(
      () => h.roster.get(a.seat)?['online'] == false,
      'offline after attack',
    );
    final resumed = await join('one', a.seat);
    expect(
      asMap(asMap(resumed.client.state['dnd'])['encounter'])['action'],
      false,
    );
    final epoch = resumed.syncEpoch;
    resumed.sendIntent('act', attack);
    await until(() => resumed.syncEpoch > epoch, 'replay returns sync');
    expect(state(h)['revision'], after);
    expect(asList(state(h)['history']), hasLength(count));
    expect(asMap(state(h)['encounter'])['action'], false);
  });
}
