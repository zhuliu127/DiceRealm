// 2.51.44：公网地址改 http://203.0.113.10 后，https 握手失败的同址回退。
import 'package:flutter_test/flutter_test.dart';

import 'package:dice_realm/net/cloud_room.dart';
import 'package:dice_realm/net/http_io.dart';

void main() {
  group('2.51.44 https→http 回退', () {
    test('TLS 握手失败文本识别', () {
      expect(
        isTlsHandshakeErrorText(
          'HandshakeException: Handshake error in client (OS Error: '
          'CERTIFICATE_VERIFY_FAILED: self signed certificate(handshake.cc:319))',
        ),
        isTrue,
      );
      expect(
        isTlsHandshakeErrorText('SSL handshake failed: Handshake error in client'),
        isTrue,
      );
      expect(isTlsHandshakeErrorText('Connection refused'), isFalse);
      expect(isTlsHandshakeErrorText('HTTP 404'), isFalse);
    });

    test('http/ws 同址回退地址', () {
      expect(
        httpFallbackUrl('https://203.0.113.10/room/api/rooms'),
        'http://203.0.113.10/room/api/rooms',
      );
      expect(httpFallbackUrl('http://203.0.113.10/room/api/rooms'), isNull);
      expect(
        wsFallbackUrl('wss://203.0.113.10/room/ws?code=a&t=b&d=c'),
        'ws://203.0.113.10/room/ws?code=a&t=b&d=c',
      );
      expect(wsFallbackUrl('ws://203.0.113.10/room/ws'), isNull);
    });
  });
}
