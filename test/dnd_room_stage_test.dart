import 'dart:convert';
import 'dart:io';

import 'package:dice_realm/repo/file_room_save_store.dart';

import 'package:dice_realm/ui/room/room_save_syncer.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/room_model.dart';
import 'package:dice_realm/domain/room_rule_module.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/domain/dnd5e/room/sheet_codec.dart';
import 'package:dice_realm/domain/dnd5e/room/checks.dart';
import 'package:dice_realm/domain/dnd5e/room/commands.dart';
import 'package:dice_realm/ui/room/room_boot.dart';
import 'package:dice_realm/net/lan_server.dart';
import 'package:dice_realm/net/lan_client.dart';
import 'package:dice_realm/net/cloud_room.dart';

import 'p10_t1_cloud_room_test.dart'
    show FakeRelay, FakeCloudHttp, FakeCloudSocket;

RoomHost table() => RoomHost(
  RoomHostOptions(
    meta: RoomModule.create('dnd5e', {'code': 'AB12CD', 'allowSpectate': true}),
    rng: () => 0.0,
  ),
);
List<SendPlan> send(
  RoomHost h,
  String seat,
  String op, [
  Map<String, Object?> p = const {},
]) {
  final view = seat == 'host' ? h.state : h.syncFor(seat).state;
  return h.intent(seat, {'op': 'act', 'p': dndCommand(view, seat, op, p)});
}

Map<String, Object?> card(String id) {
  final c = generateOneDnd5e(
    forcedClassId: 'rogue',
    forcedRaceId: 'human',
    level: 5,
    rng: () => 0.4,
  );
  c.raw['id'] = id;
  c.raw['characterName'] = '守夜人';
  c.status['currentHP'] = 0;
  c.raw['notes'] = 'private-note';
  return dndCardPayload(c);
}

Map<String, Object?> state(RoomHost h) => asMap(h.state['dnd']);
Map<String, Object?> binding(RoomHost h, String seat) =>
    asMap(asMap(state(h)['bindings'])[seat]);
void approve(RoomHost h, String seat) {
  send(h, seat, 'dnd.bind', {'card': card('id-$seat')});
  final sub = binding(h, seat)['submission'];
  send(h, 'host', 'dnd.review', {
    'seat': seat,
    'submission': sub,
    'approve': true,
    'ackIssues': true,
  });
  send(h, seat, 'dnd.ready', {'submission': sub, 'ready': true});
  expect(binding(h, seat)['ready'], true);
}

void main() {
  test('M0 本机、旧档和规则隔离', () async {
    final boot = await bootLocalRoom(
      code: 'AB12CD',
      name: '钟楼',
      nickname: 'DM',
      rules: 'dnd5e',
    );
    addTearDown(boot.dispose);
    final h = boot.host;
    expect(h.isDnd, true);
    expect(h.rules, isNull);
    expect(h.madness, isNull);
    expect(asMap(h.state['meta'])['edition'], 2014);
    expect(h.syncFor('p1').state, isNot(contains('rewind')));
    expect(() => h.rollback(1), throwsUnsupportedError);
    expect(restoreHost({...h.save(), 'rules': 'coc7'}), isNull);
    expect(restoreHost({...h.save(), 'kind': 'playerView'}), isNull);
    expect(restoreHost({...h.save(), 'dndSchema': 2}), isNull);
    expect(restoreHost({...h.save()}..remove('dnd')), isNull);
    final coc = RoomHost(RoomHostOptions());
    final legacy = coc.save()..remove('rules');
    asMap(legacy['meta']).remove('rules');
    expect(restoreHost(legacy)!.moduleId, 'coc7');
    expect(() => coc.adoptSave(h.save()), throwsFormatException);
    expect(coc.state, isNot(contains('dnd')));
    expect(() => RoomModule.create('future', {}), throwsFormatException);
    final (resumed, _) = await resumeLocalRoom(h.save());
    addTearDown(resumed.dispose);
    expect(state(resumed.host), state(h));
  });
  test('M0 真实局域网套接字拒绝旧端，接纳已确认端', () async {
    final h = table();
    final server = LanServer(host: h, port: 0);
    await server.start();
    addTearDown(server.stop);
    final url = 'http://127.0.0.1:${server.boundPort}';
    final old = LanClient(base: url, seat: '', code: 'AB12CD', cid: 'old');
    final denied = await old.connect();
    await old.dispose();
    expect(denied.error, 'DND_UPGRADE_REQUIRED');
    expect(h.roster.order, isEmpty);
    final current = LanClient(
      base: url,
      seat: '',
      code: 'AB12CD',
      cid: 'new',
      supportsDnd: true,
    );
    addTearDown(current.dispose);
    expect((await current.connect()).ok, true);
    for (var i = 0; i < 60 && current.client.state['dnd'] == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(current.client.state['dnd'], isNotNull);
    expect(asMap(current.client.state['meta'])['rules'], 'dnd5e');
  });
  for (final capable in [false, true]) {
    test('M0 公网模拟中继，握手能力 $capable', () async {
      final relay = FakeRelay();
      final before = cloudHttp;
      cloudHttp = FakeCloudHttp(relay);
      addTearDown(() {
        cloudHttp = before;
      });
      const base = 'https://relay.example.com/room';
      final h = table();
      final link = CloudRoomHostLink(
        base: base,
        host: h,
        socket: FakeCloudSocket(relay: relay),
      );
      link.onPlans = link.pump;
      addTearDown(link.stop);
      expect((await link.start(name: '钟楼', kpName: 'DM')).ok, true);
      final c = CloudRoomClient(
        base: base,
        code: 'AB12CD',
        supportsDnd: capable,
        socket: FakeCloudSocket(relay: relay),
      );
      addTearDown(c.dispose);
      await c.connect();
      link.pump(
        h.intent('host', {
          'op': 'chat',
          'p': {'text': '公开聊天标记'},
        }),
      );
      expect(h.roster.order.isNotEmpty, capable);
      expect(c.client.state['dnd'] != null, capable);
      expect(relay.hubFrames.any((m) => m['k'] == 'hub.broadcast'), false);
      expect(relay.forwarded.join().contains('公开聊天标记'), capable);
      if (!capable) {
        expect(
          relay.forwarded.every((s) => jsonDecode(s)['k'] == 'dnd.challenge'),
          true,
        );
      }
    });
  }
  group('M1', () {
    late RoomHost h;
    setUp(() {
      h = table();
      for (final seat in ['a', 'b', 'watch']) {
        h.attachPeer({
          'seat': seat,
          'cid': 'device-$seat',
          'role': seat == 'watch' ? 'spectator' : 'player',
        });
      }
    });
    test('复算、审卡、回执防重、角色隔离和 0 HP', () {
      final c = card('unique-id');
      expect(jsonEncode(c), isNot(contains('private-note')));
      c['derivedStats'] = {'ac': 999};
      final p = dndCommand(h.syncFor('a').state, 'a', 'dnd.bind', {'card': c});
      final out = h.intent('a', {'op': 'act', 'p': p});
      final seq = h.log.seq;
      h.intent('a', {'op': 'act', 'p': p});
      expect(h.log.seq, seq);
      expect(binding(h, 'a')['review'], 'pending');
      final a = asMap(asMap(state(h)['actors']).values.single);
      expect(a['hp'], 0);
      expect(asMap(a['stats'])['ac'], isNot(999));
      expect(asMap(a['attributes']).keys, containsAll(['wis', 'cha']));
      expect(asList(a['skills']), hasLength(18));
      for (final seat in ['b', 'watch']) {
        expect(
          jsonEncode(out.firstWhere((plan) => plan.to == seat).msg.toJson()),
          isNot(contains('unique-id')),
        );
        expect(
          jsonEncode(h.syncFor(seat).toJson()),
          isNot(contains('device-a')),
        );
      }
      send(h, 'a', 'dnd.ready', {'ready': true, 'submission': seq});
      expect(binding(h, 'a')['ready'], false);
      send(h, 'watch', 'dnd.bind', {'card': card('fake')});
      send(h, 'b', 'dnd.bind', {
        'card': {'ruleSystemId': 'coc7', 'id': 'other'},
      });
      expect(asMap(state(h)['bindings']).keys, ['a']);
      expect(
        h.attachPeer({
          'seat': 'a',
          'cid': 'intruder',
          'role': 'player',
        }).rejected,
        true,
      );
    });
    test('拒绝旧动作和回退；读档保留待答且不会重掷', () {
      approve(h, 'a');
      approve(h, 'b');
      for (final action in [
        'sheet.damage',
        'combat.start',
        'save.share',
        'rollback',
        'char.share',
      ]) {
        send(h, 'host', action);
      }
      expect(state(h)['phase'], 'lobby');
      send(h, 'host', 'dnd.start');
      send(h, 'host', 'dnd.check.request', {
        'seat': 'a',
        'kind': 'skill',
        'key': 'perception',
        'dc': 67,
        'visibility': 'personal',
      });
      final id = asMap(state(h)['requests']).keys.single;
      final own = asMap(h.syncFor('a').state['dnd']);
      expect(asMap(own['requests']).containsKey(id), true);
      expect(asMap(asMap(own['requests'])[id]), isNot(contains('dc')));
      expect(asMap(h.syncFor('b').state['dnd'])['requests'], isEmpty);
      send(h, 'b', 'dnd.check.answer', {'requestId': id});
      expect(state(h)['requests'], isNotEmpty);
      final saved = h.save();
      final restored = restoreHost(saved)!;
      restored.attachPeer({'seat': 'a', 'cid': 'device-a', 'role': 'player'});
      send(restored, 'a', 'dnd.check.answer', {'requestId': id});
      send(restored, 'a', 'dnd.check.answer', {'requestId': id});
      expect(state(restored)['history'], hasLength(1));
      expect(state(restored)['requests'], isEmpty);
      expect(asMap(restored.syncFor('b').state['dnd'])['history'], isEmpty);
    });
    test('暗骰和私密档逐席投递，旁观只收跳号', () {
      approve(h, 'a');
      approve(h, 'b');
      send(h, 'host', 'dnd.start');
      final result = send(h, 'host', 'dnd.check.request', {
        'seat': 'a',
        'kind': 'save',
        'key': 'wis',
        'visibility': 'dm',
        'dc': 14,
      });
      expect(state(h)['history'], hasLength(1));
      for (final plan in result) {
        expect(jsonEncode(plan.msg.toJson()), isNot(contains('save.wis')));
      }
      h.localAssets.add({'name': 'hidden-image'});
      final out = send(h, 'host', 'dnd.share');
      expect(out.where((p) => p.to == 'watch').single.msg, isA<SkipEnvelope>());
      final save = asMap(
        asMap(out.firstWhere((p) => p.to == 'b').msg.toJson()['p'])['save'],
      );
      expect(save['kind'], 'playerView');
      expect(restoreHost(save), isNull);
      for (final marker in [
        'hidden-image',
        'id-a',
        'save.wis',
        '感知豁免',
        'device-a',
      ]) {
        expect(jsonEncode(save), isNot(contains(marker)));
      }
    });
    test('换卡、旧审批、暂停解绑、重绑与坏档保护', () {
      approve(h, 'a');
      final old = binding(h, 'a')['submission'];
      send(h, 'a', 'dnd.bind', {'card': card('alternative')});
      expect(binding(h, 'a')['ready'], false);
      send(h, 'host', 'dnd.review', {
        'seat': 'a',
        'submission': old,
        'approve': true,
        'ackIssues': true,
      });
      expect(binding(h, 'a')['review'], 'pending');
      approve(h, 'a');
      send(h, 'host', 'dnd.start');
      final sub = binding(h, 'a')['submission'];
      final id = binding(h, 'a')['actorId'];
      final actor = asMap(asMap(state(h)['actors'])[id]);
      asMap(asMap(actor['pools'])['hitDice'])['remaining'] = 1;
      send(h, 'host', 'dnd.pause');
      send(h, 'host', 'dnd.unbind', {'seat': 'a', 'submission': sub});
      expect(binding(h, 'a'), isEmpty);
      send(h, 'a', 'dnd.bind', {'card': card('id-a')});
      expect(binding(h, 'a')['actorId'], id);
      final rebound = asMap(asMap(state(h)['actors'])[id]);
      expect(asMap(asMap(rebound['pools'])['hitDice'])['remaining'], 1);
      final bad = h.save();
      asMap(asMap(bad['dnd'])['actors']).clear();
      expect(restoreHost(bad), isNull);
      expect(() => h.adoptSave(bad), throwsFormatException);
      expect(binding(h, 'a')['actorId'], id);
    });
    test('玩家增量和完整同步保持相同视角，使用真实客户端防重', () {
      final client = RoomClient(seat: 'b', role: RoomRole.player);
      client.receive(h.syncFor('b').toJson());
      final p = dndCommand(h.syncFor('a').state, 'a', 'dnd.bind', {
        'card': card('secretId'),
      });
      final plans = h.intent('a', {'op': 'act', 'p': p});
      final packet = plans.singleWhere((plan) => plan.to == 'b').msg.toJson();
      client.receive(packet);
      client.receive(packet);
      expect(client.state['dnd'], h.syncFor('b').state['dnd']);
      expect(jsonEncode(client.state), isNot(contains('secretId')));
      expect(client.lastSeq, h.log.seq);
      final oldSeq = h.log.seq;
      h.intent('a', {'op': 'act', 'p': p});
      expect(h.log.seq, oldSeq);
      h.intent('a', {
        'op': 'act',
        'p': {...p, 'card': card('replacement')},
      });
      expect(binding(h, 'a')['charId'], 'secretId');
    });
    test('负修正、隐藏 DC 与主机重算', () {
      final payload = card('custom');
      final d = asMap(payload['dnd5e']);
      d['attrMethod'] = 'custom';
      d['baseAttributes'] = {
        'str': 11,
        'dex': 13,
        'con': 13,
        'int': 10,
        'wis': 13,
        'cha': 7,
      };
      d['level'] = 1;
      d['classSkillPicks'] = [
        'stealth',
        'perception',
        'acrobatics',
        'athletics',
      ];
      d['backgroundId'] = 'soldier';
      d['expertiseSkills'] = ['stealth', 'perception'];
      final actor = decodeActor(payload, 'hero');
      expect(asMap(actor['attributes'])['wis'], 14);
      expect(asMap(actor['attributes'])['cha'], 8);
      expect(checkBonus(actor, 'skill', 'deception'), -1);
      expect(checkBonus(actor, 'skill', 'stealth'), 6);
    });
    test('个人档按团和席位隔离，不覆盖主持槽；重复档不再落库', () async {
      final dir = await Directory.systemTemp.createTemp('dnd_personal_');
      addTearDown(() => dir.delete(recursive: true));
      final store = FileRoomSaveStore(dir)..loadSync();
      final boot = await bootLocalRoom(
        code: 'AB12CD',
        name: '钟楼',
        nickname: '成员',
        rules: 'dnd5e',
        seat: 'a',
        role: RoomRole.player,
        saveStore: store,
      );
      addTearDown(boot.dispose);
      final syncer = RoomSaveSyncer(
        controller: boot.controller,
        session: boot.session,
      );
      final packet = send(boot.host, 'host', 'dnd.share').single.msg.toJson();
      final personal = asMap(asMap(packet['p'])['save']);
      await syncer.onShared(personal);
      await syncer.onShared(personal);
      await syncer.onShared({...personal, 'forSeat': 'b', 'seq': 900});
      await syncer.onShared({...personal, 'sessionId': 'another', 'seq': 999});
      expect(syncer.receivedCount, 1);
      expect(syncer.skippedStale, 1);
      expect(store.get('AB12CD'), isNull);
      final slot = 'dnd/view/${personal['sessionId']}/a';
      expect(store.list().single, slot);
      final reopened = FileRoomSaveStore(dir)..loadSync();
      expect(reopened.get(slot)?['kind'], 'playerView');
      expect(reopened.get(slot)?['forSeat'], 'a');
      expect(restoreHost(reopened.get(slot)!), isNull);
      for (final invalid in [
        'dnd/view/../a',
        'dnd/view/room/',
        'dnd/view/room/a/b',
        'dnd/other/room/a',
      ]) {
        expect(FileRoomSaveStore.isStructuredSlotKey(invalid), false);
      }
    });
    test('2014 普通、优势、被动、对抗与团体', () {
      final stream = [0.15, 0.60];
      expect(
        rollCheck(() => stream.removeAt(0), 7, advantage: true)['total'],
        20,
      );
      expect(
        rollCheck(
          () => 0,
          9,
          dc: 10,
          advantage: true,
          disadvantage: true,
        )['success'],
        true,
      );
      expect(rollCheck(() => 0.999, -2, dc: 19)['success'], false);
      expect(
        rollCheck(
          () => fail('被动检定不掷骰'),
          2,
          passive: true,
          advantage: true,
        )['total'],
        17,
      );
      expect(groupPassed([true, true, false, false]), true);
      expect(groupPassed([true, true, false, false, false]), false);
      expect(contest(11, 11), 'unchanged');
    });
  });
}
