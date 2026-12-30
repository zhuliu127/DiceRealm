import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'prep_pack_reader.dart';

const prepShareLimit = 32 * 1024 * 1024;
const _shareTimeout = Duration(seconds: 60);
final _shareId = RegExp(r'^[A-Za-z0-9_-]{24}$');
final _shareKey = RegExp(r'^[A-Za-z0-9_-]{43}$');

/// The fragment stays on the receiving device. Only the download URI goes to
/// the sharing service. Keep failures free of URLs and secrets.
class PrepShareLink {
  const PrepShareLink._(this.endpoint, this._key);
  final Uri endpoint;
  final Uint8List _key;

  factory PrepShareLink.parse(String input) {
    final uri = Uri.tryParse(input.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        uri.authority.contains('@') ||
        uri.hasQuery ||
        !(uri.scheme == 'https' ||
            (uri.scheme == 'http' &&
                uri.host == '203.0.113.10' &&
                uri.port == 80))) {
      throw const FormatException('请粘贴完整雾灯分享链接。自定义服务器须使用 HTTPS');
    }
    final segments = uri.pathSegments;
    if (segments.length < 2 ||
        segments[segments.length - 2] != 's' ||
        !_shareId.hasMatch(segments.last) ||
        !_shareKey.hasMatch(uri.fragment) ||
        segments.any(
          (part) =>
              part.isEmpty || part == '..' || part == '.' || part.contains('/'),
        )) {
      throw const FormatException('雾灯分享链接不完整，请保留 # 后的密钥');
    }
    final endpoint = uri.removeFragment().replace(
      pathSegments: [
        ...segments.take(segments.length - 2),
        'api',
        'packs',
        segments.last,
      ],
    );
    return PrepShareLink._(endpoint, base64Url.decode('${uri.fragment}='));
  }

  Future<Uint8List> open(Uint8List encrypted) async {
    if (encrypted.length < 36 ||
        encrypted.length > prepShareLimit ||
        String.fromCharCodes(encrypted.take(4)) != 'WDP1') {
      throw const FormatException('分享包格式有误或超过 32 MiB');
    }
    final key = SecretKey(_key);
    final tagStart = encrypted.length - 16;
    try {
      final clear = await AesGcm.with256bits().decrypt(
        SecretBox(
          Uint8List.sublistView(encrypted, 16, tagStart),
          nonce: Uint8List.sublistView(encrypted, 4, 16),
          mac: Mac(Uint8List.sublistView(encrypted, tagStart)),
        ),
        secretKey: key,
      );
      return clear is Uint8List ? clear : Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const FormatException('分享密钥不匹配或备团包已损坏，请重新复制完整链接');
    } finally {
      key.destroy();
    }
  }
}

Future<PrepSource> loadPrepShare(String input) async {
  final link = PrepShareLink.parse(input);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final encrypted = await _download(
      client,
      link.endpoint,
    ).timeout(_shareTimeout);
    return await Isolate.run(
      () async => decodePrepPack(await link.open(encrypted)),
    );
  } on TimeoutException {
    throw const FormatException('读取雾灯分享超时，请检查网络后重试');
  } on SocketException {
    throw const FormatException('无法连接雾灯分享服务器，请检查地址和网络');
  } on HttpException {
    throw const FormatException('雾灯服务器响应异常，请稍后重试');
  } finally {
    client.close(force: true);
  }
}

Future<Uint8List> _download(HttpClient client, Uri endpoint) async {
  final request = await client.getUrl(endpoint);
  request.followRedirects = false;
  final response = await request.close();
  if (response.statusCode == HttpStatus.notFound ||
      response.statusCode == HttpStatus.gone) {
    throw const FormatException('分享已过期、已撤销或不存在');
  }
  if (response.statusCode != HttpStatus.ok) {
    throw FormatException(
      '雾灯服务器无法提供备团包（HTTP ${response.statusCode}）',
    );
  }
  if (response.contentLength > prepShareLimit) {
    throw const FormatException('分享包超过 32 MiB');
  }
  return readPrepBytes(response, prepShareLimit);
}
