import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:dice_realm/domain/room_model_actions_room.dart';
import 'package:dice_realm/domain/room_model_host_core.dart';
import 'package:dice_realm/domain/room_model_prep.dart';
import 'package:dice_realm/domain/room_model_save.dart';
import 'package:dice_realm/domain/room_rule_module.dart';
import 'package:dice_realm/domain/room_types.dart';
import 'package:dice_realm/repo/prep_pack_reader.dart';
import 'package:dice_realm/repo/prep_share_reader.dart';
import 'package:dice_realm/ui/room/room_prep_source.dart';
import 'package:dice_realm/ui/room/sheets/sheet_combat.dart';
import 'package:dice_realm/ui/room/widgets/gp_kp_left.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/room_fakes.dart';
import 'support/room_ui_harness.dart';

Map<String, Object?> manifest({bool image = false, String id = 'sample'}) => {
  'format': 'wudeng.prep',
  'version': 1,
  'system': 'coc7',
  'id': id,
  'title': '雾夜试团',
  'items': [
    {
      'id': 'x',
      'type': 'npc',
      'name': '向导',
      'dex': 65,
      'hp': 8,
      'maxHP': 12,
      'actionsPerRound': 2,
      'armor': 3,
      'secret': '禁止下发的剧情',
    },
    {'id': 'y', 'type': 'monster', 'name': '雾影', 'hp': 0},
    {'id': 'z', 'type': 'player', 'name': '不导入的调查员'},
    {'id': 'secret', 'type': 'keeper', 'name': '禁止下发的秘密'},
  ],
  'session': {
    'state': {
      'x': {'hp': 0},
    },
  },
  if (image)
    'images': [
      {'id': 'map', 'mime': 'image/png', 'name': '地图'},
    ],
};

Uint8List jsonBytes(Object? value) =>
    Uint8List.fromList(utf8.encode(jsonEncode(value)));

Uint8List zipped(Map<String, Object?> manifest, Map<String, Uint8List> media) {
  final archive = Archive();
  archive.addFile(ArchiveFile.bytes('prep.json', jsonBytes(manifest)));
  for (final entry in media.entries) {
    archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

Future<Uint8List> png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(Colors.teal, BlendMode.src);
  canvas.drawLine(
    const Offset(0, 0),
    Offset(width.toDouble(), height.toDouble()),
    Paint()..color = Colors.red,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('JSON maps supported actors without past progress and uses stable per-package ids', () {
    final json = jsonBytes(manifest());
    final source = decodePrepPack(
      Uint8List.fromList([0xef, 0xbb, 0xbf, ...json]),
    );
    expect(source.units.map((unit) => unit.kind.name), ['npc', 'monster']);
    final npc = source.units.first;
    expect(npc.toCandidate(), containsPair('hp', 8));
    expect(npc.maxHp, 12);
    expect(npc.actions, 2);
    expect(npc.armor, 3);
    expect(npc.toCandidate().containsValue('禁止下发的剧情'), isFalse);
    final monster = source.units.last;
    expect(monster.hp, 0);
    expect(monster.dex, 50);
    expect(monster.missingStats, isTrue);
    expect(decodePrepPack(json).units.first.id, npc.id);
    expect(
      decodePrepPack(jsonBytes(manifest(id: 'other'))).units.first.id,
      isNot(npc.id),
    );
    expect(
      () => decodePrepPack(jsonBytes(manifest()..['system'] = 'dnd5e')),
      throwsFormatException,
    );
    expect(
      () => decodePrepPack(jsonBytes(manifest(image: true))),
      throwsFormatException,
    );
  });

  test('ZIP accepts manifest and media and rejects missing files, traversal and wrong mime', () async {
    final image = await png(20, 8);
    final file = zipped(manifest(image: true), {'media/map': image});
    final parsed = decodePrepPack(file);
    expect(parsed.pictures.single.bytes, image);
    final draft = await prepareRoomPrep(parsed);
    expect(draft.assets.single.name, '地图');
    expect(draft.assets.single.data, startsWith('data:image/png;base64,'));
    expect(draft.resizedImages, 0);
    expect(
      () => decodePrepPack(zipped(manifest(image: true), {})),
      throwsFormatException,
    );
    expect(
      () => decodePrepPack(zipped(manifest(image: true), {'../map': image})),
      throwsFormatException,
    );
    expect(
      () => decodePrepPack(
        zipped(manifest(image: true), {
          'media/map': Uint8List.fromList([255, 216, 255, 0]),
        }),
      ),
      throwsFormatException,
    );
    expect(
      () => decodePrepPack(Uint8List.sublistView(file, 0, file.length - 8)),
      throwsFormatException,
    );
  });

  test(
    'ZIP checks the actual decompressed byte count against the directory',
    () {
      final file = zipped(manifest(image: true), {
        'media/map': Uint8List(65536),
      });
      final data = ByteData.sublistView(file);
      final directory = data.getUint32(file.length - 6, Endian.little);
      final secondHeader = directory + 46 + 'prep.json'.length;
      expect(data.getUint32(secondHeader, Endian.little), 0x02014b50);
      data.setUint32(secondHeader + 24, 32, Endian.little);
      expect(() => decodePrepPack(file), throwsFormatException);
    },
  );

  test('overwide image stays a usable stage asset', () async {
    final source = decodePrepPack(
      zipped(manifest(image: true), {'media/map': await png(3600, 24)}),
    );
    final draft = await prepareRoomPrep(source);
    expect(draft.resizedImages, 1);
    expect(draft.assets.single.data.length, lessThan(2 * 1024 * 1024));
  });

  test('full WDP1 link downloads by a fragmentless endpoint and authenticates the tag', () async {
    final aes = AesGcm.with256bits();
    final rawKey = List<int>.generate(32, (i) => i);
    final keyText = base64UrlEncode(rawKey).replaceAll('=', '');
    const prefix = 'https://example.test/cardshare';
    const id = 'a12345678901234567890123';
    final url = '$prefix/s/$id#$keyText';
    final key = SecretKey(rawKey);
    final clear = jsonBytes(manifest());
    final sealed = await aes.encrypt(clear, secretKey: key);
    final data = Uint8List.fromList([
      ...ascii.encode('WDP1'),
      ...sealed.nonce,
      ...sealed.cipherText,
      ...sealed.mac.bytes,
    ]);
    final link = PrepShareLink.parse(url);
    expect(link.endpoint.toString(), '$prefix/api/packs/$id');
    expect(link.endpoint.hasFragment, isFalse);
    expect(decodePrepPack(await link.open(data)).units.length, 2);
    data[data.length - 1] ^= 1;
    await expectLater(link.open(data), throwsFormatException);
    expect(() => PrepShareLink.parse('$prefix/s/$id'), throwsFormatException);
    expect(
      () => PrepShareLink.parse('http://example.test/cardshare/s/$id#$keyText'),
      throwsFormatException,
    );
    expect(
      () => PrepShareLink.parse(
        'https://name@example.test/cardshare/s/$id#$keyText',
      ),
      throwsFormatException,
    );
    expect(
      PrepShareLink.parse('https://example.test/cardshare/s/$id#$keyText')
          .endpoint
          .path,
      '/cardshare/api/packs/$id',
    );
  });

  test('KP merges pools, saves and restores without sending private content to peers', () async {
    final room = RoomUiFixture()..bootSync();
    final before = await prepareRoomPrep(
      decodePrepPack(
        zipped(manifest(image: true), {'media/map': await png(10, 8)}),
      ),
    );
    room.host.addLocalActor({'id': 'original', 'kind': 'npc', 'name': '已有角色'});
    room.host.addAsset({'name': '已有素材', 'data': kFakePngDataUrl});
    final original = room.host.localAssets.single['id'];
    await room.kpSession.hostAction('asset.reveal', {
      'id': original,
      'revealed': true,
    });
    final stage = jsonEncode(room.host.state['scene']);
    final player = jsonEncode(room.stateOf('p1'));
    final seq = room.host.log.seq;
    final result = await room.controllers[kHostSeat]!.importPrep(before);
    expect(result.saved, isTrue);
    expect(result.added, (
      npcs: 1,
      monsters: 1,
      images: 1,
      encounters: 0,
      duplicates: 0,
    ));
    expect(room.host.log.seq, seq);
    expect(jsonEncode(room.host.state['scene']), stage);
    expect(jsonEncode(room.stateOf('p1')), player);
    final publicSync = jsonEncode(room.host.syncFor('p1').toJson());
    expect(publicSync, isNot(contains(before.assets.single.id)));
    expect(publicSync, isNot(contains('雾影')));
    final saves = room.saves.get(room.kpSession.code)!;
    final restored = RoomHost(roomHostOpts())..adoptSave(saves);
    expect(restored.localActors.map((it) => it['name']), ['已有角色', '向导', '雾影']);
    expect(restored.localAssets.last['revealed'], false);
    expect(restored.importPrep(kHostSeat, before).duplicates, 3);
    expect(() => restored.importPrep('p1', before), throwsFormatException);
    expect(room.plSessions['p1']!.canImportPrep, isFalse);
    expect(
      () => room.plSessions['p1']!.importPrep(before),
      throwsFormatException,
    );
    final dnd = RoomHost(
      roomHostOpts(meta: RoomModule.create(RoomModule.dnd, {})),
    );
    expect(() => dnd.importPrep(kHostSeat, before), throwsFormatException);
    expect(dnd.localAssets, isEmpty);
    for (var i = 0; i < 65; i++) {
      restored.addAsset({'name': '手动素材 $i', 'data': kFakePngDataUrl});
    }
    expect(restored.localAssets, hasLength(61));
    expect(
      restored.localAssets.any((it) => it['id'] == before.assets.single.id),
      isTrue,
    );
    await room.kpSession.hostAction('asset.reveal', {
      'id': before.assets.single.id,
      'revealed': true,
    });
    expect(
      jsonEncode(room.stateOf('p1')['scene']),
      contains(before.assets.single.id),
    );
  });

  testWidgets(
    'both KP tabs open the import dialog and the player has no entry',
    (tester) async {
      final room = RoomUiFixture()..bootSync();
      Widget roomPanel(String seat) => MaterialApp(
        home: Scaffold(body: room.scoped(seat, child: const GpKpLeft())),
      );
      await tester.pumpWidget(roomPanel(kHostSeat));
      final entry = find.byKey(GpKpLeftKeys.importPrep);
      expect(entry, findsOneWidget);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text('选择本机 JSON 或 ZIP'), findsOneWidget);
      expect(find.text('读取分享链接'), findsOneWidget);
      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      room.locals[kHostSeat]!.setTab('left', 1);
      await tester.pumpAndSettle();
      expect(entry, findsOneWidget);
      await tester.pumpWidget(roomPanel('p1'));
      expect(entry, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('导入或恢复的候选可以从战斗准备实际部署', (tester) async {
    final room = RoomUiFixture()..bootSync(inGame: true);
    final draft = await prepareRoomPrep(decodePrepPack(jsonBytes(manifest())));
    await room.controllers[kHostSeat]!.importPrep(draft);
    final npc = draft.units.first;
    expect(room.locals[kHostSeat]!.pendingActors, isEmpty);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: room.scoped(kHostSeat, child: const CombatSheet()),
          ),
        ),
      ),
    );
    final choice = find.byKey(CombatSheetKeys.monsterToggle(npc.id));
    expect(choice, findsOneWidget);
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pump();
    final deploy = find.byKey(CombatSheetKeys.deploy);
    await tester.ensureVisible(deploy);
    await tester.tap(deploy);
    await tester.pumpAndSettle();
    expect(jsonEncode(room.host.state['combat']), contains(npc.id));
    expect(jsonEncode(room.host.state['combat']), contains('"armor":3'));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  final realPath = Platform.environment['FOGLAMP_SMOKE_PACK'];
  if (realPath != null) {
    test(
      'actual 1.2 export prepares all 9 NPC, 18 monsters and 10 pictures',
      () async {
        final parsed = decodePrepPack(await File(realPath).readAsBytes());
        final draft = await prepareRoomPrep(parsed);
        expect(
          draft.units.where((unit) => unit.kind.name == 'npc'),
          hasLength(9),
        );
        expect(
          draft.units.where((unit) => unit.kind.name == 'monster'),
          hasLength(18),
        );
        expect(draft.assets, hasLength(10));
      },
    );
  }
}
