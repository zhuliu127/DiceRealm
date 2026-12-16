// ============================================================
// dnd5e_gen.dart — D&D 5e 随机角色卡生成器与摘要构造器
//
// 纯 Dart，零 Flutter / 零 IO 依赖。
// 为「一键出卡（5 张随机卡）」与「AI 车卡」提供统一的规则落地引擎。
// ============================================================

import 'dart:math' as math;

import '../avatar.dart' as avatar;
import '../character.dart';
import '../js_compat.dart';
import 'dnd5e_data.dart';
import 'dnd5e_rules.dart';

int _rnd(int max, JsRng rng) {
  if (max <= 0) return 0;
  final v = rng();
  final clamped = v.isFinite ? (v < 0 ? 0.0 : (v >= 1 ? 0.999999 : v)) : 0.0;
  return (clamped * max).floor();
}

T _pick<T>(List<T> list, JsRng rng) => list[_rnd(list.length, rng)];

/// 可选文本字段专用：null 不能被 jsStr 变成字面量 'null'。
/// （`jsStr(null)` 是 JS `String(null)` 的忠实替身，不能改；这里只负责
///  把随机生成/AI profile 里「没填」的字段还原成空串。）
String _dnd5eText(Object? v) {
  if (v == null) return '';
  final s = jsStr(v).trim();
  return s == 'null' ? '' : s;
}

/// 生成 1 张完整、100% 符合 PHB 规则的 D&D 5e 角色卡
Character generateOneDnd5e({
  int level = 1,
  String? flavorId,
  String? attrMethod,
  int? attrCap,
  Map<String, Object?>? profile,
  JsRng? rng,
  String? forcedRaceId,
  String? forcedClassId,
}) {
  final r = rng ?? nowRng;
  final c = Character(newDnd5eCharacter());
  final d = dnd5eData(c);

  final lv = (jsParseInt(profile?['level']) ?? level).clamp(1, 20);
  d['level'] = lv;
  c.basicInfo['level'] = lv;

  // 1) 种族与亚种
  Dnd5eRaceDef race = dnd5eRaceById(forcedRaceId ?? _dnd5eText(profile?['raceId'])) ??
      _pick(dnd5eRaces, r);
  Dnd5eSubraceDef? sub;
  if (race.subraces.isNotEmpty) {
    sub = dnd5eSubraceById(race, _dnd5eText(profile?['subraceId'])) ??
        _pick(race.subraces, r);
  }
  d['raceId'] = race.id;
  d['subraceId'] = sub?.id ?? '';
  if (race.hasDragonAncestry) {
    final anc = _dnd5eText(profile?['dragonAncestry']);
    d['dragonAncestry'] =
        anc.isNotEmpty ? anc : _pick(dnd5eDragonAncestries, r);
  }

  // 2) 职业与子职
  Dnd5eClassDef cls = dnd5eClassById(forcedClassId ?? _dnd5eText(profile?['classId'])) ??
      _pick(dnd5eClasses, r);
  d['classId'] = cls.id;
  if (cls.subclasses.isNotEmpty && lv >= cls.subclassLevel) {
    final scId = _dnd5eText(profile?['subclassId']);
    final found = cls.subclasses.where((s) => s.id == scId).toList();
    d['subclassId'] =
        found.isNotEmpty ? found.first.id : _pick(cls.subclasses, r).id;
  } else if (cls.subclasses.isNotEmpty && cls.subclassLevel == 1) {
    d['subclassId'] = _pick(cls.subclasses, r).id;
  }
  if (dnd5eHasFightingStyleAt(cls, lv) && cls.fightingStyleChoices.isNotEmpty) {
    final fs = _dnd5eText(profile?['fightingStyle']);
    d['fightingStyle'] =
        fs.isNotEmpty ? fs : _pick(cls.fightingStyleChoices, r);
  }

  // 3) 灵活种族加值（半精灵/变体人类）优先补职业主属性
  final flexSlots = dnd5eFlexAbilitySlots(c);
  if (flexSlots > 0) {
    final cands = cls.recommendedOrder
        .where((k) => !(race.abilityBonuses.containsKey(k)))
        .take(flexSlots)
        .toList();
    d['raceBonusPicks'] = cands;
  }

  // 4) 属性分配：按职业主属性优先级分配 4d6取高3 或 标准数列
  final method = attrMethod ?? _dnd5eText(profile?['attrMethod']);
  final useMethod = method.isNotEmpty ? method : 'standard_array';
  d['attrMethod'] = useMethod;
  if (attrCap != null) d['attrCap'] = attrCap.clamp(8, 20);

  final List<int> pool;
  if (useMethod == 'roll_4d6') {
    final groups = dnd5eRoll4d6DropLowest(r);
    d['rolledGroups'] = groups.map((g) => g.toMap()).toList();
    pool = groups.map((g) => g.total).toList();
  } else {
    pool = List<int>.from(dnd5eStandardArray);
  }
  pool.sort((a, b) => b.compareTo(a));

  final baseAttrs = <String, Object?>{};
  final aiAttrs = profile?['attributes'];
  if (aiAttrs is Map && _validAiDndAttrs(aiAttrs)) {
    for (final k in dnd5eAbilityKeys) {
      baseAttrs[k] = (jsParseInt(aiAttrs[k]) ?? 10).clamp(6, 18);
    }
  } else {
    for (var i = 0; i < cls.recommendedOrder.length; i++) {
      baseAttrs[cls.recommendedOrder[i]] = pool[i];
    }
  }
  d['baseAttributes'] = baseAttrs;

  // 若等级 >= 4，按职业优先级补足 ASI（简化：每 4 级 +2 到主属性，至多 20）
  final asiCount = _asiCountFor(cls.id, lv);
  final asi = <String, int>{for (final k in dnd5eAbilityKeys) k: 0};
  final racial = dnd5eRacialBonuses(c);
  for (var i = 0; i < asiCount; i++) {
    var budget = 2;
    for (final k in cls.recommendedOrder) {
      if (budget <= 0) break;
      final cur = (jsParseInt(baseAttrs[k]) ?? 10) + (racial[k] ?? 0) + asi[k]!;
      if (cur < 20) {
        final add = math.min(budget, 20 - cur);
        asi[k] = asi[k]! + add;
        budget -= add;
      }
    }
  }
  d['asiBonuses'] = asi;

  // 5) 背景
  final Dnd5eBackgroundDef bg = dnd5eBackgroundById(_dnd5eText(profile?['backgroundId'])) ??
      _pick(dnd5eBackgrounds, r);
  d['backgroundId'] = bg.id;

  // 6) 技能选择（避开碰撞）
  final taken = <String>{
    ...race.skillProficiencies,
    if (sub != null) ...sub.skillProficiencies,
  };
  final raceExtra = dnd5eRaceSkillSlots(c);
  final racePicks = <String>[];
  for (final sk in dnd5eSkills) {
    if (racePicks.length >= raceExtra) break;
    if (!taken.contains(sk.id) && !cls.skillChoices.contains(sk.id)) {
      racePicks.add(sk.id);
      taken.add(sk.id);
    }
  }
  for (final sk in dnd5eSkills) {
    if (racePicks.length >= raceExtra) break;
    if (taken.add(sk.id)) racePicks.add(sk.id);
  }
  d['raceSkillPicks'] = racePicks;

  final clsPool = cls.anySkill
      ? dnd5eSkills.map((s) => s.id).toList()
      : List<String>.from(cls.skillChoices);
  // 优先挑不与背景撞车的技能
  final clsPreferred =
      clsPool.where((id) => !bg.skills.contains(id) && !taken.contains(id)).toList();
  final clsFallback = clsPool.where((id) => !taken.contains(id)).toList();
  final clsPicks = <String>[];
  while (clsPicks.length < cls.skillCount && clsPreferred.isNotEmpty) {
    final idx = _rnd(clsPreferred.length, r);
    final chosen = clsPreferred.removeAt(idx);
    clsPicks.add(chosen);
    taken.add(chosen);
  }
  while (clsPicks.length < cls.skillCount && clsFallback.isNotEmpty) {
    final idx = _rnd(clsFallback.length, r);
    final chosen = clsFallback.removeAt(idx);
    if (taken.add(chosen)) clsPicks.add(chosen);
  }
  d['classSkillPicks'] = clsPicks;

  // 解决背景技能碰撞
  final overlaps = bg.skills.where(taken.contains).toList();
  if (overlaps.isNotEmpty) {
    final reps = <String>[];
    for (final _ in overlaps) {
      for (final sk in dnd5eSkills) {
        if (taken.add(sk.id)) {
          reps.add(sk.id);
          break;
        }
      }
    }
    d['bgReplacementSkills'] = reps;
  }

  // 游荡者专精（选最常用的潜行/察觉/巧手等）
  if (cls.expertiseCount > 0) {
    final prof = dnd5eProficientSkills(c).toList();
    d['expertiseSkills'] = prof.take(cls.expertiseCount).toList();
  }

  // 高等精灵戏法
  if (sub?.bonusCantrip == true) {
    final wizardCantrips = dnd5eSpells
        .where((s) => s.level == 0 && s.classes.contains('wizard'))
        .toList();
    if (wizardCantrips.isNotEmpty) {
      d['raceCantrip'] = _pick(wizardCantrips, r).id;
    }
  }

  // 7) 基本信息与性格背景
  final rawName = _dnd5eText(profile?['name']);
  c.raw['characterName'] = rawName.isNotEmpty ? rawName : _pick(dnd5eFantasyNames, r);
  final playerName = _dnd5eText(profile?['playerName']);
  c.raw['playerName'] = playerName.isNotEmpty ? playerName : '冒险者';

  final g = _dnd5eText(profile?['gender']);
  c.basicInfo['gender'] =
      (g == '男' || g == '女' || g == '其他') ? g : _pick(<String>['男', '女'], r);

  final ageVal = jsParseInt(profile?['age']);
  c.basicInfo['age'] = (ageVal != null && ageVal > 0)
      ? ageVal
      : _defaultAgeForRace(race.id, r);
  c.raw['age'] = c.basicInfo['age'];

  final align = _dnd5eText(profile?['alignment']);
  d['alignment'] = dnd5eAlignments.contains(align)
      ? align
      : _pick(dnd5eAlignments, r);

  final flavor = dnd5eCampaignFlavors.where((f) => f.id == flavorId).toList();
  if (flavor.isNotEmpty) {
    c.basicInfo['era'] = flavor.first.label;
    c.raw['worldLabel'] = flavor.first.label;
  }

  final pBg = profile?['background'] is Map
      ? asMap(profile?['background'])
      : <String, Object?>{};
  c.background['description'] = _dnd5eText(pBg['description']).isNotEmpty
      ? _dnd5eText(pBg['description'])
      : '${raceLabelOf(race, sub)}，身着适合${cls.name}的装束，目光坚定。';
  c.background['traits'] = _dnd5eText(pBg['traits']).isNotEmpty
      ? _dnd5eText(pBg['traits'])
      : _pick(bg.sampleTraits, r);
  c.background['ideology'] = _dnd5eText(pBg['ideology']).isNotEmpty
      ? _dnd5eText(pBg['ideology'])
      : _pick(bg.sampleIdeals, r);
  c.background['significantPeople'] = _dnd5eText(pBg['significantPeople']).isNotEmpty
      ? _dnd5eText(pBg['significantPeople'])
      : _pick(bg.sampleBonds, r);
  c.background['flaws'] = _dnd5eText(pBg['flaws']).isNotEmpty
      ? _dnd5eText(pBg['flaws'])
      : _pick(bg.sampleFlaws, r);
  c.background['backstory'] = _dnd5eText(pBg['backstory']).isNotEmpty
      ? _dnd5eText(pBg['backstory'])
      : '作为一名曾经历过「${bg.name}」岁月的${race.name}${cls.name}，为了追寻自己的使命踏上冒险之路。';

  // 8) 装备与法术
  applyDnd5eStarterKit(c);
  recalcDnd5e(c);

  // 9) 头像
  c.raw['avatar'] = '';
  avatar.ensure(c.raw);

  return c;
}

bool _validAiDndAttrs(Map m) {
  var sum = 0;
  for (final k in dnd5eAbilityKeys) {
    final v = jsParseInt(m[k]);
    if (v == null || v < 6 || v > 18) return false;
    sum += v;
  }
  return sum >= 54 && sum <= 92;
}

int _asiCountFor(String classId, int lv) {
  var c = 0;
  for (final milestone in <int>[4, 8, 12, 16, 19]) {
    if (lv >= milestone) c++;
  }
  if (classId == 'fighter') {
    if (lv >= 6) c++;
    if (lv >= 14) c++;
  } else if (classId == 'rogue' && lv >= 10) {
    c++;
  }
  return c;
}

int _defaultAgeForRace(String raceId, JsRng r) {
  return switch (raceId) {
    'elf' => 110 + _rnd(90, r),
    'dwarf' => 50 + _rnd(60, r),
    'gnome' => 45 + _rnd(70, r),
    'halfling' => 22 + _rnd(20, r),
    'half_orc' => 16 + _rnd(14, r),
    'dragonborn' => 16 + _rnd(15, r),
    _ => 20 + _rnd(18, r),
  };
}

String raceLabelOf(Dnd5eRaceDef race, Dnd5eSubraceDef? sub) =>
    sub == null ? race.name : '${race.name}（${sub.name}）';

/// 一次生成 N 张不重名且职业多样化的 D&D 5e 随机卡
List<Character> generateDnd5e(
  int count, {
  int level = 1,
  String? flavorId,
  int? attrCap,
  JsRng? rng,
}) {
  final r = rng ?? nowRng;
  final out = <Character>[];
  final usedNames = <String>{};
  final usedClasses = <String>{};
  final usedRaces = <String>{};

  for (var i = 0; i < count; i++) {
    final availClasses =
        dnd5eClasses.where((c) => !usedClasses.contains(c.id)).toList();
    final clsPool = availClasses.isNotEmpty ? availClasses : dnd5eClasses;
    final cls = _pick(clsPool, r);
    usedClasses.add(cls.id);

    final availRaces =
        dnd5eRaces.where((rc) => !usedRaces.contains(rc.id)).toList();
    final racePool = availRaces.isNotEmpty ? availRaces : dnd5eRaces;
    final race = _pick(racePool, r);
    usedRaces.add(race.id);

    final c = generateOneDnd5e(
      level: level,
      flavorId: flavorId,
      attrMethod: i.isEven ? 'standard_array' : 'roll_4d6',
      attrCap: attrCap,
      forcedRaceId: race.id,
      forcedClassId: cls.id,
      rng: r,
    );

    if (usedNames.contains(c.characterName)) {
      for (var k = 0; k < 10; k++) {
        final cand = _pick(dnd5eFantasyNames, r);
        if (!usedNames.contains(cand)) {
          c.raw['characterName'] = cand;
          c.raw['avatar'] = '';
          avatar.ensure(c.raw);
          break;
        }
      }
      if (usedNames.contains(c.characterName)) {
        c.raw['characterName'] = '${c.characterName}·${out.length + 1}';
      }
    }
    usedNames.add(c.characterName);
    out.add(c);
  }
  return out;
}

/// 从 AI profile 落地成 D&D 5e 角色卡
Character buildFromDnd5eProfile(
  Map<String, Object?> profile, {
  int level = 1,
  String? flavorId,
  String? attrMethod,
}) {
  return generateOneDnd5e(
    level: level,
    flavorId: flavorId,
    attrMethod: attrMethod,
    profile: profile,
  );
}

/// 构造 D&D 5e 的候选卡摘要数据（供 SummaryCard 展示）
Map<String, Object?> summaryOfDnd5e(Character c) {
  recalcDnd5e(c);
  final d = dnd5eData(c);
  final der = c.derivedStats;
  final mods = asMap(der['modifiers']);
  final lv = dnd5eLevelOf(c);
  final raceName = jsStr(c.basicInfo['raceName']);
  final className = jsStr(c.basicInfo['className']);
  final bgName = jsStr(c.basicInfo['backgroundName']);
  final align = jsStr(d['alignment']);
  final scId = jsStr(d['subclassId']);
  final cls = dnd5eClassById(jsStr(d['classId']));
  var subclassName = '';
  if (cls != null && scId.isNotEmpty) {
    for (final sc in cls.subclasses) {
      if (sc.id == scId) subclassName = sc.name;
    }
  }

  final profSkills = asList(c.raw['skills'])
      .map(asMap)
      .where((s) => s['proficient'] == true)
      .map((s) => <String, Object?>{
            'name': s['name'],
            'total': dnd5eSigned(jsNum(s['total'])),
            'expertise': s['expertise'] == true,
          })
      .toList();

  final spellNames = <String>[
    for (final id in asList(d['cantrips']).map(jsStr))
      if (dnd5eSpellById(id) != null) dnd5eSpellById(id)!.name,
    for (final id in asList(d['spells']).map(jsStr))
      if (dnd5eSpellById(id) != null) dnd5eSpellById(id)!.name,
  ];

  return <String, Object?>{
    'card': c.raw,
    'ruleSystemId': Dnd5e.id,
    'name': c.characterName,
    'avatar': c.raw['avatar'],
    'gender': c.basicInfo['gender'],
    'age': c.basicInfo['age'],
    'level': lv,
    'race': raceName.isEmpty ? '—' : raceName,
    'className': className.isEmpty ? '—' : className,
    'subclassName': subclassName,
    'backgroundName': bgName.isEmpty ? '—' : bgName,
    'alignment': align,
    'world': _dnd5eText(c.raw['worldLabel']),
    'attrs': c.attributes,
    'mods': mods,
    'hp': der['maxHP'],
    'ac': der['ac'],
    'initiative': dnd5eSigned(jsNum(der['initiative'])),
    'speed': der['speed'],
    'pb': dnd5eSigned(jsNum(der['proficiencyBonus'])),
    'hitDice': der['hitDice'],
    'passivePerception': der['passivePerception'],
    'spellSaveDC': der['spellSaveDC'],
    'spellAttackBonus': dnd5eSigned(jsNum(der['spellAttackBonus'])),
    'profSkills': profSkills,
    'spells': spellNames,
    'features': dnd5eUnlockedFeatures(c)
        .map((f) => '${f.name}（${f.level}级）：${f.desc}')
        .toList(),
    'traits': c.background['traits'],
    'ideology': c.background['ideology'],
    'bonds': c.background['significantPeople'],
    'flaws': c.background['flaws'],
    'backstory': c.background['backstory'],
    'look': c.background['description'],
    'weapons': asList(c.raw['weapons'])
        .map((w) => '${jsStr(asMap(w)['name'])} (${jsStr(asMap(w)['attackBonus'])})')
        .toList(),
    'armors': asList(c.raw['armors'])
        .map((a) => jsStr(asMap(a)['name']))
        .toList(),
    'items': asList(c.raw['items'])
        .take(6)
        .map((i) => jsStr(asMap(i)['name']))
        .toList(),
    'gp': jsNum(asMap(d['currency'])['gp']),
  };
}
