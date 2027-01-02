import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'prep_pack_reader.dart';

const prepShareLimit = 32 * 1024 * 1024;
const _shareTimeout = Duration(seconds: 175);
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
        input.trim().contains(RegExp(r'[\\\s]')) ||
        uri.port < 1 ||
        uri.port > 65535 ||
        !(uri.scheme == 'https' ||
            (uri.scheme == 'http' && uri.host == '127.0.0.1'))) {
      throw const FormatException('请粘贴完整的 HTTPS 分享链接');
    }
    final segments = uri.pathSegments;
    if (segments.length != 3 ||
        segments.first != "cardshare" ||
        segments[segments.length - 2] != 's' ||
        !_shareId.hasMatch(segments.last) ||
        !_shareKey.hasMatch(uri.fragment) ||
        segments.any(
          (part) =>
              part.isEmpty || part == '..' || part == '.' || part.contains('/'),
        )) {
      throw const FormatException('请使用 /cardshare/ 分享链接，保留 # 后的密钥');
    }
    final endpoint = uri.removeFragment().replace(
      pathSegments: [
        ...segments.take(segments.length - 2),
        'api',
        'packs',
        segments.last,
      ],
    );
    final key = base64Url.decode('${uri.fragment}=');
    if (base64Url.encode(key) != '${uri.fragment}=') {
      throw const FormatException('分享密钥无效');
    }
    return PrepShareLink._(endpoint, key);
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

Future<Uint8List> downloadPrepBytes(String input) async {
  final link = PrepShareLink.parse(input);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final encrypted = await _download(
      client,
      link.endpoint,
    ).timeout(_shareTimeout);
    return await Isolate.run(() => link.open(encrypted));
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

Future<Uint8List> _download(
  HttpClient client,
  Uri endpoint, {
  bool card = false,
}) async {
  final request = await client.getUrl(endpoint);
  request.followRedirects = false;
  final response = await request.close();
  if (response.statusCode == HttpStatus.notFound ||
      response.statusCode == HttpStatus.gone) {
    throw const FormatException('分享已过期、已撤销或不存在');
  }
  if (response.statusCode == 403) {
    throw const FormatException('该网络无权访问分享服务，请检查服务器地区限制');
  }
  if (response.statusCode != HttpStatus.ok) {
    throw FormatException('雾灯服务器无法提供分享文件（HTTP ${response.statusCode}）');
  }
  if (card && response.contentLength > 12 * 1024 * 1024 + 32) {
    throw const FormatException('角色分享超过 12 MiB');
  }
  if (response.contentLength > prepShareLimit) {
    throw const FormatException('分享包超过 32 MiB');
  }
  return readPrepBytes(response, card ? 12 * 1024 * 1024 + 32 : prepShareLimit);
}

/// Accept only a single Dice Realm card. The existing room/prep loader is unchanged.
String fogCardDocument(Uint8List bytes) {
  if (bytes.length > 12 * 1024 * 1024) {
    throw const FormatException('角色卡超过 12 MiB');
  }
  if (bytes.isEmpty || bytes.first == 80) {
    throw const FormatException('请选择角色链接，备团包请从备团入口导入');
  }
  final text = utf8.decode(bytes);
  final doc = jsonDecode(text);
  if (doc is! Map || doc['format'] != 'coc7-card' || doc['version'] != 1) {
    throw const FormatException('请使用单张角色卡的分享链接');
  }
  final card = doc['data'];
  if (card is! Map ||
      card['characterName'] is! String ||
      (card['characterName'] as String).trim().isEmpty ||
      !const {'coc7', 'dnd5e'}.contains(card['ruleSystemId']) ||
      doc.containsKey('characters')) {
    throw const FormatException('角色卡内容或规则有误');
  }
  return text;
}

Future<String> loadFogCardShare(String input) async {
  final link = PrepShareLink.parse(input);

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final data = await _download(
      client,
      link.endpoint,
      card: true,
    ).timeout(_shareTimeout);
    return await Isolate.run(
      () async => fogCardDocument(await link.open(data)),
    );
  } on TimeoutException {
    throw const FormatException('下载超时，请重试');
  } on SocketException {
    throw const FormatException('无法连接分享服务');
  } finally {
    client.close(force: true);
  }
}
