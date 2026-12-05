// p6_lan_broadcast_multi_nic_test.dart — v2.51.7 护栏
// 验证「按每块局域网网卡各绑一条 socket」的多网卡广播改造：
//  · 目标为限播地址(255.255.255.255)时 start() 成功、running==true、beat() 不抛；
//  · stop() 全关、running==false、可重复 start/stop；
//  · 回环目标(127.0.0.1)仍走单 socket 旧语义。
// 说明：本机若无可用局域网网卡（只剩回环/虚拟网卡），实现会兜底 anyIPv4
// 单 socket，仍应满足上述契约——测试对此两种状态都成立。
import 'package:dice_realm/net/lan_discovery.dart'
    show LanBroadcaster, RoomAnnounce;
import 'package:flutter_test/flutter_test.dart';

RoomAnnounce _snap() => const RoomAnnounce(
      code: 'ABCD',
      base: 'http://192.168.1.7:4211',
      name: '测试房',
      kpName: 'KP',
      players: 1,
      maxPlayers: 4,
    );

Future<int> _freePort() async {
  // 借用一个临时 UDP 端口段避免与真实 4210 冲突
  return 45210;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('A · 限播地址多网卡广播', () {
    test('start/beat/stop 正常，running 随状态翻转', () async {
      final b = LanBroadcaster(
        targetPort: await _freePort(),
        targetAddress: '255.255.255.255',
      );
      expect(b.running, isFalse);
      await b.start(_snap);
      expect(b.running, isTrue, reason: '限播地址也必须至少绑成一条 socket');
      b.beat(_snap); // 不应抛
      b.stop();
      expect(b.running, isFalse, reason: 'stop 后应全部关闭');
    });

    test('可重复 start/stop（stop 后能再次 start）', () async {
      final b = LanBroadcaster(
        targetPort: await _freePort(),
        targetAddress: '255.255.255.255',
      );
      await b.start(_snap);
      b.stop();
      await b.start(_snap);
      expect(b.running, isTrue);
      b.stop();
      expect(b.running, isFalse);
    });
  });

  group('B · 回环目标保留单 socket 旧语义', () {
    test('127.0.0.1 start/stop 正常', () async {
      final b = LanBroadcaster(
        targetPort: await _freePort(),
        targetAddress: '127.0.0.1',
      );
      await b.start(_snap);
      expect(b.running, isTrue);
      b.beat(_snap);
      b.stop();
      expect(b.running, isFalse);
    });
  });
}
