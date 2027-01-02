// Common /cardshare service. Encryption keys are only included in the URL fragment.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../repo/card_transfer.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/character.dart';
import '../domain/js_compat.dart';
import '../domain/rule_registry.dart';
import '../domain/secret_mask.dart';

import 'dnd_share.dart';

/// 分享失败的分类
enum ShareErrorKind {
  /// 没配服务地址
  unconfigured,

  /// 本机没有该卡的分享记录（删除时）
  noRecord,

  /// 网络层失败（DNS / TLS / 超时）
  unreachable,

  /// 服务端返回非 2xx
  http,

  /// 返回不是 JSON / 缺字段
  badResponse,
}

class ShareException implements Exception {
  ShareException(this.kind, this.message);
  final ShareErrorKind kind;
  final String message;

  @override
  String toString() => message;
}

/// 创建分享的返回值（`delToken` 只应交给 ShareStore）
class ShareCreateResult {
  const ShareCreateResult({
    required this.id,
    required this.url,
    required this.delToken,
  });
  final String id;
  final String url;
  final String delToken;
}

/// 服务地址规范化（去掉尾部斜杠）
const defaultShareBase = String.fromEnvironment('CARDSHARE_URL');
String normalizeShareBase(String u) {
  final s = u.trim().replaceAll(RegExp(r'/+$'), '');
  if (s.isEmpty) {
    return '';
  }
  final uri = Uri.tryParse(s);
  if (uri != null && uri.host.isNotEmpty && uri.path.isEmpty) {
    return '$s/cardshare';
  }
  return s;
}

String migrateShareBase(String u) {
  final s = normalizeShareBase(u);
  final old = RegExp(r'/(?:coc|coc/fog|wudeng)$');
  if (old.hasMatch(s)) {
    final next = s.replaceFirst(old, '/cardshare');
    return looksValidShareBase(next) ? next : '';
  }
  return s;
}

bool looksValidShareBase(String u) {
  final s = normalizeShareBase(u);
  final uri = Uri.tryParse(s);
  return uri != null &&
      uri.host.isNotEmpty &&
      uri.path == '/cardshare' &&
      (uri.scheme == 'https' ||
          uri.scheme == 'http' && uri.host == '127.0.0.1') &&
      !uri.authority.contains('@') &&
      !uri.hasQuery &&
      !uri.hasFragment &&
      uri.port > 0 &&
      uri.port <= 65535 &&
      !s.contains(RegExp(r'[\\\s]')) &&
      s == '${uri.origin}/cardshare';
}

Map<String, Object?> _slimSkill(Map<String, Object?> s) => <String, Object?>{
  'name': s['name'],
  'total': s['total'],
  'base': s['base'],
  'occ': s['occ'],
  'int': s['int'],
  'growth': s['growth'],
};

/// 保留历史离线预览基准，与上传协议隔离。
bool legacySharePayloadForOracle = false;

/// 历史卡片预览格式，仅供迁移测试。
Map<String, Object?> buildSharePayload(Character c, {int? sharedAt}) {
  if (!legacySharePayloadForOracle && c.ruleSystemId == 'dnd5e') {
    return dndSharePayload(c, sharedAt ?? nowMillis());
  }
  final raw = c.raw;
  // 旧版 `(c.basicInfo || {}).occupationName || ''`：老卡缺这个字段时给空串。
  // 不能用 jsStr(null)——那是字符串 'null'，会被当成职业名上传。
  final occ = c.basicInfo['occupationName'];
  final data = <String, Object?>{
    'characterName': raw['characterName'],
    'playerName': raw['playerName'],
    'basicInfo': c.basicInfo,
    'attributes': c.attributes,
    'derivedStats': c.derivedStats,
    'status': c.status,
    'assets': c.assets,
    'background': c.background,
    'skills': c.skills.map((s) => _slimSkill(asMap(s))).toList(),
    'weapons': asList(raw['weapons'])
        .map(
          (w) => <String, Object?>{
            'name': asMap(w)['name'],
            'skill': asMap(w)['skill'],
            'damage': asMap(w)['damage'],
            'range': asMap(w)['range'],
            'ammo': asMap(w)['ammo'],
          },
        )
        .toList(),
    'items': asList(raw['items'])
        .map(
          (i) => <String, Object?>{
            'name': asMap(i)['name'],
            'quantity': asMap(i)['quantity'],
            'description': asMap(i)['description'],
          },
        )
        .toList(),
    'mythos': raw['mythos'],
    'history': raw['history'],
    'unitName': jsTruthy(occ) ? jsStr(occ) : '',
    'sharedAt': sharedAt ?? nowMillis(),
  };

  if (!legacySharePayloadForOracle) {
    // ★ 一致性口径：先算「已开放规则 id」，再用该 id 取简称。
    //   不能对原始 id 直接 shortNameOf —— 老卡的 'null' / 空串 / 瞎填 /
    //   占位 id（'dnd5e'、'custom'）会让两个字段自相矛盾。effectiveId
    //   把这些一律收敛到 'coc7'，也保证绝不会把 jsStr(null) 的字符串
    //   'null' 写进载荷。
    final rid = RuleRegistry.effectiveId(c.ruleSystemId);
    data['ruleSystemId'] = rid;
    data['ruleShortName'] = RuleRegistry.shortNameOf(rid);
  }

  return <String, Object?>{
    'name': jsTruthy(raw['characterName']) ? raw['characterName'] : '未命名调查员',
    'visibility': jsTruthy(raw['shareVisibility'])
        ? raw['shareVisibility']
        : 'link',
    'data': data,
  };
}

/// 云分享的网络能力（抽出来是为了让 widget 测试能注入假实现 ——
/// fake-async 区域里真实 HTTP 永远不会完成）
abstract class ShareApi {
  /// 当前生效的地址（空串 = 未配置）
  String get base;

  bool get configured;

  Future<ShareCreateResult> create(Character c);
  Future<void> remove(String shareId, String token);
}

Future<({Uint8List bytes, String fragment})> sealShare(Uint8List data) async {
  final aes = AesGcm.with256bits();
  final secret = await aes.newSecretKey();
  try {
    final box = await aes.encrypt(data, secretKey: secret);
    final raw =
        (BytesBuilder(copy: false)
              ..add(ascii.encode('WDP1'))
              ..add(box.nonce)
              ..add(box.cipherText)
              ..add(box.mac.bytes))
            .takeBytes();
    final key = base64Url
        .encode(await secret.extractBytes())
        .replaceAll('=', '');
    return (bytes: raw, fragment: key);
  } finally {
    secret.destroy();
  }
}

class ShareClient implements ShareApi {
  ShareClient({
    required String Function() baseProvider,
    this.timeout = const Duration(seconds: 175),
  }) : _base = baseProvider;
  final String Function() _base;
  final Duration timeout;
  @override
  String get base => normalizeShareBase(_base());
  @override
  bool get configured => looksValidShareBase(base);

  Future<Map> _call(String url, {Uint8List? body, String? token}) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 16);
    Future<Map> run() async {
      final req = await client.openUrl(
        body != null ? 'POST' : 'DELETE',
        Uri.parse(url),
      );
      req.followRedirects = false;
      if (body != null) {
        req.headers.contentType = ContentType.binary;
        req.contentLength = body.length;
        req.add(body);
      } else {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      final res = await req.close();
      if (token != null && (res.statusCode == 404 || res.statusCode == 410)) {
        return {};
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ShareException(ShareErrorKind.http, switch (res.statusCode) {
          403 => 'HTTP 403，请核对网络地区或删除口令',
          413 => '超出服务器大小限制',
          429 => '上传过于频繁，请稍后再试',
          _ => '分享服务返回 HTTP ${res.statusCode}',
        });
      }
      if (token != null) {
        return {};
      }
      final buf = BytesBuilder(copy: false);
      await for (final chunk in res) {
        if (buf.length + chunk.length > 8192) {
          throw const FormatException();
        }
        buf.add(chunk);
      }
      final data = jsonDecode(utf8.decode(buf.takeBytes()));
      if (data is! Map) {
        throw const FormatException();
      }
      return data;
    }

    try {
      return await run().timeout(timeout);
    } on ShareException {
      rethrow;
    } on FormatException {
      throw ShareException(ShareErrorKind.badResponse, '分享服务响应格式不正确');
    } catch (_) {
      throw ShareException(ShareErrorKind.unreachable, '连接分享服务失败，请检查地址和网络');
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<ShareCreateResult> create(Character c) async {
    if (!configured) {
      throw ShareException(ShareErrorKind.unconfigured, '请先配置分享服务地址');
    }
    final card = Map<String, Object?>.from(c.raw);
    card['ruleSystemId'] = RuleRegistry.effectiveId(c.ruleSystemId);
    if (!const {'coc7', 'dnd5e'}.contains(card['ruleSystemId']) ||
        jsStr(card['characterName'] ?? '').trim().isEmpty ||
        card['attributes'] is! Map) {
      throw ShareException(ShareErrorKind.badResponse, '请先补全角色名、规则与属性');
    }
    for (final k in const [
      'userId',
      'apiKey',
      'aiKey',
      'settings',
      'shareBase',
      'roomBase',
      'shareId',
      'delToken',
      'deleteToken',
      'shareUrl',
      'password',
      'token',
      'accessToken',
      'shareToken',
    ]) {
      card.remove(k);
    }
    card['ruleShortName'] = RuleRegistry.shortNameOf(
      card['ruleSystemId'] as String,
    );
    final data = utf8.encode(exportCardJson(Character(card)));
    if (data.length > 12 * 1024 * 1024) {
      throw ShareException(ShareErrorKind.badResponse, '角色超过 12 MiB，请减少图片');
    }
    return upload(data);
  }

  Future<ShareCreateResult> upload(Uint8List data) async {
    final server = base;
    if (!configured) {
      throw ShareException(ShareErrorKind.unconfigured, '请先设置 HTTPS 分享服务地址');
    }
    if (data.length > 32 * 1024 * 1024 - 32) {
      throw ShareException(ShareErrorKind.badResponse, '云分享上限 32 MiB');
    }
    final payload = await Isolate.run(() => sealShare(data));
    final result = await _call('$server/api/packs', body: payload.bytes);
    final id = result['id'], token = result['deleteToken'];
    final valid = RegExp(r'^[a-zA-Z0-9_-]{24}$');
    if (id is! String ||
        !valid.hasMatch(id) ||
        token is! String ||
        !valid.hasMatch(token)) {
      throw ShareException(ShareErrorKind.badResponse, '服务器未返回有效的标识和删除口令');
    }
    return ShareCreateResult(
      id: id,
      url: '$server/s/$id#${payload.fragment}',
      delToken: token,
    );
  }

  @override
  Future<void> remove(String shareId, String token) async {
    final check = RegExp(r'^[a-zA-Z0-9_-]{24}$');
    if (!configured || !check.hasMatch(shareId) || !check.hasMatch(token)) {
      throw ShareException(ShareErrorKind.unconfigured, '请核对分享地址和删除口令');
    }
    await _call('$base/api/packs/$shareId', token: token);
  }
}

@visibleForTesting
ShareException shareErrorFrom(Object e) {
  if (e is ShareException) return e;
  return ShareException(ShareErrorKind.unreachable, maskSecrets('$e'));
}
