import 'package:dice_realm/domain/character.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_ai.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_data.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_rules.dart';
import 'package:dice_realm/domain/engine.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/normalize.dart';
import 'package:dice_realm/domain/preset_gen.dart' as preset;
import 'package:dice_realm/domain/rule_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('D&D 5e 基础数学与规则公式', () {
    test('调整值计算符合 PHB floor((score-10)/2)', () {
      expect(dnd5eModifier(1), -5);
      expect(dnd5eModifier(8), -1);
      expect(dnd5eModifier(9), -1);
      expect(dnd5eModifier(10), 0);
      expect(dnd5eModifier(11), 0);
      expect(dnd5eModifier(15), 2);
      expect(dnd5eModifier(16), 3);
      expect(dnd5eModifier(20), 5);
    });

    test('熟练加值按 1/5/9/13/17 级阶梯递增', () {
      expect(dnd5eProficiencyBonus(1), 2);
      expect(dnd5eProficiencyBonus(4), 2);
      expect(dnd5eProficiencyBonus(5), 3);
      expect(dnd5eProficiencyBonus(8), 3);
      expect(dnd5eProficiencyBonus(9), 4);
      expect(dnd5eProficiencyBonus(13), 5);
      expect(dnd5eProficiencyBonus(17), 6);
      expect(dnd5eProficiencyBonus(20), 6);
    });

    test('标准数列刚好花费 27 点购点', () {
      final spent = dnd5ePointBuySpent(<String, Object?>{
        'str': 15,
        'dex': 14,
        'con': 13,
        'int': 12,
        'wis': 10,
        'cha': 8,
      });
      expect(spent, 27);
      expect(
        dnd5ePointBuySpent(<String, Object?>{
          'str': 16,
          'dex': 8,
          'con': 8,
          'int': 8,
          'wis': 8,
          'cha': 8,
        }),
        10,
      );
    });

    test('4d6 取高 3 产出 6 组 3..18 的降序结果', () {
      final groups = dnd5eRoll4d6DropLowest();
      expect(groups.length, 6);
      for (var i = 0; i < groups.length; i++) {
        expect(groups[i].dice.length, 4);
        expect(groups[i].total, inInclusiveRange(3, 18));
        if (i > 0) {
          expect(groups[i - 1].total, greaterThanOrEqualTo(groups[i].total));
        }
      }
    });
  });

  group('D&D 5e 派生计算（HP / AC / 技能 / 施法）', () {
    test('高等精灵 1级法师：标准数列 + 种族加值 + 法师护甲/无甲 + 法术DC', () {
      final c = Character(newCharacter(RuleRegistry.dnd5e.id));
      final d = dnd5eData(c);
      d['raceId'] = 'elf';
      d['subraceId'] = 'high_elf'; // DEX+2, INT+1
      d['classId'] = 'wizard'; // d6, INT/WIS save, INT caster
      d['backgroundId'] = 'sage'; // arcana, history
      d['classSkillPicks'] = <String>['investigation', 'religion'];
      d['baseAttributes'] = <String, Object?>{
        'str': 8,
        'dex': 14,
        'con': 13,
        'int': 15,
        'wis': 12,
        'cha': 10,
      };
      recalc(c);

      expect(c.attributes['dex'], 16); // 14 + 2
      expect(c.attributes['int'], 16); // 15 + 1
      expect(c.derivedStats['maxHP'], 7); // 6 + 1(CON)
      expect(c.derivedStats['ac'], 13); // 10 + 3(DEX)
      expect(c.derivedStats['initiative'], 3);
      expect(c.derivedStats['proficiencyBonus'], 2);
      expect(c.derivedStats['spellSaveDC'], 13); // 8 + 2 + 3
      expect(c.derivedStats['spellAttackBonus'], 5); // 2 + 3
      expect(asMap(c.derivedStats['spellSlots'])['1'], 2);

      // 察觉由精灵自动授予（WIS+1 + PB+2 = +3）
      expect(c.derivedStats['passivePerception'], 13);
      final arcana = asList(c.raw['skills'])
          .map(asMap)
          .firstWhere((s) => s['id'] == 'arcana');
      expect(arcana['proficient'], isTrue);
      expect(arcana['total'], 5); // INT+3 + PB+2
    });

    test('山丘矮人 5级生命领域牧师（链甲+盾牌）：HP 含山丘矮人+1/级，AC = 18', () {
      final c = Character(newDnd5eCharacter());
      final d = dnd5eData(c);
      d['level'] = 5;
      d['raceId'] = 'dwarf';
      d['subraceId'] = 'hill_dwarf'; // CON+2, WIS+1, +1HP/lv
      d['classId'] = 'cleric'; // d8
      d['subclassId'] = 'life';
      d['backgroundId'] = 'acolyte';
      d['baseAttributes'] = <String, Object?>{
        'str': 14,
        'dex': 10,
        'con': 14,
        'int': 8,
        'wis': 15,
        'cha': 12,
      };
      d['shieldEquipped'] = true;
      c.raw['armors'] = <Object?>[
        <String, Object?>{
          'name': '链甲',
          'category': '重甲',
          'baseAc': 16,
          'maxDex': 0,
          'equipped': true,
        },
      ];
      recalc(c);

      expect(c.attributes['con'], 16); // +3
      expect(c.attributes['wis'], 16); // +3
      expect(c.derivedStats['proficiencyBonus'], 3);
      expect(c.derivedStats['ac'], 18); // 16 + 2(盾)
      // Lv1: 8+3+1=12; Lv2-5: 4*(5+3+1)=36 -> total 48
      expect(c.derivedStats['maxHP'], 48);
    });

    test('野蛮人无甲防御 + 游荡者专精双倍熟练', () {
      final barb = Character(newDnd5eCharacter());
      dnd5eData(barb)
        ..['raceId'] = 'half_orc'
        ..['classId'] = 'barbarian'
        ..['baseAttributes'] = <String, Object?>{
          'str': 15,
          'dex': 14,
          'con': 15,
          'int': 8,
          'wis': 10,
          'cha': 10,
        };
      recalc(barb);
      // half_orc: STR+2=17, CON+1=16(+3), DEX=14(+2) -> Unarmored AC = 10+2+3=15
      expect(barb.derivedStats['ac'], 15);

      final rogue = Character(newDnd5eCharacter());
      dnd5eData(rogue)
        ..['raceId'] = 'halfling'
        ..['subraceId'] = 'lightfoot'
        ..['classId'] = 'rogue'
        ..['classSkillPicks'] = <String>['stealth', 'perception', 'acrobatics', 'investigation']
        ..['expertiseSkills'] = <String>['stealth']
        ..['baseAttributes'] = <String, Object?>{
          'str': 8,
          'dex': 14,
          'con': 12,
          'int': 13,
          'wis': 12,
          'cha': 10,
        };
      recalc(rogue);
      // DEX = 14 + 2 = 16 (+3), PB = +2, Expertise stealth = +3 + 2*2 = +7
      final stealth = asList(rogue.raw['skills'])
          .map(asMap)
          .firstWhere((s) => s['id'] == 'stealth');
      expect(stealth['expertise'], isTrue);
      expect(stealth['total'], 7);
    });
  });

  group('D&D 5e 生成器、normalize 幂等与 AI 落地', () {
    test('preset.generate(5, dnd5e) 产出 5 张不重名合法卡', () {
      final cards = preset.generate(
        5,
        preset.PresetOptions(ruleSystemId: RuleRegistry.dnd5e.id),
      );
      expect(cards.length, 5);
      final names = <String>{};
      for (final c in cards) {
        expect(c.ruleSystemId, 'dnd5e');
        expect(c.characterName, isNotEmpty);
        names.add(c.characterName);
        expect(jsNum(c.derivedStats['maxHP']), greaterThan(0));
        expect(jsNum(c.derivedStats['ac']), greaterThanOrEqualTo(10));
        final summary = preset.summaryOf(c);
        expect(summary['ruleSystemId'], 'dnd5e');
      }
      expect(names.length, 5);
    });

    test('随机出卡无字面量 null：姓名/玩家/性格背景六项与 5e 可选字段全部填满', () {
      for (var i = 0; i < 20; i++) {
        for (final c in generateDnd5e(5)) {
          expect(c.characterName, isNot('null'));
          expect(c.playerName, isNot('null'));
          for (final k in <String>[
            'description',
            'traits',
            'ideology',
            'significantPeople',
            'flaws',
            'backstory',
          ]) {
            expect((c.background[k] as String).trim(), isNotEmpty,
                reason: 'background.$k 不能为空');
            expect(c.background[k], isNot('null'));
          }
          expect(dnd5eData(c)['dragonAncestry'], isNot('null'));
          expect(dnd5eData(c)['fightingStyle'], isNot('null'));
          expect(dnd5eData(c)['attrMethod'], isNot('null'));
          final s = summaryOfDnd5e(c);
          expect(s['world'], isNot('null'));
          expect(s['look'], isNot('null'));
          expect(s['traits'], isNot('null'));
        }
      }

      final dragonFighter = generateOneDnd5e(
        forcedRaceId: 'dragonborn',
        forcedClassId: 'fighter',
      );
      expect(dnd5eData(dragonFighter)['dragonAncestry'], isNotEmpty);
      expect(dnd5eData(dragonFighter)['fightingStyle'], isNotEmpty);
      expect(generateOneDnd5e().characterName, isNot('null'));
    });

    test('buildDnd5eFromAi 对全 null/缺字段 JSON 不产字面量 null', () {
      final c = buildDnd5eFromAi(<String, Object?>{
        'name': null,
        'playerName': null,
        'gender': null,
        'alignment': null,
        'background': <String, Object?>{
          'description': null,
          'traits': null,
          'ideology': null,
          'significantPeople': null,
          'flaws': null,
          'backstory': null,
        },
      }, '');
      expect(c.characterName, isNot('null'));
      expect(c.characterName, isNotEmpty);
      for (final k in <String>[
        'description',
        'traits',
        'ideology',
        'significantPeople',
        'flaws',
        'backstory',
      ]) {
        expect((c.background[k] as String).trim(), isNotEmpty, reason: k);
      }
    });

    test('normalize 对 dnd5e 卡幂等且不污染 CoC 字段', () {
      final c = generateOneDnd5e();
      normalize(c);
      final snap1 = c.raw.toString();
      normalize(c);
      expect(c.raw.toString(), snap1);
      expect(c.raw.containsKey('eduProgress'), isFalse);
      expect(c.status['mental'], <Object?>['正常']);
    });

    test('buildDnd5eFromAi 对有效/脏 JSON 均能安全落地为合法 D&D 5e 卡', () {
      final good = buildDnd5eFromAi(
        <String, Object?>{
          'name': '凯尔·焰鳞',
          'raceId': 'dragonborn',
          'classId': 'paladin',
          'backgroundId': 'noble',
          'alignment': '守序善良',
          'attributes': <String, Object?>{
            'str': 15,
            'dex': 10,
            'con': 14,
            'int': 8,
            'wis': 12,
            'cha': 13,
          },
        },
        '红龙裔圣武士',
      );
      expect(good.ruleSystemId, 'dnd5e');
      expect(good.characterName, '凯尔·焰鳞');
      expect(dnd5eData(good)['raceId'], 'dragonborn');
      expect(dnd5eData(good)['classId'], 'paladin');
      expect(good.attributes['str'], 17); // 15 + 2

      final bad = buildDnd5eFromAi('not-a-map', '随便来一个');
      expect(bad.ruleSystemId, 'dnd5e');
      expect(bad.characterName, isNotEmpty);
      expect(jsNum(bad.derivedStats['maxHP']), greaterThan(0));
    });
  });

  group('D&D 5e 3.0.2 修正', () {
    test('3.0.2 属性上限可自选：购点费用覆盖到 20，默认上限为 20', () {
      expect(dnd5ePointBuyCost[16], 10);
      expect(dnd5ePointBuyCost[18], 12);
      expect(dnd5ePointBuyCost[20], 14);
      final c = Character(newDnd5eCharacter());
      expect(dnd5eAttrCapOf(c), 20);
      dnd5eData(c)['attrCap'] = 18;
      expect(dnd5eAttrCapOf(c), 18);
      expect(
        dnd5ePointBuySpent(<String, Object?>{
          'str': 20,
          'dex': 8,
          'con': 8,
          'int': 8,
          'wis': 8,
          'cha': 8,
        }),
        14,
      );
    });

    test('3.0.2 法术环位/戏法/可学法术数按职业等级表设限', () {
      final wiz1 = Character(newDnd5eCharacter());
      dnd5eData(wiz1)['classId'] = 'wizard';
      dnd5eData(wiz1)['level'] = 1;
      expect(dnd5eMaxSpellLevel(wiz1), 1);
      expect(dnd5eCantripLimit(wiz1), 3);
      expect(dnd5eSpellLimit(wiz1), 1);

      final wiz10 = Character(newDnd5eCharacter());
      dnd5eData(wiz10)['classId'] = 'wizard';
      dnd5eData(wiz10)['level'] = 10;
      expect(dnd5eMaxSpellLevel(wiz10), 5);
      expect(dnd5eCantripLimit(wiz10), 5);
      expect(dnd5eSpellLimit(wiz10), greaterThan(1));

      final pal1 = Character(newDnd5eCharacter());
      dnd5eData(pal1)['classId'] = 'paladin';
      dnd5eData(pal1)['level'] = 1;
      expect(dnd5eMaxSpellLevel(pal1), 0);
      expect(dnd5eHasFightingStyleAt(dnd5eClassById('paladin'), 1), isFalse);
      expect(dnd5eHasFightingStyleAt(dnd5eClassById('paladin'), 2), isTrue);
      expect(dnd5eHasFightingStyleAt(dnd5eClassById('fighter'), 1), isTrue);
    });

    test('3.0.2 武器/护甲/盾牌熟练项校验与武僧盾牌 AC', () {
      final wiz = Character(newDnd5eCharacter());
      dnd5eData(wiz)['classId'] = 'wizard';
      expect(dnd5eIsWeaponProficient(wiz, dnd5eWeaponByName('长剑')), isFalse);
      expect(dnd5eIsArmorCategoryProficient(wiz, '重甲'), isFalse);
      expect(dnd5eIsShieldProficient(wiz), isFalse);

      final monk = Character(newDnd5eCharacter());
      final md = dnd5eData(monk);
      md['classId'] = 'monk';
      md['baseAttributes'] = <String, Object?>{
        'str': 10,
        'dex': 16,
        'con': 12,
        'int': 10,
        'wis': 16,
        'cha': 10,
      };
      recalc(monk);
      expect(monk.derivedStats['ac'], 16);
      md['shieldEquipped'] = true;
      recalc(monk);
      expect(monk.derivedStats['ac'], 15);
    });
  });

  group('D&D 5e 3.0.3 修正', () {
    test('3.0.7 准备法术数量与施放次数分开', () {
      final c = Character(newDnd5eCharacter());
      final d = dnd5eData(c);
      d['classId'] = 'wizard';
      d['level'] = 10;
      recalcDnd5e(c);
      final limits = dnd5eSpellLevelLimits(c);
      expect(asMap(c.derivedStats['spellSlots'])['1'],4);
      expect(asMap(c.derivedStats['spellSlots'])['5'],2);
      expect(limits[1],dnd5eSpellLimit(c));
      expect(dnd5eSpellLevelLimit(c,5),dnd5eSpellLimit(c));

      final lvl5 = dnd5eSpells
          .where((s) => s.level == 5 && s.classes.contains('wizard'))
          .map((s) => s.id)
          .take(3)
          .toList();
      expect(lvl5.length, 3);
      d['spells'] = lvl5.take(2).toList();
      expect(dnd5eSpellSelectionValid(c), isTrue);
      d['spells'] = lvl5;
      expect(dnd5eSpellSelectionValid(c), isTrue);
      d['spells']=[...lvl5,lvl5.first];
      expect(dnd5eSpellSelectionValid(c),isFalse);
    });

    test('3.0.3 护甲/武器熟练项可自定义覆盖', () {
      final c = Character(newDnd5eCharacter());
      final d = dnd5eData(c);
      d['classId'] = 'wizard';
      expect(dnd5eIsArmorCategoryProficient(c, '重甲'), isFalse);
      expect(dnd5eIsWeaponCategoryProficient(c, '军用武器'), isFalse);
      asMap(d['armorProfOverrides'])['重甲'] = true;
      asMap(d['weaponProfOverrides'])['军用武器'] = true;
      expect(dnd5eIsArmorCategoryProficient(c, '重甲'), isTrue);
      expect(dnd5eIsWeaponCategoryProficient(c, '军用武器'), isTrue);
      asMap(d['armorProfOverrides'])['重甲'] = false;
      expect(dnd5eIsArmorCategoryProficient(c, '重甲'), isFalse);
    });

    test('3.0.3 自定义属性不受属性上限与购点限制', () {
      final c = Character(newDnd5eCharacter());
      final d = dnd5eData(c);
      d['attrMethod'] = 'custom';
      d['baseAttributes'] = <String, Object?>{
        'str': 30,
        'dex': 30,
        'con': 30,
        'int': 30,
        'wis': 30,
        'cha': 30,
      };
      expect(dnd5eIsCustomAttrs(c), isTrue);
      recalcDnd5e(c);
      expect(c.attributes['str'], 30);
      final item = dnd5eCheckList(c).firstWhere((it) => it.label == '六维属性配置有效');
      expect(item.ok, isTrue);
    });

    test('3.0.3 已解锁职业特性随等级显示（法师防护学派 6 级投射守御）', () {
      final c = Character(newDnd5eCharacter());
      final d = dnd5eData(c);
      d['classId'] = 'wizard';
      d['subclassId'] = 'abjuration';
      d['level'] = 5;
      recalcDnd5e(c);
      expect(dnd5eUnlockedFeatures(c).any((f) => f.name == '投射守御'), isFalse);
      d['level'] = 6;
      recalcDnd5e(c);
      final f = dnd5eUnlockedFeatures(c).firstWhere((f) => f.name == '投射守御');
      expect(f.level, 6);
    });
  });
}
