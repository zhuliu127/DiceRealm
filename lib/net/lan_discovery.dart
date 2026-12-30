// ============================================================
// net/lan_discovery.dart — P6 房间发现（UDP 广播，端口 4210）
//
// 对应旧版 `RoomLan.discover()` + 外壳的 `lanDiscover()`。
// 旧版这两件事都在 Java 外壳里做（网页层开不了 UDP），Dart 侧直接自己做。
//
// ★ 旧版踩过的三个坑，这里逐个处理：
//   1. `wifi: false` 必须在摘要里透出去 —— 服务端只拿到回环地址时，
//      这间房只有自己能进，邀请链接对同伴是死路。界面要在**建房之前**
//      就提示，而不是让用户拿两台手机试半天。
//   2. 扫描超时要在**调用方**兜底 —— 这里 scan() 自己保证不超时挂住，
//      但调用方仍应再套一层（权限被拒时 socket 可能静默失败）。
//   3. 「发现了但刚关了」是常态 —— 摘要带 1 秒心跳，2 秒没心跳就当过期，
//      界面不能一直显示一间已经消失的房。
// ============================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'multicast_lock.dart' show MulticastLock;
import 'room_frame.dart'
    show kRoomDiscoverPort, kRoomFrameVersion, kRoomServicePort;
import '../domain/safe.dart';

/// 一条房间摘要（广播出去 / 被发现的形状）。
///
/// 字段对齐旧版 `RoomLan.asRoomEntry()`，多一个 `base`（用来拼「加入」地址）
/// 和 `wifi`（是不是真的连了 WiFi）。
bool usableLanIp(String ip) {
  final addr = InternetAddress.tryParse(ip);
  if (addr == null || addr.type != InternetAddressType.IPv4) return false;
  final v = addr.rawAddress;
  return v[0] == 10 || (v[0] == 192 && v[1] == 168) ||
      (v[0] == 172 && v[1] >= 16 && v[1] <= 31);
}

// A Wi-Fi client may also have private addresses on cellular and VPN.
int lanInterfacePriority(String name, String ip) {
  if (!usableLanIp(ip)) return 0;
  final n = name.toLowerCase();
  if (RegExp(r'^(rmnet|ccmni|pdp|wwan|v4-|clat|tun|tap|wg|utun|ppp|ipsec|vpn|p2p|dummy|lo\d*$|veth|docker|virbr|tailscale|r_rmnet|mobile)').hasMatch(n)) return 0;
  if (RegExp(r'^(ap\d|swlan|softap|wlan_ap|bridge|br-|eth)').hasMatch(n)) return 200;
  if (RegExp(r'^(wlan|wifi|wi-fi|wl[a-z]|en0$)').hasMatch(n)) return 300;
  return 100;
}

class RoomAnnounce {
  const RoomAnnounce({
    required this.code,
    required this.base,
    this.alts = const <String>[],
    this.sourceBase = '',
    this.name = '',
    this.kpName = '',
    this.needPwd = false,
    this.players = 0,
    this.spectators = 0,
    this.maxPlayers = 4,
    this.status = 'RECRUITING',
    this.wifi = true,
    this.updatedAt,
  });

  final String code;

  /// 服务地址，形如 `http://192.168.1.7:4211`。
  final String base;

  /// 同一房间的**其它候选地址**（多网卡时主地址可能不是对端能到的那块，
  /// 例如热点主机同时有 `192.168.43.1` 与 Wi-Fi Direct 的 `192.168.49.1`）。
  /// 加入方按 base → alts → 网关猜测 逐条尝试，任一条能连上即可。
  final List<String> alts;

  /// Base derived from the UDP datagram source IP at scan time. Only
  /// populated on the discovering device; never serialized.
  final String sourceBase;

  final String name;
  final String kpName;
  final bool needPwd;
  final int players;
  final int spectators;
  final int maxPlayers;
  final String status;

  /// 服务端是否拿到了真正的局域网地址（false = 只有回环，别人进不来）。
  final bool wifi;

  /// 本机收到这条摘要的时刻（只在本机用，不序列化）。
  final DateTime? updatedAt;

  List<String> get joinBases {
    final out = <String>{};
    for (final raw in [sourceBase, base, ...alts]) {
      final u = Uri.tryParse(raw.trim());
      if (u == null || u.scheme != 'http' || !usableLanIp(u.host) ||
          u.userInfo.isNotEmpty || u.hasQuery || u.hasFragment ||
          (u.path.isNotEmpty && u.path != '/')) { continue; }
      final port = u.hasPort ? u.port : kRoomServicePort;
      if (port >= 1 && port <= 65535) out.add('http://${u.host}:$port');
      if (out.length == 6) break;
    }
    return out.toList(growable: false);
  }

  RoomAnnounce touched([DateTime? now, String sourceBaseOverride = '', List<String>? previous]) =>
      RoomAnnounce(
        code: code,
        base: base,
        alts: previous == null ? alts : {...previous, ...alts}.take(6).toList(),
        sourceBase: sourceBaseOverride.isNotEmpty
            ? sourceBaseOverride
            : sourceBase,
        name: name,
        kpName: kpName,
        needPwd: needPwd,
        players: players,
        spectators: spectators,
        maxPlayers: maxPlayers,
        status: status,
        wifi: wifi,
        updatedAt: now ?? DateTime.now(),
      );

  Map<String, Object?> toJson() => <String, Object?>{
    'v': kRoomFrameVersion,
    'code': code,
    'base': base,
    'alts': alts,
    'name': name,
    'kp': kpName,
    'needPwd': needPwd,
    'players': players,
    'spectators': spectators,
    'maxPlayers': maxPlayers,
    'status': status,
    'wifi': wifi,
  };

  static RoomAnnounce? parse(Object? raw) {
    try {
      final Object? obj = raw is String ? jsonDecode(raw) : raw;
      if (obj is! Map) return null;
      final code = obj['code'];
      final base = obj['base'];
      if (code is! String || code.isEmpty) return null;
      if (base is! String || base.isEmpty) return null;
      return RoomAnnounce(
        code: code,
        base: base,
        alts: <String>[
          for (final Object? x
              in (obj['alts'] is List
                  ? obj['alts']! as List
                  : const <Object?>[]))
            if (x is String && x.trim().isNotEmpty) x.trim(),
        ],
        name: '${obj['name'] ?? ''}',
        kpName: '${obj['kp'] ?? ''}',
        needPwd: obj['needPwd'] == true,
        players: _int(obj['players']),
        spectators: _int(obj['spectators']),
        maxPlayers: _int(obj['maxPlayers'], 4),
        status: '${obj['status'] ?? 'RECRUITING'}',
        wifi: obj['wifi'] != false,
        updatedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  static int _int(Object? v, [int fallback = 0]) =>
      v is num ? v.toInt() : fallback;
}

/// 广播器：服务端定期把自己的摘要发到 4210。
///
/// 用**随机源端口**发往固定目标端口 —— 这样同一台机器上既能广播又能监听，
/// 不会抢 4210（旧版外壳里没这个问题，因为收发都在 Java 层各管一摊）。
class LanBroadcaster {
  LanBroadcaster({
    this.targetPort = kRoomDiscoverPort,
    this.targetAddress = '255.255.255.255',
  });

  final int targetPort;

  /// 目标地址。生产用广播地址；测试传 `127.0.0.1`（广播在部分环境
  /// 或防火墙下收不到，单测里用一个确定能通的地址更稳）。
  final String targetAddress;

  /// ★ 2.51.7：可同时持有多条发送 socket（每块网卡一条）。
  ///   旧实现只有一条 `bind(anyIPv4, 0)` 的 socket；当本机是**热点主机**
  ///   时，默认网络常是移动数据，广播会从错误网卡发出，热点客户端收不到
  ///   （现象：同热点「附近的房间」搜不到，但手输房号能进 —— 因为加入是
  ///   客户端发起的 TCP，不受主机默认网络影响）。
  final List<RawDatagramSocket> _socks = <RawDatagramSocket>[];

  RoomAnnounce Function()? _snapshot;
  RawDatagramSocket? _probeSock;

  Timer? _timer;

  bool get running => _socks.isNotEmpty;

  static bool _isLoopbackTarget(String a) =>
      a.startsWith('127.') || a == 'localhost';

  /// 只对「像真局域网」的网卡地址绑定并发广播 —— 与 LanServer._ipScore
  /// 同口径：排除回环 / 链路本地 169.254 / Clash TUN 的 198.18-19，
  /// 只放行 192.168 / 10 / 172.16-31（含热点常见的 192.168.43.x）。
  static bool _usableLanAddr(String ip) {
    if (ip.startsWith('127.')) return false;
    if (ip.startsWith('169.254.')) return false;
    if (ip.startsWith('198.18.') || ip.startsWith('198.19.')) return false;
    if (ip.startsWith('192.168.')) return true;
    if (ip.startsWith('10.')) return true;
    if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip)) return true;
    return false;
  }

  /// 启动心跳广播。[snapshot] 每次被调用时取当前房间状态 ——
  /// 不要缓存它，否则人数变化广播不出去。
  Future<bool> start(
    RoomAnnounce Function() snapshot, {
    Duration every = const Duration(seconds: 1),
  }) async {
    if (_socks.isNotEmpty) return true;
    _snapshot = snapshot;
    if (_isLoopbackTarget(targetAddress)) {
      // 测试 / 显式单播地址：沿用旧的 anyIPv4 单 socket 语义。
      try {
        final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        s.broadcastEnabled = true;
        _socks.add(s);
      } catch (_) {
        return false;
      }
    } else {
      // 生产广播：按每块可用网卡的**本地 IP** 各绑一条 socket 再发广播，
      // 强制内核从对应网卡发出（热点 AP 网卡也能覆盖）。
      final Set<String> addrs = <String>{};
      try {
        final ifaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4,
          includeLoopback: false,
        );
        for (final i in ifaces) {
          for (final a in i.addresses) {
            if (lanInterfacePriority(i.name, a.address) > 0) addrs.add(a.address);
          }
        }
      } catch (e) {
        ignoreError(e);
      }
      for (final a in addrs) {
        try {
          final s = await RawDatagramSocket.bind(InternetAddress(a), 0);
          s.broadcastEnabled = true;
          _socks.add(s);
        } catch (_) {
          // 单块网卡绑不上不影响其它网卡。
        }
      }
      // 兜底：一块私网网卡都没识别出来时，仍用 anyIPv4（常规同网段 Wi-Fi 可用）。
      if (_socks.isEmpty) {
        try {
          final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
          s.broadcastEnabled = true;
          _socks.add(s);
        } catch (_) {
          return false;
        }
      }
    }
    // ★ Android 的 WiFi 省电会丢广播包，必须持多播锁。
    //   拿不到也继续（建房不能因省电优化失败），但会少一层保障。
    if (!_isLoopbackTarget(targetAddress)) {
      await _startProbe();
    }
    await MulticastLock.acquire();
    _timer = Timer.periodic(every, (_) => beat(snapshot));
    beat(snapshot);
    return true;
  }

  /// 立刻发一次（房间状态变化时可以主动推，不等心跳）。
  void beat(RoomAnnounce Function() snapshot) {
    if (_socks.isEmpty) return;
    final List<int> bytes = utf8.encode(jsonEncode(snapshot().toJson()));
    final InternetAddress addr = InternetAddress(targetAddress);
    for (final s in _socks) {
      try {
        s.send(bytes, addr, targetPort);
      } catch (_) {
        // 单块网卡发不出去不是致命错误（可能刚切网络），等下一次心跳。
      }
    }
  }

  /// Answer unicast UDP probes with our announce. The client learns our
  /// reachable IP from the *datagram source address*, so a multi-NIC host
  /// (hotspot ap0 + VPN + p2p0) no longer advertises a dead address.
  Future<void> _startProbe() async {
    try {
      final RawDatagramSocket s = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        targetPort,
        reuseAddress: true,
      );
      s.broadcastEnabled = true;
      _probeSock = s;
      s.listen((RawSocketEvent e) {
        if (e != RawSocketEvent.read) return;
        Datagram? dg;
        try {
          dg = s.receive();
        } catch (_) {
          return;
        }
        if (dg == null) return;
        try {
          final Object? o = jsonDecode(utf8.decode(dg.data));
          if (o is! Map) return;
          final Object? p = o['probe'];
          if (p is! String || p.isEmpty) return;
          final RoomAnnounce? snap = _snapshot?.call();
          if (snap == null || snap.code != p) return;
          s.send(utf8.encode(jsonEncode(snap.toJson())), dg.address, dg.port);
        } catch (err) {
          ignoreError(err);
        }
      });
    } catch (err) {
      ignoreError(err);
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    final socks = List<RawDatagramSocket>.of(_socks);
    _socks.clear();
    try {
      _probeSock?.close();
    } catch (e) {
      ignoreError(e);
    }
    _probeSock = null;
    for (final s in socks) {
      try {
        s.close();
      } catch (e) {
        ignoreError(e);
      }
    }
    // 与 start() 的 acquire 严格配对（引用计数保护扫描器那一层）。
    if (socks.isNotEmpty) await MulticastLock.release();
  }
}

/// 发现器：监听 4210，收集摘要。
class LanDiscoverer {
  const LanDiscoverer._();

  /// 扫描一段时间，返回去重后的房间列表。
  ///
  /// [staleAfter] 内的重复摘要会覆盖旧的（人数会变），不是简单追加。
  /// 超时一定返回（哪怕空列表），**绝不抛** —— 界面据此显示「附近没有房间」。
  static Future<List<RoomAnnounce>> scan({
    int listenPort = kRoomDiscoverPort,
    Duration timeout = const Duration(milliseconds: 1600),
  }) async {
    final Map<String, RoomAnnounce> found = <String, RoomAnnounce>{};
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        listenPort,
        reuseAddress: true,
      );
    } catch (_) {
      return const <RoomAnnounce>[];
    }

    final Completer<void> done = Completer<void>();
    StreamSubscription<RawSocketEvent>? sub;
    try {
      // ★ 收包才是真正需要多播锁的地方 —— 发送不会被 WiFi 省电过滤，
      //   接收会。不持锁时症状是「广播方一直发，扫描方永远收到 0 条」。
      // 放进 try 内：acquire 失败也要走到 finally 关 sock。
      await MulticastLock.acquire();
      sub = sock.listen((RawSocketEvent e) {
        if (e != RawSocketEvent.read) return;
        Datagram? dg;
        try {
          dg = sock!.receive();
        } catch (_) {
          return;
        }
        if (dg == null) return;
        final RoomAnnounce? a;
        try {
          a = RoomAnnounce.parse(utf8.decode(dg.data));
        } catch (_) {
          return;
        }
        if (a == null) return;
        // The datagram source IP is the address that actually reached us, so
        // it beats whatever base the host advertised (may be a VPN/loopback).
        final String src = dg.address.address;
        final Uri? au = Uri.tryParse(a.base);
        final int aport = (au != null && au.hasPort)
            ? au.port
            : kRoomServicePort;
        final String observed = (src.isEmpty || src == '0.0.0.0')
            ? ''
            : 'http://$src:$aport';
        // 同 code 覆盖（人数会变）；没有 code 时用地址兜底去重。
        final old = found[a.code];
        found[a.code] = a.touched(null, observed, old?.joinBases);
        if (!done.isCompleted && found.length >= 32) done.complete();
      });

      await Future.any(<Future<void>>[
        Future<void>.delayed(timeout),
        done.future,
      ]);
    } finally {
      // 无论怎么退出都要配平：留一层锁不释放会让系统持续耗电。
      try {
        await sub?.cancel();
      } catch (e) {
        ignoreError(e);
      }
      try {
        sock.close();
      } catch (e) {
        ignoreError(e);
      }
      await MulticastLock.release();
    }

    // 按「人数多 / 状态招募中」排一下，界面直接拿去渲染。
    final list = found.values.toList()
      ..sort((RoomAnnounce a, RoomAnnounce b) {
        final aOpen = a.status == 'RECRUITING' ? 0 : 1;
        final bOpen = b.status == 'RECRUITING' ? 0 : 1;
        if (aOpen != bOpen) return aOpen - bOpen;
        return b.players.compareTo(a.players);
      });
    return list;
  }

  /// Broadcast a probe and return bases derived from the *source address of
  /// the reply* (keeping the announced port). This fixes hosts whose
  /// advertised base is an unreachable VPN/loopback address: the source IP of
  /// the reply is by definition reachable from this client.
  static Future<List<String>> probe({
    required String code,
    int listenPort = kRoomDiscoverPort,
    Duration timeout = const Duration(milliseconds: 1200),
  }) async {
    final String want = code.trim().toUpperCase();
    if (want.isEmpty) return const <String>[];
    RawDatagramSocket s;
    try {
      s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    } catch (e) {
      ignoreError(e);
      return const <String>[];
    }
    final List<String> found = <String>[];
    bool locked = false;
    try {
      s.broadcastEnabled = true;
      await MulticastLock.acquire();
      locked = true;
      s.listen((RawSocketEvent e) {
        if (e != RawSocketEvent.read) return;
        Datagram? dg;
        try {
          dg = s.receive();
        } catch (_) {
          return;
        }
        if (dg == null) return;
        try {
          final RoomAnnounce? ann = RoomAnnounce.parse(utf8.decode(dg.data));
          if (ann == null || ann.code.toUpperCase() != want) return;
          final Uri? u = Uri.tryParse(ann.base);
          final int port = (u != null && u.hasPort) ? u.port : kRoomServicePort;
          final String base = 'http://${dg.address.address}:$port';
          if (!found.contains(base)) found.add(base);
        } catch (err) {
          ignoreError(err);
        }
      });
      final Set<InternetAddress> targets = <InternetAddress>{
        InternetAddress('255.255.255.255'),
        InternetAddress.loopbackIPv4,
      };
      try {
        final List<NetworkInterface> ifaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4,
          includeLoopback: false,
        );
        for (final NetworkInterface i in ifaces) {
          for (final InternetAddress a in i.addresses) {
            if (lanInterfacePriority(i.name, a.address) == 0) continue;
            final List<String> parts = a.address.split('.');
            if (parts.length == 4) {
              targets.add(
                InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'),
              );
            }
          }
        }
      } catch (e) {
        ignoreError(e);
      }
      final List<int> payload = utf8.encode(
        jsonEncode(<String, Object?>{'probe': want}),
      );
      // 连续向多个网卡发包时，非阻塞套接字可能返回 0（尚未发出）。
      // 给发送缓冲区留出时间，重试未发出的地址，仍遵守原探测时限。
      final elapsed = Stopwatch()..start();
      Future<void> sendProbe(Duration until) async {
        for (final target in targets) {
          try {
            for (var attempt = 0; attempt < 4; attempt++) {
              if (elapsed.elapsed >= until) return;
              if (s.send(payload, target, listenPort) > 0) break;
              await Future<void>.delayed(const Duration(milliseconds: 2));
            }
          } catch (e) {
            ignoreError(e);
          }
        }
        final remaining = until - elapsed.elapsed;
        if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      }

      await sendProbe(timeout ~/ 2);
      if (found.isEmpty) {
        await sendProbe(timeout);
      } else {
        final remaining = timeout - elapsed.elapsed;
        if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      }
    } finally {
      try {
        s.close();
      } catch (e) {
        ignoreError(e);
      }
      if (locked) await MulticastLock.release();
    }
    return found;
  }

  /// 由**本机所在网段**推测「热点主机」地址，返回 `http://x.y.z.1:port` 列表。
  ///
  /// 场景（用户反馈）：朋友的手机开热点，所有人连同一个热点加入房间失败，
  /// 提示 `TimeoutException after 0:00:06`。热点主机往往有多块网卡
  /// （ap0 / Wi-Fi Direct p2p0 / VPN），广播出去的主地址未必是客户端能到的那块；
  /// 也可能 `NetworkInterface.list` 拿不到热点网卡，服务端只报了 127.0.0.1。
  /// 但在**热点**里，主机地址恒等于客户端的默认网关（x.y.z.1）。
  /// 所以只要房号是手输的，即使广播一条都没收到，也值得直接向网关试一次。
  ///
  /// 返回顺序：192.168 网段优先，其次 172.16-31，最后 10；最多 3 条。
  static Future<List<String>> gatewayBases({
    String base = '',
    int port = kRoomServicePort,
  }) async {
    var p = port;
    final String b = base.trim();
    if (b.isNotEmpty) {
      final Uri? u = Uri.tryParse(b);
      if (u != null && u.hasPort) p = u.port;
    }
    final List<String> cands = <String>[];
    try {
      final List<NetworkInterface> ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final NetworkInterface i in ifaces) {
        for (final InternetAddress a in i.addresses) {
          final String ip = a.address;
          if (!LanBroadcaster._usableLanAddr(ip)) continue;
          final List<String> parts = ip.split('.');
          if (parts.length != 4) continue;
          final String gw = '${parts[0]}.${parts[1]}.${parts[2]}.1';
          if (gw == ip) continue; // 自己就是网关（极少数）无需猜
          final String cand = 'http://$gw:$p';
          if (!cands.contains(cand)) cands.add(cand);
        }
      }
    } catch (e) {
      ignoreError(e);
    }
    int rank(String s) {
      final String h = Uri.tryParse(s)?.host ?? '';
      if (h.startsWith('192.168.')) return 0;
      if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(h)) return 1;
      return 2;
    }

    cands.sort((String x, String y) => rank(x).compareTo(rank(y)));
    return cands.take(3).toList(growable: false);
  }
}
