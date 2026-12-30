import '../../net/cloud_room.dart' show normalizeCloudBase;
import '../../net/room_endpoint.dart';
import 'room_session.dart';
import 'room_session_cloud.dart';
import 'room_session_hosting.dart';

class RoomInvite {
  const RoomInvite(this.code, this.base);
  final String code;
  final String base;

  String get text => '房间号 $code${base.isEmpty ? '' : '\n服务地址 $base'}\n（骰境TRPG）';

  // Accept the old short copy, the two-line version and bare room numbers.
  // Reject ambiguous invites as a whole instead of mixing two different rooms.
  static RoomInvite? parse(String input) {
    final raw = input.trim().replaceAll('\u200b', '');
    if (raw.isEmpty || raw.length > 2048) return null;
    final simple = RegExp(r'^[a-zA-Z0-9]{6}$');
    if (simple.hasMatch(raw)) return RoomInvite(raw.toUpperCase(), '');
    final codes = RegExp(
      r'(?:房间号?|房号)\s*[:：#]?\s*([A-Za-z0-9]{6})(?![A-Za-z0-9])',
    ).allMatches(raw).toList();
    if (codes.length != 1) return null;
    final code = codes.single.group(1)!.toUpperCase();
    final label = RegExp(
      r'(?:服务器?地址|中继地址|房间地址|IP地址)\s*[:：]?\s*',
      caseSensitive: false,
    );
    final labels = label.allMatches(raw).toList();
    if (labels.length > 1 ||
        RegExp(r'https?://', caseSensitive: false).allMatches(raw).length > 1) {
      return null;
    }
    final address = labels.isNotEmpty
        ? raw
              .substring(labels.first.end)
              .split(RegExp(r'[\s,，;；、（(）)。【】]'))
              .first
        : RegExp(
            r'https?://[^\s,，;；、（(）)。【】]+',
            caseSensitive: false,
          ).firstMatch(raw)?.group(0);
    if (address == null) return RoomInvite(code, '');
    if (address.isEmpty || !validAddress(address)) return null;
    return RoomInvite(code, address);
  }

  static bool validAddress(String raw) {
    if (raw.contains(RegExp(r'[\s\\@?#]'))) return false;
    final u = Uri.tryParse(RoomEndpoint.normalize(raw));
    if (u == null ||
        !['http', 'https'].contains(u.scheme) ||
        u.host.isEmpty ||
        u.userInfo.isNotEmpty ||
        u.port < 1 ||
        u.port > 65535) {
      return false;
    }
    if (RegExp(r'^[0-9.]+$').hasMatch(u.host)) {
      final octets = u.host.split('.');
      return octets.length == 4 &&
          octets.every(
            (v) => v.isNotEmpty && v.length <= 3 && int.parse(v) <= 255,
          );
    }
    return u.host == 'localhost' ||
        u.host.contains(':') ||
        RegExp(r'^[a-z0-9-]+(?:\.[a-z0-9-]+)+$').hasMatch(u.host);
  }

  static String addressOf(RoomSession session) {
    if (session is CloudHostingSession) {
      return normalizeCloudBase(session.cloudBase);
    }
    if (session is HostingLocalSession && session.lanWifi) {
      return session.lanBase;
    }
    return '';
  }

  static bool missingLanAddress(RoomSession session, RoomInvite invite) =>
      session is HostingLocalSession &&
      session.server.running &&
      invite.base.isEmpty;

  static Future<RoomInvite> forHost(RoomSession session) async {
    final base = session is HostingLocalSession
        ? await session.server.refreshBase()
        : addressOf(session);
    return RoomInvite(session.code, base);
  }
}
