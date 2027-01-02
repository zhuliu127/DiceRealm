import 'dart:convert';
import 'dart:typed_data';

import 'package:dice_realm/domain/character.dart';
import 'package:dice_realm/net/share_client.dart';
import 'package:dice_realm/repo/character_repo.dart';
import 'package:dice_realm/repo/card_transfer.dart';
import 'package:dice_realm/repo/shared_character.dart';
import 'package:dice_realm/repo/prep_share_reader.dart';
import 'package:dice_realm/repo/prep_pack_reader.dart';
import 'package:dice_realm/ui/shared_character_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final example =
      'https://share.example.org/cardshare/s/${"a" * 24}#${"A" * 43}';
  test('one common link format, keep fragment local, reject old forms', () {
    expect(
      PrepShareLink.parse(example).endpoint.toString(),
      'https://share.example.org/cardshare/api/packs/${'a' * 24}',
    );
    for (final value in [
      example.split('#').first,
      example.replaceFirst('/cardshare', '/coc'),
      example.replaceFirst('/cardshare', '/wudeng'),
      example.replaceFirst('https', 'http'),
      example.replaceFirst('share.example.org', 'user@share.example.org'),
    ]) {
      expect(() => PrepShareLink.parse(value), throwsFormatException);
    }
  });
  for (final rule in ['coc7', 'dnd5e']) {
    test('both file and link make new copies · $rule', () async {
      final row = newCharacter(rule)
        ..['characterName'] = '测试角色'
        ..['id'] = 'original';
      final raw = exportCardJson(Character(row));
      final sealed = await sealShare(utf8.encode(raw));
      final link = '${example.split('#').first}#${sealed.fragment}';
      final fromLink = await readCharacterLink(
        link,
        reader: (s) async =>
            fogCardDocument(await PrepShareLink.parse(s).open(sealed.bytes)),
      );
      expect(fromLink.system, rule);
      final storage = MemoryStorage();
      final repo = CharacterRepo(storage: storage);
      final a = (await importIntoRepo(repo, raw)).single,
          b = (await importIntoRepo(repo, fromLink.document)).single;
      expect(a.id, isNot('original'));
      expect(a.id, isNot(b.id));
      expect(a.ruleSystemId, b.ruleSystemId);
      final fresh = CharacterRepo(storage: storage);
      await fresh.load();
      expect(fresh.all.length, 2);
      final bad = Uint8List.fromList(sealed.bytes);
      bad.last ^= 1;
      await expectLater(
        PrepShareLink.parse(link).open(bad),
        throwsFormatException,
      );
    });
  }
  test(
    'role files and versionless archives cannot be mistaken for prep or cards',
    () async {
      for (final fmt in ['wudeng.player', 'wudeng.prep']) {
        final raw = jsonEncode({'id': 'test', 'format': fmt, 'version': 1});
        expect(() => parseCardImport(raw), throwsA(isA<CardImportError>()));
        expect(
          () => UnifiedPrep.parse(utf8.encode(raw)),
          throwsFormatException,
        );
        await expectLater(
          readCharacterLink(example, reader: (_) async => raw),
          throwsFormatException,
        );
      }
      expect(
        () => UnifiedPrep.parse(utf8.encode(exportCardJson(Character()))),
        throwsFormatException,
      );
    },
  );
  testWidgets('preview requires confirmation and displays the rule', (t) async {
    SharedCharacter? result;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async {
                result = await showDialog<SharedCharacter>(
                  context: c,
                  builder: (_) => SharedCharacterDialog(
                    reader: (url) async =>
                        SharedCharacter('{}', '向导', 'dnd5e', 'D&D 5E · Lv.5'),
                  ),
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    for (final confirm in [false, true]) {
      await t.tap(find.text('打开'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('shared_character_url')), example);
      await t.tap(find.byKey(const Key('shared_character_submit')));
      await t.pumpAndSettle();
      expect(find.text('向导'), findsOneWidget);
      expect(find.textContaining('D&D 5E'), findsOneWidget);
      expect(result, isNull);
      await t.tap(find.text(confirm ? '确认导入' : '取消'));
      await t.pumpAndSettle();
    }
    expect(result?.system, 'dnd5e');
  });
}
