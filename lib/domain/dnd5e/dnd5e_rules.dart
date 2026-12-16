// ============================================================
// dnd5e_rules.dart — 龙与地下城 第五版（D&D 5e）核心规则引擎
//
// 纯 Dart，零 Flutter / 零 IO 依赖。
// 覆盖：属性调整值、熟练加值、27点购点校验、4d6取高3掷骰、
//       种族/职业/背景特性聚合、生命值/AC/先攻/察觉/豁免/18项技能/
//       武器命中与伤害/施法DC与法术位计算、normalize 与 recalc。
// ============================================================

import 'dart:math' as math;

import '../avatar.dart' as avatar;
import '../character.dart';
import '../js_compat.dart';
import 'dnd5e_data.dart';

class Dnd5e {
  static const String id = 'dnd5e';
  static const String name = '龙与地下城 第五版';
  static const String shortName = 'DND 5E';
  static const bool available = true;
  static const String description =
      '在剑与魔法的奇幻世界中扮演冒险者，选择种族、职业与背景，投掷 d20 决定命运。';
  static const String version = '5e';
  static const String rulebook = '龙与地下城 5E 玩家手册 (PHB)';
}

/// 属性调整值：floor((score - 10) / 2)
int dnd5eModifier(int score) => ((score - 10) / 2).floor();

/// 带正负号文本：+3 / +0 / -1
String dnd5eSigned(int v) => v >= 0 ? '+$v' : '$v';

/// 熟练加值（PHB p.15）：1-4级 +2，5-8级 +3，9-12级 +4，13-16级 +5，17-20级 +6
int dnd5eProficiencyBonus(int level) {
  final lv = level.clamp(1, 20);
  return 2 + ((lv - 1) ~/ 4);
}

/// 4d6 取高 3（返回 6 组明细与总分）
class Dnd5eRollGroup {
  const Dnd5eRollGroup({required this.dice, required this.total});
  final List<int> dice;
  final int total;

  Map<String, Object?> toMap() => <String, Object?>{
    'dice': dice,
    'total': total,
  };
}

List<Dnd5eRollGroup> dnd5eRoll4d6DropLowest([JsRng? rng]) {
  final r = rng ?? nowRng;
  final groups = <Dnd5eRollGroup>[];
  for (var i = 0; i < 6; i++) {
    final dice = <int>[
      for (var j = 0; j < 4; j++) (r() * 6).floor().clamp(0, 5) + 1,
    ];
    final sorted = List<int>.from(dice)..sort();
    final total = sorted[1] + sorted[2] + sorted[3];
    groups.add(Dnd5eRollGroup(dice: dice, total: total));
  }
  groups.sort((a, b) => b.total.compareTo(a.total));
  return groups;
}

/// 27 点购点消耗（仅当 6 项都在 8..15 时返回有效总消耗；超范围返回 null）
int? dnd5ePointBuySpent(Map<String, Object?> baseAttrs) {
  var spent = 0;
  for (final k in dnd5eAbilityKeys) {
    final v = jsParseInt(baseAttrs[k]) ?? 8;
    final c = dnd5ePointBuyCost[v];
    if (c == null) return null;
    spent += c;
  }
  return spent;
}

int dnd5ePointBuyBudgetOf(Character c) {
  final v = jsParseInt(dnd5eData(c)['pointBuyBudget']);
  return v != null && v > 0 ? v : dnd5ePointBuyBudget;
}

int dnd5eAttrCapOf(Character c) {
  final v = jsParseInt(dnd5eData(c)['attrCap']);
  return v != null && v >= 8 ? v : 20;
}

/// 「自定义所有属性」模式：六维数值不受 8..attrCap 与购点预算限制。
bool dnd5eIsCustomAttrs(Character c) =>
    jsStr(dnd5eData(c)['attrMethod']) == 'custom';

/// 全新空白 D&D 5e 角色卡
Map<String, Object?> newDnd5eCharacter() {
  final now = nowMillis();
  return <String, Object?>{
    'id': uid(),
    'userId': 'local',
    'ruleSystemId': Dnd5e.id,

    'characterName': '',
    'playerName': '',
    'avatar': '',
    'basicInfo': <String, Object?>{
      'age': '',
      'gender': '男',
      'genderCustom': '',
      'alignment': '中立善良',
      'level': 1,
      'raceId': '',
      'subraceId': '',
      'raceName': '',
      'classId': '',
      'subclassId': '',
      'className': '',
      'backgroundId': '',
      'backgroundName': '',
      'era': '剑与魔法',
      'residence': '',
      'birthplace': '',
      'occupationName': '',
    },
    'age': '',
    'occupationId': '',
    'occupationPicks': <String, Object?>{},

    // 最终生效六维（供通用查看器读取）
    'attributes': <String, Object?>{
      'str': 10,
      'dex': 10,
      'con': 10,
      'int': 10,
      'wis': 10,
      'cha': 10,
    },

    'dnd5e': <String, Object?>{
      'level': 1,
      'xp': 0,
      'raceId': '',
      'subraceId': '',
      'classId': '',
      'subclassId': '',
      'backgroundId': '',
      'alignment': '中立善良',
      'dragonAncestry': '',
      'fightingStyle': '',
      'raceBonusPicks': <String>[], // 灵活用 +1 属性（半精灵/变体人类）
      'raceSkillPicks': <String>[], // 种族自选技能（半精灵2/变体人类1）
      'raceCantrip': '', // 高等精灵赠送戏法
      'classSkillPicks': <String>[], // 职业自选技能
      'bgReplacementSkills': <String>[], // 背景技能与职业/种族撞车时的替代技能
      'expertiseSkills': <String>[], // 专精技能（如游荡者）
      'attrMethod': 'standard_array', // standard_array | point_buy | roll_4d6 | custom
      'attrCap': 20, // 玩家可选的属性上限（15/16/18/20）
      'pointBuyBudget': 27,
      'armorProfOverrides': <String, Object?>{},
      'weaponProfOverrides': <String, Object?>{},
      'baseAttributes': <String, Object?>{
        'str': 15,
        'dex': 14,
        'con': 13,
        'int': 12,
        'wis': 10,
        'cha': 8,
      },
      'rolledGroups': <Object?>[],
      'rolledAssign': <String, Object?>{},
      'asiBonuses': <String, Object?>{
        'str': 0,
        'dex': 0,
        'con': 0,
        'int': 0,
        'wis': 0,
        'cha': 0,
      },
      'cantrips': <String>[],
      'spells': <String>[],
      'shieldEquipped': false,
      'acBonus': 0,
      'currency': <String, Object?>{
        'cp': 0,
        'sp': 0,
        'ep': 0,
        'gp': 0,
        'pp': 0,
      },
    },

    'derivedStats': <String, Object?>{},
    'status': <String, Object?>{
      'currentHP': 0,
      'maxHP': 0,
      'tempHP': 0,
      'body': '正常',
      'mental': <Object?>['正常'],
      'dying': false,
      'unconscious': false,
      'inspiration': false,
      'deathSaveSuccess': 0,
      'deathSaveFail': 0,
    },
    'madness': <Object?>[],
    'skills': <Object?>[],
    'weapons': <Object?>[],
    'armors': <Object?>[],
    'vehicles': <Object?>[],
    'items': <Object?>[],
    'assets': <String, Object?>{
      'creditRating': 0,
      'cash': 0,
      'spendingLevel': 'GP',
      'assetsDescription': '',
      'assets': <Object?>[],
      'currency': 'GP',
    },
    'background': <String, Object?>{
      'description': '',
      'ideology': '', // 理想
      'significantPeople': '', // 牵绊
      'meaningfulPlaces': '',
      'treasuredPossessions': '',
      'traits': '', // 性格特征
      'wounds': '',
      'phobias': '', // 兼容老视图（DND 不用做疯狂）
      'flaws': '', // 缺陷
      'backstory': '', // 背景故事
    },
    'history': <Object?>[],
    'companions': <Object?>[],
    'shareVisibility': 'link',
    'shareId': '',
    'version': 'v1.0',
    'changeLog': <Object?>[
      <String, Object?>{'version': 'v1.0', 'note': '创建 D&D 5e 角色', 'at': now},
    ],
    'createdAt': now,
    'updatedAt': now,
  };
}

/// 便捷访问 `c.raw['dnd5e']`
Map<String, Object?> dnd5eData(Character c) {
  final raw = c.raw['dnd5e'];
  if (raw is Map<String, Object?>) return raw;
  if (raw is Map) {
    final m = Map<String, Object?>.from(raw);
    c.raw['dnd5e'] = m;
    return m;
  }
  final m = <String, Object?>{};
  c.raw['dnd5e'] = m;
  return m;
}

int dnd5eLevelOf(Character c) {
  final d = dnd5eData(c);
  final lv = jsParseInt(d['level']) ?? jsParseInt(c.basicInfo['level']) ?? 1;
  return lv.clamp(1, 20);
}

/// 当前等级按职业施法表能接触到的最高法术环数（0 表示还不会施法）
int dnd5eMaxSpellLevel(Character c) {
  final cls = dnd5eClassById(jsStr(dnd5eData(c)['classId']));
  final lv = dnd5eLevelOf(c);
  if (cls == null || cls.spellcastingAbility.isEmpty) return 0;
  if (cls.casterType == 'half' && lv < 2) return 0;
  if (cls.casterType == 'pact') return ((lv + 1) ~/ 2).clamp(1, 5);
  final eff = cls.casterType == 'full' ? lv : (lv / 2).ceil().clamp(1, 20);
  final row = dnd5eFullCasterSlots[eff] ?? const <int, int>{};
  var out = 0;
  for (final k in row.keys) {
    if (k > out) out = k;
  }
  return out;
}

/// 当前等级各职业允许的戏法数量（PHB 职业表）
int dnd5eCantripLimit(Character c) {
  final cls = dnd5eClassById(jsStr(dnd5eData(c)['classId']));
  final lv = dnd5eLevelOf(c);
  final id = cls?.id ?? '';
  if (id == 'sorcerer') return lv >= 10 ? 6 : (lv >= 4 ? 5 : 4);
  if (id == 'wizard' || id == 'cleric') return lv >= 10 ? 5 : (lv >= 4 ? 4 : 3);
  if (id == 'bard') return lv >= 4 ? 3 : 2;
  if (id == 'druid' || id == 'warlock') return lv >= 4 ? 3 : 2;
  return 0;
}

/// 当前等级各职业可准备/已知的法术数量上限
int dnd5eSpellLimit(Character c) {
  final cls = dnd5eClassById(jsStr(dnd5eData(c)['classId']));
  final lv = dnd5eLevelOf(c);
  if (cls == null || cls.spellcastingAbility.isEmpty) return 0;
  final id = cls.id;
  if (id == 'bard') {
    return const <int>[4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 15, 15, 16, 18, 19, 19, 20, 22, 22, 22][lv - 1];
  }
  if (id == 'sorcerer') {
    return const <int>[2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 12, 13, 13, 14, 14, 15, 15, 15, 15][lv - 1];
  }
  if (id == 'warlock') {
    return const <int>[2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15][lv - 1];
  }
  if (id == 'ranger') {
    if (lv < 2) return 0;
    return const <int>[0, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11][lv - 1];
  }
  final mod = dnd5eModifier(jsNum(c.attributes[cls.spellcastingAbility]));
  if (id == 'cleric' || id == 'druid' || id == 'wizard') {
    return math.max(1, mod + lv);
  }
  if (id == 'paladin') return lv < 2 ? 0 : math.max(1, mod + lv ~/ 2);
  return 0;
}

/// 各法术环位可学习/准备的数量上限 = 该等级该环位的法术位数量（如 10 级法师 5 环最多 2 个）。
Map<int, int> dnd5eSpellLevelLimits(Character c) {
  final raw = asMap(c.derivedStats['spellSlots']);
  if (raw.isNotEmpty) {
    return <int, int>{
      for (final e in raw.entries)
        if ((int.tryParse(e.key) ?? 0) > 0) int.parse(e.key): jsParseInt(e.value) ?? 0,
    };
  }
  final cls = dnd5eClassById(jsStr(dnd5eData(c)['classId']));
  final lv = dnd5eLevelOf(c);
  if (cls == null || cls.spellcastingAbility.isEmpty) return <int, int>{};
  if (cls.casterType == 'half' && lv < 2) return <int, int>{};
  Map<int, int> row;
  if (cls.casterType == 'pact') {
    row = <int, int>{((lv + 1) ~/ 2).clamp(1, 5): lv == 1 ? 1 : (lv <= 10 ? 2 : (lv <= 16 ? 3 : 4))};
  } else {
    final eff = cls.casterType == 'full' ? lv : (lv / 2).ceil().clamp(1, 20);
    row = dnd5eFullCasterSlots[eff] ?? const <int, int>{};
  }
  return row;
}

int dnd5eSpellLevelLimit(Character c, int level) =>
    dnd5eSpellLevelLimits(c)[level] ?? 0;

/// 当前已选法术在各环上的数量
Map<int, int> dnd5eSpellCountsByLevel(Character c) {
  final out = <int, int>{};
  for (final id in asList(dnd5eData(c)['spells']).map(jsStr)) {
    final sp = dnd5eSpellById(id);
    if (sp == null) continue;
    out[sp.level] = (out[sp.level] ?? 0) + 1;
  }
  return out;
}

/// 法术选择是否既有总数不超限，也逐环不超该环法术位数量。
bool dnd5eSpellSelectionValid(Character c) {
  final d = dnd5eData(c);
  if (asList(d['spells']).length > dnd5eSpellLimit(c)) return false;
  final counts = dnd5eSpellCountsByLevel(c);
  final limits = dnd5eSpellLevelLimits(c);
  for (final e in counts.entries) {
    if (e.value > (limits[e.key] ?? 0)) return false;
  }
  return true;
}

/// 种族 + 亚种 + 灵活选择的属性加值汇总
Map<String, int> dnd5eRacialBonuses(Character c) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  final out = <String, int>{for (final k in dnd5eAbilityKeys) k: 0};
  if (race != null) {
    race.abilityBonuses.forEach((k, v) {
      if (out.containsKey(k)) out[k] = out[k]! + v;
    });
  }
  if (sub != null) {
    sub.abilityBonuses.forEach((k, v) {
      if (out.containsKey(k)) out[k] = out[k]! + v;
    });
  }
  final flexLimit =
      (race?.flexibleBonusCount ?? 0) + (sub?.flexibleBonusCount ?? 0);
  if (flexLimit > 0) {
    final picks = asList(d['raceBonusPicks']).map(jsStr).toList();
    var count = 0;
    for (final k in picks) {
      if (count >= flexLimit) break;
      if (out.containsKey(k)) {
        out[k] = out[k]! + 1;
        count++;
      }
    }
  }
  return out;
}

/// 角色需要自选的灵活属性加值个数（半精灵=2，变体人类=2）
int dnd5eFlexAbilitySlots(Character c) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  return (race?.flexibleBonusCount ?? 0) + (sub?.flexibleBonusCount ?? 0);
}

/// 角色种族自选技能个数（半精灵=2，变体人类=1）
int dnd5eRaceSkillSlots(Character c) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  return (race?.extraSkillCount ?? 0) + (sub?.extraSkillCount ?? 0);
}

/// 收集某角色当前全部熟练技能 id 集合（含种族固定 + 种族自选 + 职业自选 + 背景 + 替代）
Set<String> dnd5eProficientSkills(Character c) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  final cls = dnd5eClassById(jsStr(d['classId']));
  final bg = dnd5eBackgroundById(jsStr(d['backgroundId']));

  final out = <String>{};
  if (race != null) out.addAll(race.skillProficiencies);
  if (sub != null) out.addAll(sub.skillProficiencies);

  final raceExtraLimit = dnd5eRaceSkillSlots(c);
  var racePicked = 0;
  for (final id in asList(d['raceSkillPicks']).map(jsStr)) {
    if (racePicked >= raceExtraLimit) break;
    if (dnd5eSkillById(id) != null && out.add(id)) racePicked++;
  }

  if (cls != null) {
    var clsPicked = 0;
    for (final id in asList(d['classSkillPicks']).map(jsStr)) {
      if (clsPicked >= cls.skillCount) break;
      final allowed = cls.anySkill || cls.skillChoices.contains(id);
      if (allowed && dnd5eSkillById(id) != null && out.add(id)) {
        clsPicked++;
      }
    }
  }

  if (bg != null) {
    var replacements = asList(d['bgReplacementSkills']).map(jsStr).toList();
    var repIdx = 0;
    for (final id in bg.skills) {
      if (out.add(id)) continue;
      // 与种族/职业撞车：按 PHB p.125 替换为玩家选择的其它任意技能
      while (repIdx < replacements.length) {
        final cand = replacements[repIdx++];
        if (dnd5eSkillById(cand) != null && out.add(cand)) break;
      }
    }
  }
  return out;
}

/// 返回背景技能中与现有熟练（种族/职业）冲突的技能列表
List<String> dnd5eBackgroundOverlaps(Character c) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  final bg = dnd5eBackgroundById(jsStr(d['backgroundId']));
  if (bg == null) return const <String>[];

  final preBg = <String>{
    if (race != null) ...race.skillProficiencies,
    if (sub != null) ...sub.skillProficiencies,
    ...asList(d['raceSkillPicks']).map(jsStr),
    ...asList(d['classSkillPicks']).map(jsStr),
  };
  return bg.skills.where(preBg.contains).toList();
}

/// 计算并更新 D&D 5e 角色的全部派生数值（幂等）
Character recalcDnd5e(Character c) {
  final d = dnd5eData(c);
  final lv = dnd5eLevelOf(c);
  d['level'] = lv;
  c.basicInfo['level'] = lv;
  c.raw['age'] = c.basicInfo['age'];

  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  final cls = dnd5eClassById(jsStr(d['classId']));
  final bg = dnd5eBackgroundById(jsStr(d['backgroundId']));

  // 同步常用展示名
  final raceLabel = race == null
      ? ''
      : (sub != null ? '${race.name}（${sub.name}）' : race.name);
  c.basicInfo['raceId'] = race?.id ?? '';
  c.basicInfo['subraceId'] = sub?.id ?? '';
  c.basicInfo['raceName'] = raceLabel;
  c.basicInfo['classId'] = cls?.id ?? '';
  c.basicInfo['subclassId'] = jsStr(d['subclassId']);
  c.basicInfo['className'] = cls?.name ?? '';
  c.basicInfo['backgroundId'] = bg?.id ?? '';
  c.basicInfo['backgroundName'] = bg?.name ?? '';
  c.basicInfo['occupationName'] = cls?.name ?? '';
  c.basicInfo['alignment'] = jsStr(d['alignment']).isEmpty
      ? '中立善良'
      : jsStr(d['alignment']);
  c.raw['occupationId'] = cls?.id ?? '';

  // 1) 六维最终值 = 基础值 + 种族加值 + ASI
  final base = asMap(d['baseAttributes']);
  final asi = asMap(d['asiBonuses']);
  final racial = dnd5eRacialBonuses(c);
  final eff = <String, int>{};
  final mods = <String, int>{};
  for (final k in dnd5eAbilityKeys) {
    final bVal = jsParseInt(base[k]) ?? jsParseInt(c.attributes[k]) ?? 10;
    final aVal = jsParseInt(asi[k]) ?? 0;
    final rawTotal = bVal + (racial[k] ?? 0) + aVal;
    final total = dnd5eIsCustomAttrs(c) ? math.max(1, rawTotal) : rawTotal.clamp(1, 30);
    eff[k] = total;
    mods[k] = dnd5eModifier(total);
    c.attributes[k] = total;
  }

  // 2) 熟练加值与速度、黑暗视觉
  final pb = dnd5eProficiencyBonus(lv);
  final speed = sub?.speedOverride ?? race?.speed ?? 30;
  final darkvision = sub?.darkvisionOverride ?? race?.darkvision ?? 0;

  // 3) 生命值上限
  final hitDie = cls?.hitDie ?? 8;
  final conMod = mods['con']!;
  var hpPerLvBonus = sub?.hpPerLevelBonus ?? 0;
  if (cls != null) {
    final scId = jsStr(d['subclassId']);
    for (final sc in cls.subclasses) {
      if (sc.id == scId) hpPerLvBonus += sc.hpPerLevelBonus;
    }
  }
  final lv1Hp = math.max(1, hitDie + conMod + hpPerLvBonus);
  final avgGain = (hitDie ~/ 2) + 1;
  final higherHp = lv > 1
      ? (lv - 1) * math.max(1, avgGain + conMod + hpPerLvBonus)
      : 0;
  final maxHp = math.max(1, lv1Hp + higherHp);

  // 4) 护甲等级 AC
  final dexMod = mods['dex']!;
  final wisMod = mods['wis']!;
  final shieldEquipped = jsTruthy(d['shieldEquipped']);
  final acBonus = jsParseInt(d['acBonus']) ?? 0;

  Map<String, Object?>? equippedArmor;
  for (final aRaw in asList(c.raw['armors'])) {
    final a = asMap(aRaw);
    if (a['equipped'] != false) {
      equippedArmor = a;
      break;
    }
  }

  int ac;
  if (equippedArmor != null) {
    final baseAc = jsParseInt(equippedArmor['baseAc']) ??
        jsParseInt(equippedArmor['armor']) ??
        11;
    final maxDex = jsParseInt(equippedArmor['maxDex']) ?? -1;
    final appliedDex = maxDex < 0 ? dexMod : (maxDex == 0 ? 0 : math.min(dexMod, maxDex));
    ac = baseAc + appliedDex;
    if (dnd5eHasFightingStyleAt(cls, lv) && jsStr(d['fightingStyle']).startsWith('防御')) ac += 1;
  } else if (cls?.unarmoredType == 'barbarian') {
    ac = 10 + dexMod + conMod;
  } else if (cls?.unarmoredType == 'monk') {
    ac = 10 + dexMod + wisMod;
  } else if (cls?.id == 'sorcerer' && jsStr(d['subclassId']) == 'draconic') {
    ac = 13 + dexMod;
  } else {
    ac = 10 + dexMod;
  }
  if (shieldEquipped) ac += 2;
  ac += acBonus;

  // 5) 豁免检定
  final saveProf = cls?.savingThrows.toSet() ?? <String>{};
  final saves = <String, int>{
    for (final k in dnd5eAbilityKeys)
      k: mods[k]! + (saveProf.contains(k) ? pb : 0),
  };

  // 6) 18 项技能实例重建
  final profSkills = dnd5eProficientSkills(c);
  final expLimit = cls?.expertiseCount ?? 0;
  final expertise = asList(d['expertiseSkills'])
      .map(jsStr)
      .where(profSkills.contains)
      .take(expLimit)
      .toSet();
  final skillRows = <Object?>[];
  var perceptionMod = mods['wis']!;
  for (final sk in dnd5eSkills) {
    final isProf = profSkills.contains(sk.id);
    final isExp = expertise.contains(sk.id);
    final mod = mods[sk.ability]! + (isProf ? pb : 0) + (isExp ? pb : 0);
    if (sk.id == 'perception') perceptionMod = mod;
    skillRows.add(<String, Object?>{
      'key': sk.id,
      'id': sk.id,
      'name': sk.name,
      'ability': sk.ability,
      'proficient': isProf,
      'expertise': isExp,
      'total': mod,
    });
  }
  c.raw['skills'] = skillRows;

  // 7) 施法属性 / 法术豁免 DC / 法术攻击加值 / 法术位
  var spellDc = 0;
  var spellAtk = 0;
  var spellSlots = <String, int>{};
  if (cls != null && cls.spellcastingAbility.isNotEmpty) {
    final scMod = mods[cls.spellcastingAbility] ?? 0;
    final canCastNow = cls.casterType != 'half' || lv >= 2;
    if (canCastNow) {
      spellDc = 8 + pb + scMod;
      spellAtk = pb + scMod;
      if (cls.casterType == 'full') {
        final row = dnd5eFullCasterSlots[lv] ?? const <int, int>{};
        spellSlots = <String, int>{
          for (final e in row.entries) '${e.key}': e.value,
        };
      } else if (cls.casterType == 'half') {
        final effLv = (lv / 2).ceil().clamp(1, 20);
        final row = dnd5eFullCasterSlots[effLv] ?? const <int, int>{};
        spellSlots = <String, int>{
          for (final e in row.entries) '${e.key}': e.value,
        };
      } else if (cls.casterType == 'pact') {
        final count = lv == 1 ? 1 : (lv <= 10 ? 2 : (lv <= 16 ? 3 : 4));
        final slotLv = ((lv + 1) ~/ 2).clamp(1, 5);
        spellSlots = <String, int>{'$slotLv': count};
      }
    }
  }

  // 8) 刷新武器命中与伤害加值
  final weapons = asList(c.raw['weapons']);
  for (var i = 0; i < weapons.length; i++) {
    final w = asMap(weapons[i]);
    final def = dnd5eWeaponByName(jsStr(w['name']));
    final finesse = w['finesse'] == true || (def?.finesse ?? false);
    final ranged = w['ranged'] == true || (def?.ranged ?? false);
    final atkMod = ranged
        ? mods['dex']!
        : (finesse ? math.max(mods['str']!, mods['dex']!) : mods['str']!);
    final prof = _isWeaponProficient(w, def, race, sub, cls, asMap(d['weaponProfOverrides']));
    var atkBonus = atkMod + (prof ? pb : 0);
    var dmgBonus = atkMod;
    final fs = dnd5eHasFightingStyleAt(cls, lv) ? jsStr(d['fightingStyle']) : '';
    if (ranged && fs.startsWith('箭术')) atkBonus += 2;
    if (!ranged && fs.startsWith('决斗') && !jsStr(w['properties']).contains('双手')) {
      dmgBonus += 2;
    }
    w['attackBonus'] = dnd5eSigned(atkBonus);
    w['damageBonus'] = dmgBonus == 0 ? '' : dnd5eSigned(dmgBonus);
    w['proficient'] = prof;
    weapons[i] = w;
  }

  // 9) 汇总语言与特性
  final langs = <String>{
    if (race != null) ...race.languages,
    if (bg != null) ...List<String>.generate(bg.extraLanguages, (i) => '自选语言${i + 1}'),
    if (race != null && race.extraLanguageCount > 0 || (sub?.extraLanguageCount ?? 0) > 0)
      '额外语言',
  };

  // 10) 写入 derivedStats 与 status
  c.raw['derivedStats'] = <String, Object?>{
    'maxHP': maxHp,
    'ac': ac,
    'initiative': dexMod,
    'speed': speed,
    'darkvision': darkvision,
    'proficiencyBonus': pb,
    'passivePerception': 10 + perceptionMod,
    'hitDie': 'd$hitDie',
    'hitDice': '${lv}d$hitDie',
    'modifiers': mods,
    'savingThrows': saves,
    'saveProficiencies': saveProf.toList(),
    'spellSaveDC': spellDc,
    'spellAttackBonus': spellAtk,
    'spellSlots': spellSlots,
    'languages': langs.toList(),
  };

  final st = c.status;
  st['maxHP'] = maxHp;
  if (!jsTruthy(st['_inited'])) {
    st['currentHP'] = maxHp;
    st['tempHP'] = 0;
    st['_inited'] = true;
  } else {
    final cur = jsParseInt(st['currentHP']) ?? maxHp;
    st['currentHP'] = cur.clamp(0, maxHp);
  }
  if (st['body'] == null || jsStr(st['body']).isEmpty) st['body'] = '正常';
  if (st['mental'] is! List || asList(st['mental']).isEmpty) {
    st['mental'] = <Object?>['正常'];
  }

  return c;
}

bool _isWeaponProficient(
  Map<String, Object?> w,
  Dnd5eWeaponDef? def,
  Dnd5eRaceDef? race,
  Dnd5eSubraceDef? sub,
  Dnd5eClassDef? cls,
  Map<String, Object?> weaponOverrides,
) {
  if (cls == null) return true;
  final name = jsStr(w['name']);
  final cat = jsStr(w['category']);
  final isMartial = def?.martial ?? cat.contains('军用');
  final catKey = isMartial ? '军用武器' : '简易武器';
  final catOverride = weaponOverrides[catKey];
  if (catOverride != null) {
    if (jsTruthy(catOverride)) return true;
  } else if (cls.weaponProficiencies.contains(catKey)) {
    return true;
  }
  if (cls.weaponProficiencies.contains(name)) return true;
  if (race != null && race.weaponProficiencies.contains(name)) return true;
  if (sub != null && sub.weaponProficiencies.contains(name)) return true;
  return false;
}

bool dnd5eIsWeaponCategoryProficient(Character c, String category) {
  final ov = asMap(dnd5eData(c)['weaponProfOverrides']);
  if (ov.containsKey(category)) return jsTruthy(ov[category]);
  final cls = dnd5eClassById(jsStr(dnd5eData(c)['classId']));
  if (cls == null) return true;
  return cls.weaponProficiencies.contains(category);
}

/// 显示并校验「当前等级已解锁」的职业/子职特性（含升阶获得的特性）。
List<Dnd5eTraitDef> dnd5eUnlockedFeatures(Character c) {
  final d = dnd5eData(c);
  final cls = dnd5eClassById(jsStr(d['classId']));
  if (cls == null) return const <Dnd5eTraitDef>[];
  final lv = dnd5eLevelOf(c);
  final out = <Dnd5eTraitDef>[];
  final seen = <String>{};
  void add(Dnd5eTraitDef f) {
    if (f.level <= lv && seen.add('${f.level}|${f.name}')) out.add(f);
  }

  for (final f in cls.features) {
    add(f);
  }
  for (final f in dnd5eClassFeatureTable[cls.id] ?? const <Dnd5eTraitDef>[]) {
    add(f);
  }
  final subId = jsStr(d['subclassId']);
  Dnd5eSubclassDef? sub;
  for (final sc in cls.subclasses) {
    if (sc.id == subId) sub = sc;
  }
  if (sub != null && lv >= cls.subclassLevel) {
    add(Dnd5eTraitDef('${sub.name}（子职）', sub.summary, level: cls.subclassLevel));
    for (final f
        in dnd5eSubclassFeatureTable['${cls.id}:${sub.id}'] ?? const <Dnd5eTraitDef>[]) {
      add(f);
    }
  }
  out.sort((a, b) => a.level.compareTo(b.level));
  return out;
}

bool dnd5eHasFightingStyleAt(Dnd5eClassDef? cls, int level) {
  if (cls == null || !cls.hasFightingStyle) return false;
  return level >= (cls.id == 'fighter' ? 1 : 2);
}

bool dnd5eIsWeaponProficient(Character c, Dnd5eWeaponDef? def) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  final cls = dnd5eClassById(jsStr(d['classId']));
  final probe = <String, Object?>{
    'name': def?.name ?? '',
    'category': def?.category ?? '',
  };
  return _isWeaponProficient(probe, def, race, sub, cls, asMap(d['weaponProfOverrides']));
}

bool dnd5eIsArmorProficient(Character c, Dnd5eArmorDef? def) {
  if (def == null) return false;
  return dnd5eIsArmorCategoryProficient(c, def.category);
}

bool dnd5eIsArmorCategoryProficient(Character c, String category) {
  final ov = asMap(dnd5eData(c)['armorProfOverrides']);
  if (ov.containsKey(category)) return jsTruthy(ov[category]);
  final cls = dnd5eClassById(jsStr(dnd5eData(c)['classId']));
  if (cls == null) return true;
  return cls.armorProficiencies.contains(category);
}

bool dnd5eIsShieldProficient(Character c) =>
    dnd5eIsArmorCategoryProficient(c, '盾牌');

/// 幂等归一化 D&D 5e 角色卡（不跑 CoC7 的疯狂/教育迁移）
Character normalizeDnd5e(Character c) {
  final base = newDnd5eCharacter();
  base.forEach((k, v) {
    if (c.raw[k] == null) c.raw[k] = v;
  });
  c.raw['ruleSystemId'] = Dnd5e.id;

  final baseDnd = asMap(base['dnd5e']);
  final curDnd = dnd5eData(c);
  baseDnd.forEach((k, v) {
    if (curDnd[k] == null) curDnd[k] = v;
  });

  for (final k in <String>['basicInfo', 'attributes', 'status', 'assets', 'background']) {
    final bm = asMap(base[k]);
    final cm = asMap(c.raw[k]);
    bm.forEach((bk, bv) {
      if (cm[bk] == null) cm[bk] = bv;
    });
    c.raw[k] = cm;
  }
  for (final k in <String>['skills', 'weapons', 'armors', 'vehicles', 'items', 'history', 'companions', 'changeLog']) {
    if (c.raw[k] is! List) c.raw[k] = <Object?>[];
  }
  final st = c.status;
  if (st['mental'] is! List || asList(st['mental']).isEmpty) {
    st['mental'] = <Object?>['正常'];
  }
  if (st['body'] == null || jsStr(st['body']).isEmpty) {
    st['body'] = '正常';
  }
  st['dying'] = jsTruthy(st['dying']);
  st['unconscious'] = jsTruthy(st['unconscious']);

  recalcDnd5e(c);
  if (jsStr(c.raw['avatar']).isEmpty && c.characterName.isNotEmpty) {
    avatar.ensure(c.raw);
  }
  return c;
}

/// 一键填充职业 + 背景的初始推荐装备与推荐法术
void applyDnd5eStarterKit(Character c) {
  final d = dnd5eData(c);
  final cls = dnd5eClassById(jsStr(d['classId']));
  final bg = dnd5eBackgroundById(jsStr(d['backgroundId']));

  if (cls != null) {
    final weapons = <Object?>[];
    for (final wName in cls.starterWeapons) {
      final def = dnd5eWeaponByName(wName);
      if (def != null) {
        weapons.add(<String, Object?>{
          'name': def.name,
          'category': def.category,
          'damage': def.damage,
          'properties': def.properties,
          'finesse': def.finesse,
          'ranged': def.ranged,
        });
      }
    }
    c.raw['weapons'] = weapons;

    final armors = <Object?>[];
    if (cls.starterArmor.isNotEmpty) {
      final aDef = dnd5eArmorByName(cls.starterArmor);
      if (aDef != null) {
        armors.add(<String, Object?>{
          'name': aDef.name,
          'category': aDef.category,
          'baseAc': aDef.baseAc,
          'maxDex': aDef.maxDex,
          'strReq': aDef.strReq,
          'stealthDisadv': aDef.stealthDisadv,
          'equipped': true,
        });
      }
    }
    c.raw['armors'] = armors;
    d['shieldEquipped'] = cls.starterShield;

    // 默认法术（按等级/职业施法表限定环数与数量）
    if (cls.spellcastingAbility.isNotEmpty) {
      final cantrips = dnd5eSpells
          .where((s) => s.level == 0 && s.classes.contains(cls.id))
          .take(dnd5eCantripLimit(c))
          .map((s) => s.id)
          .toList();
      final maxLv = dnd5eMaxSpellLevel(c);
      final levelLimits = dnd5eSpellLevelLimits(c);
      var remaining = dnd5eSpellLimit(c);
      final allowed = <String>[];
      for (var sl = 1; sl <= maxLv && remaining > 0; sl++) {
        final cap = math.min(levelLimits[sl] ?? 0, remaining);
        if (cap <= 0) continue;
        final picks = dnd5eSpells
            .where((s) => s.level == sl && s.classes.contains(cls.id))
            .take(cap)
            .map((s) => s.id)
            .toList();
        allowed.addAll(picks);
        remaining -= picks.length;
      }
      d['cantrips'] = cantrips;
      d['spells'] = allowed;
    }
  }

  final items = <Object?>[];
  if (cls != null) {
    for (final pack in dnd5ePacks) {
      if (pack.name == cls.starterPack) {
        for (final it in pack.items) {
          items.add(<String, Object?>{'name': it, 'quantity': 1, 'description': cls.starterPack});
        }
        break;
      }
    }
  }
  if (bg != null) {
    for (final it in bg.gear) {
      items.add(<String, Object?>{'name': it, 'quantity': 1, 'description': '${bg.name}背景'});
    }
  }
  c.raw['items'] = items;

  final gp = (bg?.gold ?? 0) + (cls?.starterGold ?? 10);
  d['currency'] = <String, Object?>{
    'cp': 0,
    'sp': 0,
    'ep': 0,
    'gp': gp,
    'pp': 0,
  };
  recalcDnd5e(c);
}

/// D&D 5e 完整性检查项（供概要页「完成度检查」显示与跳转）
class Dnd5eCheckItem {
  const Dnd5eCheckItem({
    required this.label,
    required this.ok,
    required this.stepId,
    this.detail = '',
  });

  final String label;
  final bool ok;
  final String stepId;
  final String detail;
}

List<Dnd5eCheckItem> dnd5eCheckList(Character c) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  final sub = dnd5eSubraceById(race, jsStr(d['subraceId']));
  final cls = dnd5eClassById(jsStr(d['classId']));
  final bg = dnd5eBackgroundById(jsStr(d['backgroundId']));

  final clsPicks = asList(d['classSkillPicks']).map(jsStr).toList();
  final clsNeed = cls?.skillCount ?? 0;

  final flexNeed = dnd5eFlexAbilitySlots(c);
  final flexPicks = asList(d['raceBonusPicks']).map(jsStr).toList();
  final raceSkillNeed = dnd5eRaceSkillSlots(c);
  final raceSkillPicks = asList(d['raceSkillPicks']).map(jsStr).toList();

  final baseAttrs = asMap(d['baseAttributes']);
  var attrsOk = true;
  final attrCap = dnd5eAttrCapOf(c);
  if (!dnd5eIsCustomAttrs(c)) {
    for (final k in dnd5eAbilityKeys) {
      final v = jsParseInt(baseAttrs[k]) ?? 0;
      if (v < 8 || v > attrCap) {
        attrsOk = false;
        break;
      }
    }
    if (jsStr(d['attrMethod']) == 'point_buy') {
      final spent = dnd5ePointBuySpent(baseAttrs);
      if (spent == null || spent > dnd5ePointBuyBudgetOf(c)) attrsOk = false;
    }
  }

  return <Dnd5eCheckItem>[
    Dnd5eCheckItem(
      label: '角色姓名与玩家名称已填写',
      ok: c.characterName.trim().isNotEmpty && c.playerName.trim().isNotEmpty,
      stepId: 'basics',
      detail: '请填写角色姓名与玩家名称',
    ),
    Dnd5eCheckItem(
      label: '已选择种族${race != null && race.subraces.isNotEmpty ? '与亚种' : ''}',
      ok: race != null &&
          (race.subraces.isEmpty || sub != null) &&
          flexPicks.length >= flexNeed &&
          raceSkillPicks.length >= raceSkillNeed,
      stepId: 'race',
      detail: race == null ? '尚未选择种族' : '请补全亚种或种族自选加值/技能',
    ),
    Dnd5eCheckItem(
      label: '已选择职业与职业技能',
      ok: cls != null && clsPicks.length >= clsNeed,
      stepId: 'class',
      detail: cls == null
          ? '尚未选择职业'
          : '职业技能需选 $clsNeed 项（已选 ${clsPicks.length} 项）',
    ),
    Dnd5eCheckItem(
      label: '六维属性配置有效',
      ok: attrsOk,
      stepId: 'attrs',
      detail: '请检查属性范围或购点预算',
    ),
    Dnd5eCheckItem(
      label: '已选择角色背景',
      ok: bg != null,
      stepId: 'background',
      detail: '尚未选择角色背景',
    ),
    Dnd5eCheckItem(
      label: '已配置武器装备',
      ok: asList(c.raw['weapons']).isNotEmpty,
      stepId: 'combat',
      detail: '未添加武器（可点击「一键领取初始装备」）',
    ),
    Dnd5eCheckItem(
      label: '法术选择符合各环法术位上限',
      ok: dnd5eSpellSelectionValid(c),
      stepId: 'combat',
      detail: '所选法术数量或各环数量超出当前等级允许的上限',
    ),
    Dnd5eCheckItem(
      label: '武器与护甲符合职业熟练',
      ok: asList(c.raw['weapons']).every((w) {
            final wm = asMap(w);
            return dnd5eIsWeaponProficient(c, dnd5eWeaponByName(jsStr(wm['name'])));
          }) &&
          asList(c.raw['armors']).every((a) {
            final am = asMap(a);
            return dnd5eIsArmorCategoryProficient(c, jsStr(am['category']));
          }),
      stepId: 'combat',
      detail: '存在当前职业没有熟练项的武器或护甲',
    ),
    Dnd5eCheckItem(
      label: '已准备冒险物品',
      ok: asList(c.raw['items']).isNotEmpty,
      stepId: 'gear',
      detail: '背包还是空的（可一键添加探索套组）',
    ),
  ];
}
