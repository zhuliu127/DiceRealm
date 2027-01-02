import 'dart:convert';
import 'dart:isolate';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';

import '../../domain/room_prep.dart';
import '../../repo/prep_pack_reader.dart';
import '../../repo/prep_share_reader.dart';

const _stageImageLimit = 2 * 1024 * 1024;

Future<Uint8List?> pickPackBytes() async {
  final file = await FilePicker.pickFile(
    dialogTitle: '选择雾灯备团包',
    type: FileType.custom,
    allowedExtensions: ['json', 'zip'],
  );
  if (file == null) return null;
  final limit = file.extension?.toLowerCase() == 'json'
      ? 36 * 1024 * 1024
      : unifiedLimit;
  if ((file.lengthSync() ?? 0) > limit) {
    throw const FormatException('备团包超过文件大小限制');
  }
  final bytes = await readPrepBytes(file.readAsByteStream(), limit);
  return bytes;
}

/// 首页资料库只保留加密原件。读取时仍需当前包的主持人恢复码。
Future<List<({File file, String title})>> roomPrepShelf() async {
  final dir = Directory(
    '${(await getApplicationSupportDirectory()).path}/sealed-prep',
  );
  final entries = <({File file, String title})>[];
  if (!await dir.exists()) return entries;
  await for (final entry in dir.list(followLinks: false)) {
    if (entry is! File || !entry.path.endsWith('.pack')) continue;
    final name = File('${entry.path}.name');
    final title = await name.exists() ? (await name.readAsString()).trim() : '';
    entries.add((file: entry, title: title.isEmpty ? '未命名模组' : title));
  }
  entries.sort((a, b) => a.title.compareTo(b.title));
  return entries;
}

Future<RoomPrepDraft> openRoomPrep(File file, String key) async =>
    _restoreRoom(await readPrepBytes(file.openRead(), unifiedLimit), key);

Future<RoomPrepDraft?> pickRoomPrep(String key) async {
  final bytes = await pickPackBytes();
  return bytes == null ? null : _restoreRoom(bytes, key);
}

Future<RoomPrepDraft> downloadRoomPrep(String link, String key) async =>
    _restoreRoom(await downloadPrepBytes(link), key);
Future<RoomPrepDraft> _restoreRoom(Uint8List bytes, String key) async =>
    prepareRoomPrep(
      await Isolate.run(
        () async => (await UnifiedPrep.parse(bytes).restore(key)).source,
      ),
    );

Future<RoomPrepDraft> prepareRoomPrep(PrepSource source) async {
  final assets = <RoomPrepAsset>[];
  var resized = 0;
  for (final picture in source.pictures) {
    final prepared = await _stagePicture(picture);
    if (prepared.mime != picture.mime ||
        !identical(prepared.bytes, picture.bytes)) {
      resized++;
    }
    final mime = prepared.mime;
    final data = 'data:$mime;base64,${base64Encode(prepared.bytes)}';
    assets.add(
      RoomPrepAsset(
        id: picture.id,
        name: picture.name,
        data: data,
        links: picture.links,
      ),
    );
  }
  return RoomPrepDraft(
    rules: source.rules,
    title: source.title,
    units: source.units,
    encounters: source.encounters,
    assets: assets,
    resizedImages: resized,
  );
}

Future<({String mime, Uint8List bytes})> _stagePicture(
  PrepPicture picture,
) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(picture.bytes);
  ui.ImageDescriptor? descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final width = descriptor.width;
    final height = descriptor.height;
    if (width < 1 || height < 1 || width * height > 110000000) {
      throw const FormatException();
    }
    final longest = width > height ? width : height;
    final keep = longest <= 3072 && picture.bytes.length <= _stageImageLimit;
    // Decode a small frame to catch truncated images without retaining a large
    // bitmap. Old stage entries are allowed to keep their original GIF frames.
    if (keep) {
      final frame = await _frame(
        descriptor,
        width >= height,
        longest.clamp(1, 120),
      );
      frame.dispose();
      return (mime: picture.mime, bytes: picture.bytes);
    }
    for (final side in [2200, 1700, 1280, 960, 640]) {
      final frame = await _frame(
        descriptor,
        width >= height,
        longest.clamp(1, side),
      );
      try {
        final png = await frame.toByteData(format: ui.ImageByteFormat.png);
        if (png != null && png.lengthInBytes <= _stageImageLimit) {
          return (
            mime: 'image/png',
            bytes: png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          );
        }
      } finally {
        frame.dispose();
      }
    }
  } on Exception {
    throw FormatException('无法读取图片「${picture.name}」');
  } finally {
    descriptor?.dispose();
    buffer.dispose();
  }
  throw FormatException('图片「${picture.name}」无法压缩到素材舞台上限');
}

Future<ui.Image> _frame(
  ui.ImageDescriptor descriptor,
  bool wide,
  int side,
) async {
  final codec = await descriptor.instantiateCodec(
    targetWidth: wide ? side : null,
    targetHeight: wide ? null : side,
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}
