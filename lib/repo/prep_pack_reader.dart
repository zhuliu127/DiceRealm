import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

import 'package:archive/archive.dart'
    show ZipDirectory, ZipFileHeader, InputMemoryStream, getCrc32;
import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';

import '../domain/dnd5e/room/hit_points.dart' show damageRoll;
import '../domain/room_prep.dart';
import '../domain/room_rule_module.dart';

part 'prep_dnd.dart';

const prepPackLimit = 64 * 1024 * 1024;
const prepEntryLimit = 16 * 1024 * 1024;
const prepImageCountLimit = 160;
final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,100}$');
final _mediaPath = RegExp(r'^media/[A-Za-z0-9_-]{1,100}$');

typedef PrepPicture = ({
  String id,
  String name,
  String mime,
  Uint8List bytes,
  List<String> links,
});
typedef PrepSource = ({
  String rules,
  String title,
  List<RoomPrepUnit> units,
  List<RoomPrepEncounter> encounters,
  List<PrepPicture> pictures,
});

Future<Uint8List> readPrepBytes(Stream<List<int>> stream, int limit) async {
  final output = BytesBuilder(copy: false);
  await for (final chunk in stream) {
    if (chunk.length > limit - output.length) {
      throw const FormatException('备团包超过大小限制');
    }
    output.add(chunk);
  }
  return output.takeBytes();
}

/// Decode the authenticated, private *inner* file. External files enter via UnifiedPrep only.
PrepSource decodePrepPack(Uint8List bytes, {String system = RoomModule.coc}) =>
    _decodeInner(bytes, system).source;

({PrepSource source, Map<String, dynamic> host}) _decodeInner(
  Uint8List bytes,
  String system,
) {
  if (bytes.isEmpty || bytes.length > prepPackLimit + 1024 * 1024) {
    throw const FormatException('备团包为空或超过 64 MiB');
  }
  final isZip =
      bytes.length >= 4 &&
      ByteData.sublistView(bytes, 0, 4).getUint32(0, Endian.little) ==
          0x04034b50;
  final archive = isZip ? _readArchive(bytes) : null;
  final manifest = _manifest(archive?['prep.json'] ?? bytes, system);
  final dnd = system == RoomModule.dnd;
  final namespace = dnd && _validId(manifest['edition'])
      ? manifest['edition']
      : manifest['id'];
  String roomId(String kind, String id) {
    final hash = sha256.convert(utf8.encode('$system/$namespace/$kind/$id'));
    return 'wp${hash.toString().substring(0, 32)}';
  }

  String ref(String id) => roomId('unit', id);
  final items = manifest['items'] as List;
  final itemIds = <String>{};
  final units = <RoomPrepUnit>[];
  for (final entry in items) {
    if (entry is! Map<String, dynamic> ||
        !_validId(entry['id']) ||
        !itemIds.add(entry['id'] as String)) {
      throw const FormatException('备团包的条目编号缺失或重复');
    }
    final kind = switch (entry['type']) {
      'npc' => PrepUnitKind.npc,
      'monster' => PrepUnitKind.monster,
      _ => null,
    };
    if (kind == null) continue;
    if (dnd) {
      units.add(_dndUnit(entry, kind, ref));
      continue;
    }
    final dex = _int(entry['dex'], 0, 9999);
    final maxHp = _int(entry['maxHP'], 1, 9999);
    final hp = _int(entry['hp'], 0, 9999);
    final current = hp ?? maxHp ?? 10;
    units.add(
      RoomPrepUnit(
        id: roomId('unit', entry['id'] as String),
        kind: kind,
        name: _label(
          entry['name'],
          24,
          kind == PrepUnitKind.npc ? 'NPC' : '怪物',
        ),
        dex: dex ?? 50,
        hp: current,
        maxHp: (maxHp ?? current).clamp(current == 0 ? 1 : current, 9999),
        actions: _int(entry['actionsPerRound'], 1, 10) ?? 1,
        armor: _int(entry['armor'], 0, 9999) ?? 0,
        missingStats: dex == null || (hp == null && maxHp == null),
      ),
    );
  }

  final pictures = <PrepPicture>[];
  final imageIds = <String>{};
  final images = manifest['images'] ?? const [];
  if (images is! List || images.length > prepImageCountLimit) {
    throw const FormatException('图片清单无效或超过 160 张');
  }
  if (images.isNotEmpty && archive == null) {
    throw const FormatException('该 JSON 引用了图片，请选择完整备团 ZIP');
  }
  if (archive != null && archive.length != images.length + 1) {
    throw const FormatException('ZIP 的图片文件与备团清单不一致');
  }
  for (final image in images) {
    if (image is! Map<String, dynamic> ||
        !_validId(image['id']) ||
        !imageIds.add(image['id'] as String)) {
      throw const FormatException('图片编号缺失或重复');
    }
    final id = image['id'] as String;
    final payload = archive!['media/$id'];
    final mime = image['mime'];
    final index = pictures.length + 1;
    final name = _label(image['name'], 60, '素材 $index');
    if (payload == null || mime is! String || _imageMime(payload) != mime) {
      throw FormatException('图片「$name」缺失或格式不符');
    }
    pictures.add((
      id: roomId('media', dnd ? '${sha256.convert(payload)}/$name' : id),
      links: dnd ? _refs(image['links']).map(ref).toList() : const [],
      name: name,
      mime: mime,
      bytes: payload,
    ));
  }
  return (
    host: manifest,
    source: (
      rules: system,
      encounters: dnd ? _encounters(items, ref) : const <RoomPrepEncounter>[],
      title: _label(manifest['title'], 120),
      units: units,
      pictures: pictures,
    ),
  );
}

Map<String, dynamic> _manifest(Uint8List bytes, String system) {
  if (bytes.length > prepEntryLimit) {
    throw const FormatException('备团 JSON 超过 16 MiB');
  }
  Object? document;
  try {
    final decoded = utf8.decode(bytes);
    document = jsonDecode(
      decoded.startsWith('\uFEFF') ? decoded.substring(1) : decoded,
    );
  } on FormatException {
    throw const FormatException('备团 JSON 损坏或编码有误');
  }
  if (document is! Map<String, dynamic> ||
      document['format'] != 'wudeng.prep') {
    throw const FormatException('请选择雾灯手册导出的备团包');
  }
  if (document['version'] != 1 || document['system'] != system) {
    throw const FormatException('内部资料与模组规则不匹配');
  }
  final items = document['items'];
  if (!_validId(document['id']) ||
      _label(document['title'], 120).isEmpty ||
      items is! List ||
      items.length > 5000) {
    throw const FormatException('备团包的模组资料不完整');
  }
  return document;
}

bool _validId(Object? id) => id is String && _idPattern.hasMatch(id);

int? _int(Object? value, int min, int max) {
  final number = value is int
      ? value
      : value is String
      ? int.tryParse(value.trim())
      : null;
  return number != null && number >= min && number <= max ? number : null;
}

String _label(Object? value, int max, [String fallback = '']) {
  if (value is! String) return fallback;
  final text = value.replaceAll(RegExp(r'[\x00-\x1f\x7f]+'), ' ').trim();
  return text.isEmpty ? fallback : String.fromCharCodes(text.runes.take(max));
}

String? _imageMime(Uint8List bytes) {
  bool has(List<int> signature, [int offset = 0]) {
    if (bytes.length < offset + signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i + offset] != signature[i]) return false;
    }
    return true;
  }

  if (has([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) return 'image/png';
  if (has([0xff, 0xd8, 0xff])) return 'image/jpeg';
  if (has(ascii.encode('GIF87a')) || has(ascii.encode('GIF89a'))) {
    return 'image/gif';
  }
  if (has(ascii.encode('RIFF')) && has(ascii.encode('WEBP'), 8)) {
    return 'image/webp';
  }
  return null;
}

Map<String, Uint8List> _readArchive(Uint8List bytes, {bool outer = false}) {
  try {
    final expectedCount = _checkDirectoryBounds(bytes);
    final directory = ZipDirectory()..read(InputMemoryStream(bytes));
    if (directory.fileHeaders.length != expectedCount) {
      throw const FormatException('备团 ZIP 目录损坏');
    }
    final files = <String, Uint8List>{};
    var total = 0;
    for (final entry in directory.fileHeaders) {
      final path = entry.filename;
      final file = entry.file;
      if ((path != 'prep.json' &&
              (outer ? path != 'keeper.wd' : !_mediaPath.hasMatch(path))) ||
          files.containsKey(path) ||
          entry.diskNumberStart != 0 ||
          file == null ||
          file.filename != path ||
          ((entry.generalPurposeBitFlag | file.flags) & 1) != 0 ||
          (entry.compressionMethod != 0 && entry.compressionMethod != 8) ||
          entry.uncompressedSize <= 0 ||
          entry.uncompressedSize >
              (outer && path == "keeper.wd"
                  ? 65 * 1024 * 1024
                  : prepEntryLimit)) {
        throw const FormatException('备团 ZIP 包含无效文件、重复文件或超限条目');
      }
      total += entry.uncompressedSize;
      if (total > (outer ? unifiedLimit : prepPackLimit)) {
        throw const FormatException('备团 ZIP 解压后超过限制');
      }
      files[path] = _readEntry(entry);
    }
    if (!files.containsKey('prep.json')) {
      throw const FormatException('ZIP 根目录缺少 prep.json');
    }
    return files;
  } on FormatException {
    rethrow;
  } on Exception {
    throw const FormatException('备团 ZIP 损坏或解压失败');
  } on RangeError {
    throw const FormatException('备团 ZIP 目录损坏');
  }
}

int _checkDirectoryBounds(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final minimum = (bytes.length - 22 - 65535).clamp(0, bytes.length);
  for (var i = bytes.length - 22; i >= minimum; i--) {
    if (data.getUint32(i, Endian.little) != 0x06054b50) continue;
    int field(int offset) => data.getUint16(i + offset, Endian.little);
    if (i + 22 + field(20) != bytes.length) continue;
    final count = field(10);
    final size = data.getUint32(i + 12, Endian.little);
    final offset = data.getUint32(i + 16, Endian.little);
    if (field(4) == 0 &&
        field(6) == 0 &&
        field(8) == count &&
        count > 0 &&
        count <= prepImageCountLimit + 1 &&
        size >= count * 46 &&
        size <= 1024 * 1024 &&
        offset + size == i &&
        (i < 20 || data.getUint32(i - 20, Endian.little) != 0x07064b50)) {
      return count;
    }
    break;
  }
  throw const FormatException('备团 ZIP 目录无效或文件过多');
}

Uint8List _readEntry(ZipFileHeader entry) {
  final raw = entry.file!.getStream(decompress: false).toUint8List();
  if (raw.length != entry.compressedSize) {
    throw const FormatException('ZIP 文件已截断');
  }
  late final Uint8List result;
  if (entry.compressionMethod == 0) {
    result = raw;
  } else {
    final output = _InflateOutput(entry.uncompressedSize);
    final inflater = ZLibDecoder(raw: true).startChunkedConversion(output);
    for (var start = 0; start < raw.length; start += 4096) {
      final end = (start + 4096).clamp(0, raw.length);
      inflater.add(Uint8List.sublistView(raw, start, end));
    }
    inflater.close();
    result = output.bytes;
  }
  if (result.length != entry.uncompressedSize ||
      getCrc32(result) != entry.crc32) {
    throw const FormatException('ZIP 文件校验失败');
  }
  return result;
}

class _InflateOutput implements Sink<List<int>> {
  _InflateOutput(this.limit);
  final int limit;
  final _buffer = BytesBuilder(copy: true);
  Uint8List get bytes => _buffer.takeBytes();

  @override
  void add(List<int> data) {
    if (data.length > limit - _buffer.length) {
      throw const FormatException('ZIP 解压大小与目录记录不符');
    }
    _buffer.add(data);
  }

  @override
  void close() {}
}

const unifiedLimit = 80 * 1024 * 1024;
const _old = '仅支持带编号和密码的新版备团包，请在新版雾灯中重新导出';
Uint8List _bytes(String v) => base64Url.decode(base64Url.normalize(v));
bool _sealed(Uint8List bytes) =>
    bytes.length > 32 &&
    ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'WDP1';

Future<Uint8List> _open(Uint8List bytes, String key) async {
  if (!_sealed(bytes)) {
    throw const FormatException('加密资料已损坏');
  }
  final aes = key.length == 43 ? AesGcm.with256bits() : AesGcm.with128bits();
  final secret = SecretKey(_bytes(key));
  try {
    final start = bytes.length - 16;
    final clear = await aes.decrypt(
      SecretBox(
        Uint8List.sublistView(bytes, 16, start),
        nonce: Uint8List.sublistView(bytes, 4, 16),
        mac: Mac(Uint8List.sublistView(bytes, start)),
      ),
      secretKey: secret,
    );
    return clear is Uint8List ? clear : Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError {
    throw const FormatException('口令不匹配或资料已损坏');
  } finally {
    secret.destroy();
  }
}

class UnifiedPrep {
  UnifiedPrep._(this.raw, this.meta, this._keeper);
  final Uint8List raw, _keeper;
  final Map<String, dynamic> meta;
  String get title => meta['title'];
  String get system => meta['system'];
  String get id => meta['id'];
  bool get zipped => raw.first == 80;
  List get entries => meta['entries'];

  static UnifiedPrep parse(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > unifiedLimit) {
      throw const FormatException('备团包为空或超过 80 MiB');
    }
    final archive = bytes.first == 80 ? _readArchive(bytes, outer: true) : null;
    if (archive == null && bytes.length > 36 * 1024 * 1024) {
      throw const FormatException('备团 JSON 过大');
    }
    final doc = jsonDecode(utf8.decode(archive?['prep.json'] ?? bytes));
    if (doc is! Map<String, dynamic> ||
        doc['format'] != 'wudeng.prep' ||
        doc['version'] != 2 ||
        !const {'coc7', 'dnd5e'}.contains(doc['system']) ||
        doc['id'] is! String ||
        !RegExp(r'^[\w-]{22}$').hasMatch(doc['id']) ||
        doc['title'] is! String ||
        (doc['title'] as String).trim().isEmpty ||
        doc['title'].length > 160 ||
        doc['keeper'] is! String ||
        doc['entries'] is! List ||
        doc['entries'].length < 1 ||
        doc['entries'].length > 5000) {
      throw const FormatException(_old);
    }
    final numbers = <String>{};
    var total = 0;
    for (final row in doc['entries']) {
      if (row is! Map ||
          row['n'] is! String ||
          !RegExp(r'^\d{3,6}$').hasMatch(row['n']) ||
          !numbers.add(row['n']) ||
          row['data'] is! String ||
          row['data'].length < 44 ||
          row['data'].length >= 6 * 1024 * 1024 ||
          !RegExp(r'^V0RQM[Q-Za-f][\w-]+$').hasMatch(row['data'])) {
        throw const FormatException('条目损坏或编号重复');
      }
      total += (row['data'] as String).length;
    }
    if (total > 12 * 1024 * 1024) {
      throw const FormatException('玩家资料过大');
    }
    if (archive != null &&
        (doc['keeper'] != 'keeper.wd' || archive.length != 2)) {
      throw const FormatException(_old);
    }
    final sealed = archive == null
        ? _bytes(doc['keeper'])
        : archive['keeper.wd']!;
    if (!_sealed(sealed)) {
      throw const FormatException(_old);
    }
    doc.remove('keeper');
    return UnifiedPrep._(bytes, doc, sealed);
  }

  Future<Map<String, dynamic>> unlock(String code) async {
    final match = RegExp(r'^(\d{3,6})[#＃]([\w-]{22})$')
        .firstMatch(code.replaceAll(RegExp(r'\s+'), ''));
    if (match == null) {
      throw const FormatException('请粘贴完整编号#密码');
    }
    for (final row in entries) {
      if (row['n'] != match[1]) {
        continue;
      }
      final text = await _open(_bytes(row['data']), match[2]!);
      final doc = jsonDecode(utf8.decode(text));
      if (doc is! Map<String, dynamic> ||
          doc['n'] != match[1] ||
          doc['id'] != id ||
          doc['name'] is! String ||
          !const {'scene', 'clue', 'item', 'quest'}.contains(doc['type'])) {
        throw const FormatException('资料不匹配');
      }
      return doc;
    }
    throw const FormatException('没有这个编号');
  }

  Future<({PrepSource source, Map<String, dynamic> host})> restore(
    String input,
  ) async {
    final key = input.trim();
    if (!RegExp(r'^[\w-]{43}$').hasMatch(key)) {
      throw const FormatException('请粘贴 43 位主持人恢复码');
    }
    final clear = await _open(_keeper, key);
    final parsed = _decodeInner(clear, system);
    final host = parsed.host;
    if (host['edition'] != id) {
      throw const FormatException('模组不匹配');
    }
    final numbers = {for (final row in entries) row['n']};
    final pins = <String>{};
    for (final item in host['items']) {
      if (item is! Map) {
        throw const FormatException('主持人资料损坏');
      }
      if (item['privateOnly'] == true ||
          item['referenceOnly'] == true ||
          !const {'scene', 'clue', 'item', 'quest'}.contains(item['type'])) {
        continue;
      }
      if (!numbers.remove(item['ticket']) ||
          item['pin'] is! String ||
          !RegExp(r'^[\w-]{22}$').hasMatch(item['pin']) ||
          !pins.add(item['pin'])) {
        throw const FormatException(_old);
      }
    }
    if (numbers.isNotEmpty) {
      throw const FormatException(_old);
    }
    return parsed;
  }
}
