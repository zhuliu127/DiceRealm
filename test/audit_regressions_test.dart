// ============================================================
// test/audit_regressions_test.dart — v2.50.0 审计问题的回归用例
//
// 每一条对应审计报告里的一个具体 bug，尽量**只测行为**（不抄实现）：
//   ① 反击获胜时伤害打在**攻击方**身上 → 扣的是攻击方护甲，
//      不能错用防守方护甲（旧实现 `o['armor']` 恒指防守方）；
//   ② 房间 patch 的 `sanLoss` 必须写**顶层**（character.dart / recalc
//      读的就是顶层），否则保存后会被 recalc 用旧值覆盖掉；
//   ③ effAttrs / ageAdjustOf 的缓存必须写入缓存体本身，
//      不能只写签名（否则第二次同输入直接命中旧值）；
//   ④ 房间卡摘要的职业名要能读到 basicInfo.occupationName；
//   ⑤ 性别选择器对空 / 非预设值必须归一，不能把非法值塞进 SegmentedButton；
//   ⑥ 头像「编辑暂存」不能覆盖原文件（取消编辑必须能还原）。
// ============================================================

import 'dart:convert' show jsonEncode;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dice_realm/domain/character.dart';
import 'package:dice_realm/domain/engine.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/room_model_save.dart';
import 'package:dice_realm/domain/room_ports.dart';
import 'package:dice_realm/domain/room_rules.dart';
import 'package:dice_realm/repo/avatar_store.dart';
import 'package:dice_realm/ui/create/chargen_logic.dart';
import 'package:dice_realm/ui/room/sheets/card_sheet_payload.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 造一张最小可用角色卡（属性齐备 + 已 recalc）。
Character _card({num age = 30}) {
  final c = Character();
  c.raw['id'] = 'card0001';
  c.raw['characterName'] = '测试调查员';
  c.basicInfo['age'] = age;
  for (final k in <String>[
    'str', 'con', 'siz', 'dex', 'app', 'int', 'pow', 'edu', 'luck',
  ]) {
    c.attributes[k] = 60;
  }
  recalc(c);
  return c;
}

const CocRules _rules = CocRules();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ----------------------------------------------------------
  // ① 反击获胜：护甲归属
  // ----------------------------------------------------------
  group('① 反击伤害的护甲归属', () {
    Map<String, Object?> fightback({
      required int defenderArmor,
      required int attackerArmor,
    }) =>
        <String, Object?>{
          // 攻击方 50 / 掷 40 → 常规成功；防守方 50 / 掷 10 → 极难成功
          // ⇒ 反击方胜，伤害由防守方造成、打在攻击方身上。
          'attack': <String, Object?>{
            'name': '格斗',
            'value': 50,
            'roll': 40,
          },
          'defense': <String, Object?>{
            'name': '反击',
            'value': 50,
            'roll': 10,
            'mode': 'fightback',
            'damage': <String, Object?>{'expr': '2D6', 'db': '0'},
          },
          'damage': <String, Object?>{'expr': '1D4', 'db': '0'},
          'armor': <String, Object?>{'value': defenderArmor},
          'attackerArmor': <String, Object?>{'value': attackerArmor},
          'impale': false,
          'rng': () => 0.5,
        };

    test('反击获胜时扣的是攻击方护甲，不是防守方的 99', () {
      final res = _rules.resolveAttack(
        fightback(defenderArmor: 99, attackerArmor: 2),
      );
      expect(res['outcome'], 'defender_wins',
          reason: '防守方极难成功 vs 攻击方常规成功 → 反击方胜');
      final dmg = asMap(res['damage']);
      expect(dmg['armor'], 2,
          reason: '反击打的是攻击方，护甲必须取 attackerArmor=2');
      expect(jsNum(dmg['applied']), greaterThan(0),
          reason: '若误用防守方护甲 99，伤害会被抹成 0');
    });

    test('没给 attackerArmor 时按无甲结算（不拿防守方护甲顶替）', () {
      final res = _rules.resolveAttack(<String, Object?>{
        'attack': <String, Object?>{'name': '格斗', 'value': 50, 'roll': 40},
        'defense': <String, Object?>{
          'name': '反击',
          'value': 50,
          'roll': 10,
          'mode': 'fightback',
          'damage': <String, Object?>{'expr': '2D6', 'db': '0'},
        },
        'damage': <String, Object?>{'expr': '1D4', 'db': '0'},
        'armor': <String, Object?>{'value': 12},
        'impale': false,
        'rng': () => 0.5,
      });
      final dmg = asMap(res['damage']);
      expect(dmg['armor'], 0, reason: '攻击方护甲未知 → 0（不猜、不借用）');
    });

    test('攻击方命中时仍用防守方护甲（不能把两者搞反）', () {
      final res = _rules.resolveAttack(<String, Object?>{
        'attack': <String, Object?>{'name': '格斗', 'value': 80, 'roll': 5},
        'defense': <String, Object?>{'mode': 'none'},
        'damage': <String, Object?>{'expr': '2D6', 'db': '0'},
        'armor': <String, Object?>{'value': 3},
        'attackerArmor': <String, Object?>{'value': 40},
        'impale': false,
        'rng': () => 0.5,
      });
      expect(res['outcome'], 'hit');
      expect(asMap(res['damage'])['armor'], 3,
          reason: '命中时减免的是被击中一方（防守方）的护甲');
    });
  });

  // ----------------------------------------------------------
  // ② sanLoss 必须写顶层
  // ----------------------------------------------------------
  group('② 房间 patch 的 sanLoss 落点', () {
    test('写到顶层 card[sanLoss]，且 status 镜像同步', () {
      final card = _card();
      final r = resolveRoomCardPatch(
        const RoomCardPatch(
          charId: 'card0001',
          patch: <String, Object?>{'sanLoss': 7},
        ),
        <String, Map<String, Object?>>{'card0001': card.raw},
        null,
      );
      expect(r.ok, isTrue);
      expect(jsNum(card.raw['sanLoss']), 7,
          reason: 'recalc / character.dart 读的是顶层 sanLoss');
      expect(jsNum(card.status['sanLoss']), 7,
          reason: 'status 里的镜像也要更新，界面才看得到');
    });

    test('保存后 recalc 不会把 sanLoss 冲回 0', () {
      final card = _card();
      resolveRoomCardPatch(
        const RoomCardPatch(
          charId: 'card0001',
          patch: <String, Object?>{'sanLoss': 9},
        ),
        <String, Map<String, Object?>>{'card0001': card.raw},
        null,
      );
      recalc(card);
      expect(jsNum(card.raw['sanLoss']), 9,
          reason: 'recalc 只以顶层为真源 —— 顶层写对了就丢不了');
    });

    test('超额值被夹到 0–99', () {
      final card = _card();
      resolveRoomCardPatch(
        const RoomCardPatch(
          charId: 'card0001',
          patch: <String, Object?>{'sanLoss': 500},
        ),
        <String, Map<String, Object?>>{'card0001': card.raw},
        null,
      );
      expect(jsNum(card.raw['sanLoss']), 99);
    });
  });

  // ----------------------------------------------------------
  // ③ 缓存必须写入缓存体
  // ----------------------------------------------------------
  group('③ effAttrs / ageAdjustOf 缓存', () {
    test('改年龄后再取 effAttrs，返回的是新值', () {
      final c = _card(age: 25);
      final int before = jsNum(effAttrs(c)['str']);
      c.basicInfo['age'] = 75; // 高龄会扣 STR / CON 等
      final int after = jsNum(effAttrs(c)['str']);
      expect(after, lessThan(before),
          reason: '年龄改了必须重算；只写签名不写值会永远返回旧缓存');
    });

    test('ageAdjustOf 第二次调用仍返回正确结果', () {
      final c = _card(age: 75);
      final first = ageAdjustOf(c);
      final second = ageAdjustOf(c);
      expect(jsonEncode(_deep(second)), jsonEncode(_deep(first)),
          reason: '缓存命中也不能返回更早的旧值');
      expect(asMap(c.raw['ageAdj']).isNotEmpty, isTrue,
          reason: '缓存体必须真的写进 raw[ageAdj]');
    });
  });

  // ----------------------------------------------------------
  // ④ 职业名来源
  // ----------------------------------------------------------
  group('④ 房间卡摘要的职业名', () {
    test('只写了 basicInfo.occupationName 的卡也能显示职业', () {
      final c = _card();
      c.basicInfo['occupationName'] = '记者';
      c.basicInfo['occupation'] = '';
      c.raw.remove('occupationName');
      expect(cardToRoomSheet(c)['occupation'], '记者');
    });
  });

  // ----------------------------------------------------------
  // ⑤ 性别归一
  // ----------------------------------------------------------
  group('⑤ 性别归一（SegmentedButton 不能吃到非法值）', () {
    test('空 / 未知 / 英文都归一到三个合法选项', () {
      expect(normalizedGender(''), '男');
      expect(normalizedGender(null), '男');
      expect(normalizedGender('男'), '男');
      expect(normalizedGender('女'), '女');
      expect(normalizedGender('其他'), '其他');
      expect(normalizedGender('男性'), '男');
      expect(normalizedGender('female'), '女');
      expect(normalizedGender('外星人'), '其他',
          reason: '非空但不在预设里 → 其他（不能原样塞进 selected）');
      for (final v in <Object?>['', null, '男性', 'female', '外星人', '其他']) {
        expect(kGenderOptions.contains(normalizedGender(v)), isTrue);
      }
    });
  });

  // ----------------------------------------------------------
  // ⑥ 头像暂存写入
  // ----------------------------------------------------------
  group('⑥ 头像暂存写入（编辑可取消）', () {
    late Directory tmp;
    late Uint8List png;

    setUpAll(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 40, 40),
        Paint()..color = const Color(0xFF3366CC),
      );
      final img = await recorder.endRecording().toImage(40, 40);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      png = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    });

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('audit_avatar_');
      avatarStore.rootOverride = tmp.path;
    });

    tearDown(() {
      avatarStore.rootOverride = null;
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('importBytesStaged 不覆盖同名旧图，pruneExcept 只留被引用的那张', () async {
      final first = await avatarStore.importBytesStaged(png, 'card0001');
      expect(first, isNotNull);
      expect(first, startsWith('avatars/card0001_'),
          reason: '暂存写入必须带变体后缀，否则换图会直接覆掉原文件');

      final second = await avatarStore.importBytesStaged(png, 'card0001');
      expect(second, isNot(first));

      final dir = Directory('${tmp.path}${Platform.pathSeparator}avatars');
      final names = dir
          .listSync()
          .whereType<File>()
          .map((File f) => f.uri.pathSegments.last)
          .where((String n) => n.startsWith('card0001'))
          .toList();
      expect(names.length, 2, reason: '暂存期间两张图都得留着');

      final removed = await avatarStore.pruneExcept('card0001', second);
      expect(removed, 1);
      expect(await avatarStore.fileOf(first), isNull);
      expect(await avatarStore.fileOf(second), isNotNull);
    });

    test('pruneExcept 不碰别的卡的头像', () async {
      final mine = await avatarStore.importBytesStaged(png, 'card0001');
      final other = await avatarStore.importBytesStaged(png, 'card0002');
      await avatarStore.pruneExcept('card0001', mine);
      expect(await avatarStore.fileOf(mine), isNotNull);
      expect(await avatarStore.fileOf(other), isNotNull,
          reason: '清理必须按 cardId 前缀精确匹配，不能扫掉别人的图');
    });
  });
}

/// 深拷贝一份 Map（只为做稳定的 JSON 比较）。
Map<String, Object?> _deep(Map<String, Object?> src) {
  final out = <String, Object?>{};
  src.forEach((k, v) {
    if (v is Map) {
      out[k] = _deep(Map<String, Object?>.from(v));
    } else if (v is List) {
      out[k] = v.map((Object? e) => e is Map ? _deep(Map<String, Object?>.from(e)) : e).toList();
    } else {
      out[k] = v;
    }
  });
  return out;
}
