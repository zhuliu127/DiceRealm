import 'dart:convert';
import 'dart:io';
import 'dart:async';

import '../domain/js_compat.dart';
import 'prep_share_reader.dart';
import 'card_transfer.dart';

class SharedCharacter {
  SharedCharacter(this.document, this.name, this.system, this.description);
  final String document, name, system, description;
}

Future<SharedCharacter> readCharacterLink(
  String value, {
  Future<String> Function(String)? reader,
}) async {
  try {
    PrepShareLink.parse(value);
    final text = await (reader ?? loadFogCardShare)(value);
    final root = asMap(jsonDecode(text));
    if (root['format'] != 'coc7-card' ||
        root['version'] != 1 ||
        root.containsKey('characters') ||
        root['data'] is! Map) {
      throw const FormatException('请使用单张角色卡的分享链接');
    }
    final card = parseCardImport(text).cards.single;
    final system = card['ruleSystemId'];
    final name = card['characterName'];
    if (!const ['coc7', 'dnd5e'].contains(system) ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > 200 ||
        card['attributes'] is! Map ||
        (card['skills'] != null && card['skills'] is! List)) {
      throw const FormatException('角色卡内容或规则有误');
    }
    final info = asMap(card['basicInfo']),
        status = asMap(card['status']),
        build = asMap(card['dnd5e']);
    final dnd = system == 'dnd5e';
    final job = info[dnd ? 'className' : 'occupationName'];
    return SharedCharacter(
      text,
      name,
      system as String,
      [
        dnd ? 'D&D 5E' : 'CoC 7',
        if (dnd && build['level'] != null) 'Lv.${build['level']}',
        if (job is String && job.isNotEmpty) job,
        if (status['currentHP'] is num) 'HP ${status['currentHP']}',
        if (!dnd && status['currentSAN'] is num) 'SAN ${status['currentSAN']}',
      ].join(' · '),
    );
  } on TimeoutException {
    throw const FormatException('读取分享超时');
  } on HandshakeException {
    throw const FormatException('无法验证服务器证书');
  } on CardImportError {
    throw const FormatException('角色资料不完整');
  } on FormatException catch (e) {
    if (e.source != null) {
      throw const FormatException('链接或角色卡格式错误');
    }
    rethrow;
  }
}
