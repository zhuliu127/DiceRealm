// test/p6_lan_probe_test.dart — 源地址修正与 UDP 探测应答
import 'dart:io';
import 'package:dice_realm/net/lan_discovery.dart';
import 'package:flutter_test/flutter_test.dart';

RoomAnnounce _ann(String base) =>
    RoomAnnounce(code: 'ABC123', base: base, name: 'probe-room');

// 与并发运行的建房、扫房测试隔离，避免其他 UDP 监听者收到本用例的探测报文。
Future<int> _testPort() async {
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final port = socket.port;
  socket.close();
  return port;
}

void main() {
  test('scan 用 UDP 源地址覆盖广播里的 base', () async {
    final port = await _testPort();
    final LanBroadcaster b =
        LanBroadcaster(targetPort: port, targetAddress: '127.0.0.1');
    await b.start(() => _ann('http://10.255.0.9:4211'));
    addTearDown(b.stop);

    final List<RoomAnnounce> found = await LanDiscoverer.scan(
      listenPort: port,
      timeout: const Duration(milliseconds: 1200),
    );
    expect(found, isNotEmpty);
    expect(found.first.sourceBase, startsWith('http://127.0.0.1:'));
    // 广播里那个 10.255 死地址不应被当成 sourceBase
    expect(found.first.sourceBase.contains('10.255.0.9'), isFalse);
  });

  test('probe 收到应答并按应答源地址给出可到 base', () async {
    final port = await _testPort();
    final LanBroadcaster b =
        LanBroadcaster(targetPort: port, targetAddress: '255.255.255.255');
    await b.start(() => _ann('http://10.255.0.9:4211'));
    addTearDown(b.stop);

    final List<String> bases = await LanDiscoverer.probe(
      code: 'ABC123',
      listenPort: port,
      timeout: const Duration(milliseconds: 1500),
    );
    expect(bases, isNotEmpty);
    expect(bases.first, contains(':4211'));
    expect(bases.first.contains('10.255.0.9'), isFalse);
  });
}
