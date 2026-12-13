// ============================================================
// test/v25138_act_idempotency_test.dart — P2-22 act 帧幂等
//
// 断线重连时客户端会把 _queue 里未确认的 act 帧原样重发；没有 id 去重，
// 非幂等动作（伤害/推进轮次/发牌）会被结算两次。这里用真 socket 验证：
// 两帧同 id ⇒ 只结算一次，且服务端 duplicateActs 记 1。
// ============================================================

import 'dart:async';

import 'package:dice_realm/domain/js_compat.dart' show asMap;
import 'package:dice_realm/net/lan_client.dart';
import 'package:dice_realm/net/lan_server.dart';
import 'package:dice_realm/net/room_frame.dart';
import 'package:dice_realm/domain/room_types.dart' show RoomIntent;
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart';

void main() {
  test('同一 act id 重复到达只结算一次（P2-22）', () async {
    final RoomUiFixture f = RoomUiFixture()..bootSync(inGame: true);
    final LanServer server = LanServer(host: f.host, port: 0);
    addTearDown(() async => server.stop());
    final LanServerStart start = await server.start();
    expect(start.ok, isTrue, reason: '启动失败：${start.error}');

    final String code = '${asMap(f.host.state['meta'])['code'] ?? ''}';
    final LanClient client = LanClient(
      base: 'http://127.0.0.1:${server.boundPort}',
      seat: 'p1',
      code: code,
    );
    addTearDown(() async => client.dispose());

    final RoomJoinResult joined = await client.connect();
    expect(joined.ok, isTrue, reason: '加入失败：${joined.error}');
    for (var i = 0; i < 40 && client.client.lastSeq == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    final int before = f.host.log.seq;
    RoomFrame dupFrame() => RoomFrame(RoomFrameKind.act, <String, Object?>{
          'op': RoomIntent.act,
          'id': 'dup-1',
          'p': <String, Object?>{'op': 'chat', 'text': 'hello-once'},
        });

    client.sendFrameForTest(dupFrame());
    client.sendFrameForTest(dupFrame());
    for (var i = 0; i < 40 && f.host.log.seq == before; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    // 给第二帧留出被处理（并丢弃）的时间
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(server.duplicateActs, 1, reason: '第二帧应被幂等去重');
    expect(f.host.log.seq, before + 1, reason: '同一 id 只应产生一条日志');
  });

  test('不同 act id 正常各结算一次（P2-22 反向）', () async {
    final RoomUiFixture f = RoomUiFixture()..bootSync(inGame: true);
    final LanServer server = LanServer(host: f.host, port: 0);
    addTearDown(() async => server.stop());
    final LanServerStart start = await server.start();
    expect(start.ok, isTrue, reason: '启动失败：${start.error}');

    final String code = '${asMap(f.host.state['meta'])['code'] ?? ''}';
    final LanClient client = LanClient(
      base: 'http://127.0.0.1:${server.boundPort}',
      seat: 'p1',
      code: code,
    );
    addTearDown(() async => client.dispose());
    final RoomJoinResult joined = await client.connect();
    expect(joined.ok, isTrue, reason: '加入失败：${joined.error}');
    for (var i = 0; i < 40 && client.client.lastSeq == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    final int before = f.host.log.seq;
    for (final id in <String>['a-1', 'a-2']) {
      client.sendFrameForTest(RoomFrame(RoomFrameKind.act, <String, Object?>{
        'op': RoomIntent.act,
        'id': id,
        'p': <String, Object?>{'op': 'chat', 'text': 'msg-$id'},
      }));
    }
    for (var i = 0; i < 60 && f.host.log.seq < before + 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(server.duplicateActs, 0);
    expect(f.host.log.seq, before + 2, reason: '不同 id 应各自结算');
  });
}
