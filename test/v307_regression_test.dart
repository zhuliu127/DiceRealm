import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/character.dart';
import 'package:dice_realm/domain/engine.dart' as eng;
import 'package:dice_realm/domain/room_model.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_rules.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/repo/character_repo.dart';
import 'package:dice_realm/repo/room_state_writer.dart';
import 'package:dice_realm/ui/room/sheets/card_sheet_payload.dart';
import 'package:dice_realm/ui/room/room_card_saver.dart';

Character coc() {
  final c = Character();
  c.basicInfo['age'] = 60;
  c.raw['characterName'] = 'QA';
  c.raw['playerName'] = 'PL';
  for (final k in [
    'str',
    'con',
    'dex',
    'siz',
    'int',
    'pow',
    'edu',
    'app',
    'luck',
  ]) {
    c.attributes[k] = 60;
  }
  return eng.recalc(c);
}

Character dnd(int lv, String cls) => generateOneDnd5e(
  level: lv,
  forcedClassId: cls,
  forcedRaceId: 'human',
  rng: () => 0.5,
);

class FailStorage extends MemoryStorage {
  bool fail = false;
  @override
  Future<void> save(Map<String, Map<String, Object?>> cards) async {
    if (fail) throw StateError('QA');
    await super.save(cards);
  }
}

RoomHost bind(Character c) {
  final h = RoomHost(
    RoomHostOptions(
      meta: {'code': 'TEST'},
      rules: const CocRules(),
      rng: () => 0.0,
    ),
  );
  h.attachPeer({'seat': 'a', 'role': 'player'});
  h.intent('a', {
    'op': 'char',
    'p': {'id': c.id, 'name': 'QA', 'sheet': cardToRoomSheet(c)},
  });
  return h;
}

void main() {
  test('房间写回保留背包、长武器表和 SAN，解绑后不再生成补丁', () async {
    final c = coc();
    c.raw['armors'] = [
      {'name': 'coat', 'armor': 3},
    ];
    c.raw['items'] = [
      {'name': 'abc', 'qty': 3},
    ];
    c.raw['weapons'] = [
      for (var i = 0; i < 21; i++)
        <String, Object?>{
          'name': 'bow$i',
          'skill': '弓',
          'damage': '1D6',
          'qty': 3,
          'range': '30码',
          'category': '常规武器',
          'note': 'QA',
        },
    ];
    final dir = await Directory.systemTemp.createTemp('roomDisk');
    addTearDown(() => dir.delete(recursive: true));
    final repo = CharacterRepo(directory: dir);
    await repo.load();
    expect(await repo.save(c), isTrue);
    final h = bind(c);
    expect((cardToRoomSheet(c)['attrs'] as Map)['dex'], 54);
    h.intent('host', {
      'op': 'act',
      'p': {'op': 'room.start'},
    });
    h.intent('host', {
      'op': 'act',
      'p': {'op': 'sheet.sanloss', 'seat': 'a', 'dice': '1D4'},
    });
    final patch = roomCardPatchOf(h.syncFor('a').state, 'a')!;
    final wr = await CharacterRepoRoomCardSink(repo).write(patch);
    expect(wr.ok, isTrue);
    await repo.load();
    final saved = repo.get(c.id)!;
    expect(saved.status['currentSAN'], 59);
    expect(saved.raw['weapons'], hasLength(21));
    expect((saved.raw['weapons'] as List).first['range'], '30码');
    expect((saved.raw['items'] as List).first['qty'], 3);
    h.intent('a', {
      'op': 'char',
      'p': {'id': '', 'name': '', 'sheet': {}},
    });
    expect(roomCardPatchOf(h.syncFor('a').state, 'a'), isNull);
  });
  test('共享存档逐席生成，其他席位收不到私密信息或素材', () {
    final h = bind(coc());
    h.attachPeer({'seat': 'b', 'role': 'player'});
    h.privateBySeat['a'] = [
      {'text': 'secret-a'},
    ];
    h.localAssets.add({'name': 'hide-from-b'});
    final ps = h.shareSave('host', {'save': h.save()});
    String payload(String seat) =>
        jsonEncode(ps.firstWhere((p) => p.to == seat).msg.toJson());
    expect(payload('a'), contains('secret-a'));
    expect(payload('b'), isNot(contains('secret-a')));
    expect(payload('b'), isNot(contains('hide-from-b')));
  });
  test('回退同时恢复权威名册和玩家可见的 HP', () {
    final h = bind(coc());
    h.intent('host', {
      'op': 'act',
      'p': {'op': 'room.start'},
    });
    int hp() =>
        ((roomCardPatchOf(h.syncFor('a').state, 'a')!.patch['status']
                    as Map)['currentHP']
                as num)
            .toInt();
    final initial = hp();
    expect(initial, greaterThan(2));
    final before = h.log.seq;
    h.stateApply('a', {
      'status': {'currentHP': 2},
    }, <String, Object?>{});
    expect(hp(), 2);
    h.rollback(before + 1);
    expect(hp(), initial);
    expect(
      ((h.roster.get('a')!['sheet'] as Map)['status'] as Map)['currentHP'],
      initial,
    );
  });
  test('结构损坏的 JSON 名册不允许被新建角色覆盖', () async {
    final dir = await Directory.systemTemp.createTemp('badCards');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/characters.json');
    const bad = '{"cards":{"old":42}}';
    await file.writeAsString(bad);
    final repo = CharacterRepo(directory: dir);
    await repo.load();
    expect(repo.lastError, isNotNull);
    expect(await repo.save(coc()), isFalse);
    expect(await file.readAsString(), bad);
  });
  test('受伤的 D&D 旧卡缺初始化标记时保留 HP', () {
    final c = dnd(5, 'fighter');
    c.status.remove('_draftFull');
    c.status.remove('_inited');
    c.status['currentHP'] = 2;
    expect(recalcDnd5e(normalizeDnd5e(c)).status['currentHP'], 2);
  });
  test('奥法骑士与诡术师获得三分之一施法者的法术位', () {
    for (final id in ['fighter', 'rogue']) {
      final c = dnd(10, id);
      dnd5eData(c)['subclassId'] = id == 'fighter'
          ? 'eldritch_knight'
          : 'arcane_trickster';
      recalcDnd5e(c);
      expect((c.raw['derivedStats'] as Map)['spellSlots'], {'1': 4, '2': 3});
    }
  });
  test('武僧移动需要无甲无盾，高等级豁免熟练随职业更新', () {
    final c = dnd(14, 'monk');
    c.raw['armors'] = [];
    dnd5eData(c)['shieldEquipped'] = false;
    recalcDnd5e(c);
    expect((c.raw['derivedStats'] as Map)['saveProficiencies'], hasLength(6));
    expect((c.raw['derivedStats'] as Map)['speed'], 55);
    dnd5eData(c)['shieldEquipped'] = true;
    recalcDnd5e(c);
    expect((c.raw['derivedStats'] as Map)['speed'], 30);
    final r = dnd(15, 'rogue');
    expect(
      (r.raw['derivedStats'] as Map)['saveProficiencies'],
      contains('wis'),
    );
  });
  test('批量写入失败，内存与存储均保留原名册', () async {
    final s = FailStorage();
    final repo = CharacterRepo(storage: s);
    await repo.load();
    final original = coc();
    expect(await repo.save(original), isTrue);
    final updated = original.clone()..raw['characterName'] = 'new';
    s.fail = true;
    expect(
      await repo.saveBatch([updated, coc()..raw['id'] = 'extra']),
      isFalse,
    );
    expect(repo.get(original.id)!.characterName, 'QA');
    expect(repo.get('extra'), isNull);
    expect((await s.load()).keys, [original.id]);
  });
  test('降级后重新计算属性提升', () {
    final c = dnd(8, 'fighter');
    final d = dnd5eData(c);
    expect((d['asiBonuses'] as Map).values.where((v) => v > 0), isNotEmpty);
    d['level'] = 1;
    recalcDnd5e(c);
    expect((d['asiBonuses'] as Map).values.where((v) => v > 0), isEmpty);
  });
  test('契术师可保留低环法术，重复与未知法术被拒绝', () {
    final c = dnd(3, 'warlock');
    final d = dnd5eData(c);
    d['spells'] = ['hex'];
    expect(dnd5eSpellSelectionValid(c), isTrue);
    d['spells'] = ['hex', 'hex'];
    expect(dnd5eSpellSelectionValid(c), isFalse);
    d['spells'] = ['missing'];
    expect(dnd5eSpellSelectionValid(c), isFalse);
  });
  test('戏法和专精上限按照等级提高', () {
    for (final cls in ['warlock', 'bard', 'druid']) {
      expect(dnd5eCantripLimit(dnd(10, cls)), 4);
    }
    expect(dnd5eExpertiseLimit(dnd(3, 'bard')), 2);
    expect(dnd5eExpertiseLimit(dnd(10, 'bard')), 4);
    expect(dnd5eExpertiseLimit(dnd(6, 'rogue')), 4);
  });
  test('合法低骰组和购点分别校验', () {
    final c = dnd(1, 'fighter');
    final d = dnd5eData(c);
    d['attrMethod'] = 'roll_4d6';
    d['rolledGroups'] = [
      for (int i = 3; i <= 8; i++) {'total': i},
    ];
    d['baseAttributes'] = {
      'str': 3,
      'dex': 4,
      'con': 5,
      'int': 6,
      'wis': 7,
      'cha': 8,
    };
    expect(dndAttributeError(c), isNull);
    d['attrMethod'] = 'point_buy';
    expect(dndAttributeError(c), isNotNull);
  });
}
