import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/room_model.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_rules.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/domain/dnd5e/room/sheet_codec.dart';
import 'package:dice_realm/domain/dnd5e/room/combat.dart';
import 'package:dice_realm/domain/dnd5e/room/magic.dart';
import 'package:dice_realm/net/cloud_room.dart';
import 'package:dice_realm/net/lan_discovery.dart';
import 'package:dice_realm/net/lan_server.dart';
import 'package:dice_realm/net/lan_client.dart';
import 'package:dice_realm/repo/recent_room_credential.dart';
import 'package:dice_realm/repo/room_save_store.dart';
import 'package:dice_realm/ui/room/room_boot.dart';
import 'package:dice_realm/ui/room/room_entry_page.dart';
import 'package:dice_realm/ui/room/room_invite.dart';
import 'package:dice_realm/ui/room/room_resume.dart';
import 'package:dice_realm/ui/room/resume_mode_dialog.dart';

import 'support/app_harness.dart';
import 'dnd_room_stage_test.dart' show table, approve, binding;
import 'p10_t1_cloud_room_test.dart'
    show FakeRelay, FakeCloudSocket, FakeCloudHttp;

class _Recorder implements CloudHttpTransport {
  final requests = <Uri>[];
  final sent = <Map<String, Object?>>[];
  @override
  Future<CloudHttpResponse> postJson(Uri url, Map<String, Object?> body) async {
    requests.add(url);
    sent.add(body);
    return const CloudHttpResponse(
      ok: false,
      status: 404,
      json: {'error': 'not_found'},
    );
  }
}

void main() {
  for (final race in ['human', 'dwarf']) {
    test('$race 高敏低力量角色从名册进房，重甲 AC、速度与隐匿一致', () {
      final card = generateOneDnd5e(
        forcedClassId: 'fighter',
        forcedRaceId: race,
        level: 1,
        rng: () => 0.32,
      );
      final d = asMap(card.raw['dnd5e']);
      asMap(d['baseAttributes']).addAll({'str': 8, 'dex': 16});
      d['shieldEquipped'] = false;
      d['fightingStyle'] = '箭术';
      card.raw['armors'] = [
        {
          'name': '全身板甲',
          'category': '重甲',
          'baseAc': 18,
          'maxDex': 0,
          'strReq': 15,
          'stealthDisadv': true,
          'equipped': true,
        },
      ];
      recalcDnd5e(card);
      final stats = asMap(card.raw['derivedStats']);
      expect(stats['ac'], 18);
      expect(stats['speed'], race == 'dwarf' ? 25 : 20);
      final actor = decodeActor(dndCardPayload(card), 'hero');
      for (final k in ['ac', 'speed', 'stealthDisadv']) {
        expect(asMap(actor['stats'])[k], stats[k], reason: k);
      }
      expect(stats['stealthDisadv'], isTrue);
    });
  }

  final old = cloudHttp;
  tearDown(() {
    cloudHttp = old;
  });
  for (final rule in ['coc7', 'dnd5e']) {
    testWidgets('$rule 邀请自动填充与空地址公网路由', (t) async {
      final http = _Recorder();
      cloudHttp = http;
      final settings = await newMemorySettings();
      settings.roomBase = 'http://203.0.113.10/room/';
      await pumpApp(
        t,
        settings: settings,
        home: RoomEntryPage(initialRule: rule),
      );
      final invite = find.byKey(RoomEntryKeys.invite);
      await t.enterText(
        invite,
        '房间号：t2rk99，服务地址：http://192.168.43.21:4211（骰境TRPG）',
      );
      await t.pump();
      String field(Key k) =>
          t.widget<TextField>(find.byKey(k)).controller!.text;
      expect(field(RoomEntryKeys.joinCode), 'T2RK99');
      expect(field(RoomEntryKeys.joinBase), 'http://192.168.43.21:4211');
      await t.enterText(invite, '骰境TRPG 房间 abc123');
      await t.pump();
      expect(field(RoomEntryKeys.joinBase), isEmpty);
      expect(http.requests, isEmpty);
      final button = find.byKey(RoomEntryKeys.joinSubmit);
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(
        http.requests.single.toString(),
        'http://203.0.113.10/room/api/rooms/abc123/join',
      );
      expect(http.sent.single['role'], 'player');
      expect(find.textContaining('公网加入失败'), findsOneWidget);
      await t.enterText(
        invite,
        const RoomInvite('ZZ9797', 'https://other.example.com/game').text,
      );
      await t.pump();
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(
        http.requests.last.toString(),
        'https://other.example.com/game/api/rooms/zz9797/join',
      );
      expect(settings.roomBase, 'http://203.0.113.10/room/');
    });
  }
  test('邀请兼容旧编号，拒绝截断、地址夹带凭据或多条邀请', () {
    expect(
      normalizeCloudBase('http://203.0.113.10/'),
      'http://203.0.113.10/room',
    );
    expect(
      RoomInvite.parse(
        '房间号 123456 服务地址 http://192.168.1.3:4211 https://other.example.org',
      ),
      isNull,
    );
    expect(RoomInvite.parse('a123bc')!.code, 'A123BC');
    expect(RoomInvite.parse('房间号 abc123（骰境TRPG）')!.base, isEmpty);
    expect(RoomInvite.parse('房间号【1234567】'), isNull);
    expect(RoomInvite.parse('房间号 7777777'), isNull);
    expect(
      RoomInvite.parse('房间号 123456 服务地址 https://test:x@example.org'),
      isNull,
    );
    expect(RoomInvite.parse('房间号 123456 服务地址 http://999.1.2.3:66666'), isNull);
    expect(RoomInvite.parse('房间号 123456 房间号 666666'), isNull);
    expect(
      RoomInvite.parse('房间号 123456\r\n服务器地址：10.1.2.3:4211')!.base,
      '10.1.2.3:4211',
    );
  });
  test('C开热点 A主持 B接收A的源地址，不推断网关，兼容多个网卡和自定端口', () {
    final a = lanInterfacePriority('wlan0', '172.20.10.4');
    for (final name in ['ap0', 'rmnet_data0', 'tun0', 'p2p0']) {
      expect(lanInterfacePriority(name, '192.168.43.1'), lessThan(a));
    }
    expect(lanInterfacePriority('wlan0', '127.0.0.1'), 0);
    final message = const RoomAnnounce(
      code: 'AB1234',
      base: 'http://10.3.4.55:5311',
      alts: [
        'http://127.0.0.1:5311',
        'http://172.20.10.4:5311',
        'http://192.168.5.88:5311',
      ],
    );
    final received = RoomAnnounce.parse(message.toJson())!
        .touched(null, 'http://172.20.10.4:5311');
    expect(received.joinBases, [
      'http://172.20.10.4:5311',
      'http://10.3.4.55:5311',
      'http://192.168.5.88:5311',
    ]);
  });
  test('个人档优先使用 forSeat，旧主持令牌不能使玩家开房', () async {
    final host = RoomHost(RoomHostOptions(meta: {'code': 'AB12CD'}));
    host.attachPeer({'seat': 'p2', 'role': 'player', 'nickname': '乙'});
    final save = host.save()..addAll({'personal': true, 'forSeat': 'p2'});
    asMap(save['meta']).addAll({'role': 'kp', 'seat': 'host'});
    const stale = RecentRoomCredential(
      roomCode: 'ab12cd',
      role: 'kp',
      seat: 'host',
      hostToken: 'stale',
    );
    final (boot, _) = await resumeLocalRoom(save, credential: stale);
    addTearDown(boot.dispose);
    expect(boot.session.role, 'player');
    expect(boot.session.seat, 'p2');
    expect(boot.session.exportSave(), isNull);
    final service = RoomResumeService(store: InMemoryRoomSaveStore());
    for (final mode in [ResumeMode.cloud, ResumeMode.lan]) {
      expect(
        (await service.run(save, stale, mode)).errorKey,
        'identity_mismatch',
      );
    }
    expect(() => resumeViewFromSave({'personal': true}), throwsFormatException);
    expect(
      resumeViewFromSave(
        {
          'meta': {'code': 'AB12CD'},
        },
        credential: const RecentRoomCredential(
          roomCode: 'ab12cd',
          role: 'spectator',
          seat: 'sp2',
        ),
      ).role,
      'spectator',
    );
  });
  test('大小写旧记录取最近一次，清除同时失效', () {
    final previous = recentCredentialStore;
    addTearDown(() => recentCredentialStore = previous);
    recentCredentialStore = MemoryRecentCredentialStorage()
      ..writeAll({
        'rooms': [
          {'roomCode': 'AB12CD', 'role': 'kp'},
          {'roomCode': 'ab12cd', 'role': 'player', 'seat': 'p2'},
        ],
      });
    expect(loadRecentCredentialFlexible('AB12CD')?.seat, 'p2');
    clearRecentCredential('ab12cd');
    expect(loadRecentCredentialFlexible('AB12CD'), isNull);
  });
  test('LAN 主机重新读档时，新设备不会占去老玩家的座位', () async {
    final host = RoomHost(
      RoomHostOptions(meta: {'code': 'AB12CD', 'maxPlayers': 4}),
    );
    host.attachPeer({'seat': 'p1', 'role': 'player', 'cid': 'device-a'});
    host.adoptSave(host.save());
    final server = LanServer(host: host, port: 0);
    expect((await server.start()).ok, true);
    addTearDown(server.stop);
    for (final id in ['device-b', 'device-a']) {
      final c = LanClient(
        base: 'http://127.0.0.1:${server.boundPort}',
        seat: '',
        code: 'AB12CD',
        cid: id,
      );
      addTearDown(c.dispose);
      expect((await c.connect()).ok, true);
      expect(c.seat, id == 'device-a' ? 'p1' : 'p2');
    }
  });
  test('DND 云端重连更换连接号但保留座位和审卡结果', () async {
    final relay = FakeRelay();
    cloudHttp = FakeCloudHttp(relay);
    const base = 'https://relay.example.com/room';
    final h = table();
    final host = CloudRoomHostLink(
      base: base,
      host: h,
      socket: FakeCloudSocket(relay: relay),
    );
    host.onPlans = host.pump;
    addTearDown(host.stop);
    expect((await host.start(name: '测试团', kpName: 'DM')).ok, true);
    CloudRoomClient peer() => CloudRoomClient(
      base: base,
      code: 'AB12CD',
      supportsDnd: true,
      socket: FakeCloudSocket(relay: relay),
    );
    final c1 = peer();
    expect((await c1.connect()).ok, true);
    approve(h, 'p1');
    final actor = binding(h, 'p1')['actorId'];
    final cid = h.roster.get('p1')!['cid'];
    await c1.dispose();
    final c2 = peer();
    addTearDown(c2.dispose);
    expect((await c2.connect()).ok, true);
    expect(c2.client.state['dnd'], isNotNull);
    expect(h.roster.order, ['p1']);
    expect(h.roster.get('p1')!['cid'], isNot(cid));
    expect(binding(h, 'p1')['actorId'], actor);
  });
  test('CoC 重伤昏迷后再次受小伤到零仍濒死，避免昏迷检定不报告死亡', () {
    final h = RoomHost(
      RoomHostOptions(rules: const CocRules(), rng: () => 0.99),
    );
    h.attachPeer({'seat': 'p1', 'role': 'player'});
    final status = <String, Object?>{
      'currentHP': 12,
      'maxHP': 12,
      'body': '正常',
    };
    h.roster.get('p1')!['sheet'] = <String, Object?>{
      'name': '乙',
      'status': status,
    };
    void damage(int n) => h.intent('host', {
      'op': 'act',
      'p': {'op': 'sheet.damage', 'seat': 'p1', 'amount': n},
    });
    damage(7);
    expect(status['body'], '重伤');
    expect(status['unconscious'], true);
    expect(asList(h.state['logs']).toString(), isNot(contains('濒死 CON 检定失败')));
    damage(5);
    expect(status['dying'], true);
  });
  test('DND 力竭逐级生效，移除、恢复和重复应用不会永久扣减生命上限', () {
    final a = <String, Object?>{
      'hp': 25,
      'maxHp': 25,
      'lifeState': 'active',
      'stats': {'speed': 30},
      'pools': <String, Object?>{},
    };
    setExhaustion(a, 1);
    expect(checkDisadvantage(a), true);
    expect(walkingSpeed(a), 30);
    setExhaustion(a, 2);
    expect(walkingSpeed(a), 15);
    expect(saveDisadvantage(a, 'con'), false);
    setExhaustion(a, 3);
    expect(saveDisadvantage(a, 'con'), true);
    expect(attackPenalty(a, {}), true);
    setExhaustion(a, 4);
    setExhaustion(a, 4);
    expect(a['maxHp'], 12);
    expect(a['hp'], 12);
    setExhaustion(a, 5);
    expect(walkingSpeed(a), 0);
    recover(a, true, true);
    expect(a['maxHp'], 12);
    recover(a, true, true);
    expect(a['maxHp'], 25);
    expect(a['hp'], 25);
    setExhaustion(a, 6);
    expect(a['lifeState'], 'dead');
  });
}
