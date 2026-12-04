// ============================================================
// test/audit_lan_reconnect_test.dart — 局域网重连 / 顶号 / 昵称回归（真 socket）
//
// 覆盖审计里的具体问题：
//   ① 客户端**异常断开**（发了 WebSocket close，但没发应用层 bye）时，
//      权威端必须把人标成离线；旧实现只在 bye 分支调 detachPeer，
//      成员一直 online:true（KP 看到幽灵玩家、座位也回收不了）。
//   ② 同座位**顶号重连**时，旧 socket 的 onDone 是异步的，不能把
//      `_peers[seat]` 里的**新**连接删掉（否则新连接一进就被判离线）。
//   ③ 局域网 hello 必须带昵称：缺了它服务端只能拿座位名（p1/p2）当昵称。
//   ④ maxPlayers / allowSpectate 必须真的生效（旧实现把座位表写死）。
//   ⑤ 云端 `peer.close(oldCid)` 不能把同座位的新连接标成离线（顶号竞态）。
//
// 铁律：只绑 127.0.0.1 / 端口 0，真 socket、真握手，但不碰外网。
// ============================================================

import 'dart:async';
import 'dart:convert' show jsonDecode, jsonEncode;
import 'dart:io' show WebSocket;

import 'package:dice_realm/domain/js_compat.dart' show asMap, jsStr, jsTruthy;
import 'package:dice_realm/domain/room_model_host_core.dart' show RoomHost;
import 'package:dice_realm/domain/room_types.dart' show kHostSeat;
import 'package:dice_realm/net/cloud_room.dart' show CloudRoomHostLink, CloudSocket;
import 'package:dice_realm/net/lan_client.dart';
import 'package:dice_realm/net/lan_server.dart';
import 'package:dice_realm/net/room_frame.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/room_fakes.dart' show roomHostOpts;
import 'support/room_ui_harness.dart' show RoomUiFixture;

/// 反复等到条件成立（真网络往返，给足余量）。
Future<bool> _waitFor(bool Function() cond, {int tries = 80}) async {
  for (var i = 0; i < tries; i++) {
    if (cond()) return true;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  return cond();
}

/// 权威端花名册里某座位的成员（没有返回空 Map）。
Map<String, Object?> _member(RoomHost host, String seat) {
  for (final Object? m in (host.state['members'] as List?) ?? <Object?>[]) {
    final Map<String, Object?> mm = asMap(m);
    if (jsStr(mm['seat']) == seat) return mm;
  }
  return <String, Object?>{};
}

String _code(RoomHost host) => jsStr(asMap(host.state['meta'])['code']);

/// 一条裸 WebSocket：直接发 hello，拿到 joined（用于模拟「不发 bye 的断线」）。
Future<WebSocket> _rawHello(
  int port,
  Map<String, Object?> hello, {
  required List<Map<String, Object?>> inbox,
}) async {
  final ws = await WebSocket.connect('ws://127.0.0.1:$port/ws');
  ws.listen((Object? raw) {
    try {
      final Object? obj = jsonDecode(raw as String);
      if (obj is Map) inbox.add(obj.cast<String, Object?>());
    } catch (_) {}
  }, onError: (Object _) {}, cancelOnError: false);
  ws.add(jsonEncode(RoomFrame(RoomFrameKind.hello, hello).toJson()));
  return ws;
}

bool _hasKind(List<Map<String, Object?>> inbox, String kind) =>
    inbox.any((Map<String, Object?> m) => jsStr(m['k']) == kind);

void main() {
  group('局域网重连与顶号（真 socket）', () {
    test('异常断开（只关 socket、不发 bye）：成员必须被标成离线', () async {
      final f = RoomUiFixture()..bootSync(inGame: true);
      final server = LanServer(host: f.host, port: 0);
      addTearDown(() async => server.stop());
      final start = await server.start();
      expect(start.ok, isTrue, reason: '启动失败：${start.error}');

      final inbox = <Map<String, Object?>>[];
      final ws = await _rawHello(
        server.boundPort,
        <String, Object?>{
          'code': _code(f.host),
          'seat': 'p1',
          'role': 'player',
          'cid': 'dev-abnormal',
          'nickname': '阿明',
        },
        inbox: inbox,
      );
      expect(await _waitFor(() => _hasKind(inbox, RoomFrameKind.joined)), isTrue,
          reason: 'hello 后必须收到 joined');
      expect(await _waitFor(() => jsTruthy(_member(f.host, 'p1')['online'])),
          isTrue, reason: '加入后应在线');

      // 只关 socket，不发 bye —— 这就是「切后台被杀 / 断网」的样子。
      await ws.close();
      expect(
        await _waitFor(() => !jsTruthy(_member(f.host, 'p1')['online'])),
        isTrue,
        reason: '没发 bye 也要靠 onDone 把人标离线，否则一直是幽灵在线',
      );
    });

    test('同座位顶号：新连接的 sync / 消息不受旧连接 onDone 影响', () async {
      final f = RoomUiFixture()..bootSync(inGame: true);
      final server = LanServer(host: f.host, port: 0);
      addTearDown(() async => server.stop());
      await server.start();
      final base = 'http://127.0.0.1:${server.boundPort}';
      final code = _code(f.host);

      final first = LanClient(base: base, seat: 'p1', code: code);
      addTearDown(() async => first.dispose());
      expect((await first.connect()).ok, isTrue);

      // 第二个连接抢同一个座位（重连顶号的常态）。
      final second = LanClient(base: base, seat: 'p1', code: code);
      addTearDown(() async => second.dispose());
      final r2 = await second.connect();
      expect(r2.ok, isTrue, reason: '同座重连不该被拒：${r2.error}');

      // 旧连接被服务端关掉是预期行为；关键是**新**连接不被误删。
      expect(
        await _waitFor(() => second.client.lastSeq > 0),
        isTrue,
        reason: '新连接必须能收到 sync（说明 _peers 里留的是它）',
      );
      expect(second.link.name, 'connected');
      expect(await _waitFor(() => jsTruthy(_member(f.host, 'p1')['online'])),
          isTrue, reason: '顶号后该座位仍应在线');

      // 新连接发的 intent 必须真的到达权威端（旧实现会把新 socket 删掉，
      // 于是后续消息全部丢失）。
      final int before = f.host.log.seq;
      second.sendIntent('chat', <String, Object?>{'text': '顶号后的消息'});
      expect(await _waitFor(() => f.host.log.seq > before), isTrue,
          reason: '顶号后的新连接必须还能发消息');
    });

    test('hello 带昵称：权威端成员表里是玩家名，不是座位名', () async {
      final f = RoomUiFixture()..bootSync(inGame: true);
      final server = LanServer(host: f.host, port: 0);
      addTearDown(() async => server.stop());
      await server.start();

      final client = LanClient(
        base: 'http://127.0.0.1:${server.boundPort}',
        seat: '',
        code: _code(f.host),
        nickname: '阿明',
      );
      addTearDown(() async => client.dispose());
      final joined = await client.connect();
      expect(joined.ok, isTrue, reason: joined.error);

      final String seat = joined.seat ?? '';
      expect(seat, isNotEmpty);
      expect(
        await _waitFor(() => jsStr(_member(f.host, seat)['nickname']) == '阿明'),
        isTrue,
        reason: '昵称必须随 hello 上送；否则只剩座位名，KP 分不清谁是谁',
      );
      expect(jsStr(_member(f.host, seat)['nickname']), isNot(seat));
    });

    test('maxPlayers=1 时第二个玩家被拒；allowSpectate=false 时旁观被拒', () async {
      final host = RoomHost(roomHostOpts(
        meta: <String, Object?>{
          'code': 'lim001',
          'name': '限员房',
          'kpName': '老 K',
          'maxPlayers': 1,
          'allowSpectate': false,
        },
      ));
      final server = LanServer(host: host, port: 0);
      addTearDown(() async => server.stop());
      await server.start();
      final base = 'http://127.0.0.1:${server.boundPort}';

      final p1 = LanClient(
        base: base,
        seat: '',
        code: 'lim001',
        cid: 'dev-limit-1',
      );
      addTearDown(() async => p1.dispose());
      final r1 = await p1.connect();
      expect(r1.ok, isTrue, reason: r1.error);
      expect(p1.seat, 'p1');

      // 第二个玩家（**不同设备**：同 cid 会被当成同设备重连回原座）。
      final p2 = LanClient(
        base: base,
        seat: '',
        code: 'lim001',
        cid: 'dev-limit-2',
      );
      addTearDown(() async => p2.dispose());
      final r2 = await p2.connect();
      expect(r2.ok, isFalse, reason: '玩家席上限必须生效');
      expect(r2.error, 'ROOM_FULL');

      // 旁观被明确关闭 → 也必须被拒（旧实现会分到 sp1）。
      final sp = LanClient(
        base: base,
        seat: '',
        code: 'lim001',
        role: 'spectator',
        cid: 'dev-limit-3',
      );
      addTearDown(() async => sp.dispose());
      final rs = await sp.connect();
      expect(rs.ok, isFalse, reason: 'allowSpectate=false 时旁观不能进');
      expect(rs.error, 'ROOM_FULL');
    });
  });

  group('云端顶号：旧连接 peer.close 不能把新连接标离线', () {
    test('peer.open(newCid) 后再 peer.close(oldCid)：成员仍在线', () async {
      final host = RoomHost(roomHostOpts(
        meta: <String, Object?>{
          'code': 'cld001',
          'name': '云端房',
          'kpName': '老 K',
        },
      ));
      final socket = _FakeSocket();
      final link = CloudRoomHostLink(
        base: 'http://relay.example.invalid',
        host: host,
        code: 'cld001',
        hostToken: 'HT',
        deviceId: 'dev-kp',
        socket: socket,
      );
      addTearDown(link.stop);
      final started = await link.start(name: '云端房', kpName: '老 K');
      expect(started.ok, isTrue, reason: started.error);

      socket.push(<String, Object?>{
        'k': 'peer.open',
        'cid': 'cid-old',
        'seat': 'p1',
        'role': 'player',
        'nickname': '阿明',
      });
      expect(jsTruthy(host.roster.bySeat['p1']?['online']), isTrue);

      // 顶号：中继先发新连接的 peer.open，再补发旧连接的 peer.close。
      socket.push(<String, Object?>{
        'k': 'peer.open',
        'cid': 'cid-new',
        'seat': 'p1',
        'role': 'player',
        'nickname': '阿明',
      });
      socket.push(<String, Object?>{
        'k': 'peer.close',
        'cid': 'cid-old',
        'seat': 'p1',
      });

      expect(jsTruthy(host.roster.bySeat['p1']?['online']), isTrue,
          reason: '关掉的是旧 cid，新连接还活着 —— 不能把座位标成离线');
      expect(jsStr(host.roster.bySeat['p1']?['cid']), 'cid-new');
    });

    test('当前 cid 的 peer.close 才真的标离线', () async {
      final host = RoomHost(roomHostOpts(
        meta: <String, Object?>{
          'code': 'cld002',
          'name': '云端房',
          'kpName': '老 K',
        },
      ));
      final socket = _FakeSocket();
      final link = CloudRoomHostLink(
        base: 'http://relay.example.invalid',
        host: host,
        code: 'cld002',
        hostToken: 'HT',
        deviceId: 'dev-kp',
        socket: socket,
      );
      addTearDown(link.stop);
      await link.start(name: '云端房', kpName: '老 K');

      socket.push(<String, Object?>{
        'k': 'peer.open',
        'cid': 'cid-1',
        'seat': 'p2',
        'role': 'player',
        'nickname': '阿强',
      });
      socket.push(<String, Object?>{
        'k': 'peer.close',
        'cid': 'cid-1',
        'seat': 'p2',
      });
      expect(jsTruthy(host.roster.bySeat['p2']?['online']), isFalse,
          reason: '真正断线的连接必须标离线（不能为了修顶号而不再下线）');
    });
  });

  group('云端房间状态上报', () {
    test('host.ok 之后会发 hub.meta（目录不再永远「招募中」）', () async {
      final host = RoomHost(roomHostOpts(
        meta: <String, Object?>{
          'code': 'cld003',
          'name': '状态房',
          'kpName': '老 K',
          'status': 'IN_GAME',
        },
      ));
      final socket = _FakeSocket();
      final link = CloudRoomHostLink(
        base: 'http://relay.example.invalid',
        host: host,
        code: 'cld003',
        hostToken: 'HT',
        deviceId: 'dev-kp',
        socket: socket,
      );
      addTearDown(link.stop);
      await link.start(name: '状态房', kpName: '老 K');
      final metas = socket.sentFrames
          .where((Map<String, Object?> m) => jsStr(m['k']) == 'hub.meta')
          .toList();
      expect(metas, isNotEmpty, reason: '必须上报房间状态，否则目录里一直是 RECRUITING');
      expect(asMap(metas.first['meta'])['status'], 'IN_GAME');
    });
  });

  test('kHostSeat 常量仍是 host（护栏：别把 KP 座位改名）', () {
    expect(kHostSeat, 'host');
  });
}

/// 内存 CloudSocket：记录发出的帧，可注入中继下行帧。
class _FakeSocket implements CloudSocket {
  final List<Map<String, Object?>> sentFrames = <Map<String, Object?>>[];
  void Function(String)? _onText;
  void Function()? _onClosed;

  @override
  Future<void> connect(String url) async {
    // 中继握手结束：异步回一帧 host.ok，模拟真实时序。
    scheduleMicrotask(() {
      push(<String, Object?>{'k': 'host.ok'});
    });
  }

  @override
  void send(String text) {
    try {
      final Object? obj = jsonDecode(text);
      if (obj is Map) sentFrames.add(obj.cast<String, Object?>());
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    _onClosed?.call();
  }

  @override
  set onText(void Function(String text)? v) => _onText = v;

  @override
  set onClosed(void Function()? v) => _onClosed = v;

  void push(Map<String, Object?> frame) => _onText?.call(jsonEncode(frame));
}
