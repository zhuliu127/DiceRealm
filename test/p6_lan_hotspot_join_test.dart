// P6 热点加入修复：广播多地址 + 网关兜底的单测。
//
// 背景：朋友手机开热点，所有人连同一热点却加不进房间，提示
// `TimeoutException after 0:00:06`。原因是热点主机多网卡（ap0/p2p0/VPN），
// 广播的主地址可能不是客户端能到的那块，甚至只报了 127.0.0.1。
// 修复：摘要带 alts（备选地址），加入方按 base → alts → 本机网关 逐条试。

import 'package:flutter_test/flutter_test.dart';

import 'package:dice_realm/net/lan_discovery.dart' show LanDiscoverer, RoomAnnounce;
import 'package:dice_realm/net/room_endpoint.dart' show RoomEndpoint;

void main() {
  group('RoomAnnounce.alts', () {
    test('toJson / parse 往返保留备选地址', () {
      const RoomAnnounce a = RoomAnnounce(
        code: 'HYUW7U',
        base: 'http://192.168.43.1:4211',
        alts: <String>['http://192.168.49.1:4211', 'http://10.0.0.2:4211'],
        name: '房',
      );
      final Map<String, Object?> json = a.toJson();
      expect(json['alts'], hasLength(2));
      final RoomAnnounce? back = RoomAnnounce.parse(json);
      expect(back, isNotNull);
      expect(back!.alts, <String>['http://192.168.49.1:4211', 'http://10.0.0.2:4211']);
    });

    test('旧摘要没有 alts 字段 → 空列表（向后兼容）', () {
      final RoomAnnounce? a = RoomAnnounce.parse(<String, Object?>{
        'code': 'OLD001',
        'base': 'http://192.168.1.7:4211',
      });
      expect(a, isNotNull);
      expect(a!.alts, isEmpty);
    });

    test('alts 里的非字符串项被忽略', () {
      final RoomAnnounce? a = RoomAnnounce.parse(<String, Object?>{
        'code': 'X1',
        'base': 'http://192.168.1.7:4211',
        'alts': <Object?>['http://192.168.1.8:4211', 42, null, '  '],
      });
      expect(a!.alts, <String>['http://192.168.1.8:4211']);
    });
  });

  group('LanDiscoverer.gatewayBases', () {
    test('网关地址以 .1 结尾且沿用 base 端口', () async {
      final List<String> gs = await LanDiscoverer.gatewayBases(
        base: 'http://192.168.43.1:9999',
      );
      for (final String g in gs) {
        final Uri u = Uri.parse(g);
        expect(u.host.endsWith('.1'), isTrue, reason: g);
        expect(u.port, 9999, reason: g);
      }
    });

    test('最多 3 条且去重', () async {
      final List<String> gs = await LanDiscoverer.gatewayBases();
      expect(gs.length, lessThanOrEqualTo(3));
      expect(gs.toSet().length, gs.length);
    });
  });

  group('加入候选顺序', () {
    test('注入地址在前，presets 顺延去重（热点网关可作为后备）', () {
      final List<String> bases = RoomEndpoint.candidates(
        injected: 'http://127.0.0.1:4211',
        presets: <String>[
          'http://192.168.43.1:4211',
          'http://192.168.43.1:4211',
          'http://192.168.49.1:4211',
        ],
      );
      expect(bases.first, 'http://127.0.0.1:4211');
      expect(bases, <String>[
        'http://127.0.0.1:4211',
        'http://192.168.43.1:4211',
        'http://192.168.49.1:4211',
      ]);
    });
  });
}
