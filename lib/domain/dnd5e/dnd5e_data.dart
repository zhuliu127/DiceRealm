// ============================================================
// dnd5e_data.dart — 龙与地下城 第五版（D&D 5e PHB/SRD）基础规则数据库
//
// 纯 Dart 常量表，零 Flutter / 零 IO 依赖。
// 覆盖 PHB 核心种族与亚种、12 大核心职业与子职、18 项技能、13 种背景、
// 9 种阵营、武器与护甲库、探索套组与核心法术表。
// ============================================================

class Dnd5eAbilityDef {
  const Dnd5eAbilityDef({
    required this.key,
    required this.name,
    required this.abbr,
    required this.desc,
  });

  final String key;
  final String name;
  final String abbr;
  final String desc;
}

const List<Dnd5eAbilityDef> dnd5eAbilities = <Dnd5eAbilityDef>[
  Dnd5eAbilityDef(key: 'str', name: '力量', abbr: 'STR', desc: '体魄、近战攻击与运动能力'),
  Dnd5eAbilityDef(key: 'dex', name: '敏捷', abbr: 'DEX', desc: '灵巧、先攻、AC 与远程/灵巧攻击'),
  Dnd5eAbilityDef(key: 'con', name: '体质', abbr: 'CON', desc: '耐力、生命值与专注豁免'),
  Dnd5eAbilityDef(key: 'int', name: '智力', abbr: 'INT', desc: '学识、推理与法师施法能力'),
  Dnd5eAbilityDef(key: 'wis', name: '感知', abbr: 'WIS', desc: '直觉、察觉与牧师/德鲁伊/游侠施法'),
  Dnd5eAbilityDef(key: 'cha', name: '魅力', abbr: 'CHA', desc: '气质、交涉与诗人/圣武士/术士/邪术师施法'),
];

const List<String> dnd5eAbilityKeys = <String>[
  'str',
  'dex',
  'con',
  'int',
  'wis',
  'cha',
];

/// 标准数列（PHB p.13）
const List<int> dnd5eStandardArray = <int>[15, 14, 13, 12, 10, 8];

/// 购点费用表（PHB p.13，基础值 8–15；扩展属性上限时每点费用 1）
const Map<int, int> dnd5ePointBuyCost = <int, int>{
  8: 0,
  9: 1,
  10: 2,
  11: 3,
  12: 4,
  13: 5,
  14: 7,
  15: 9,
  16: 10,
  17: 11,
  18: 12,
  19: 13,
  20: 14,
};

const int dnd5ePointBuyBudget = 27;

/// 玩家可选的属性上限（标准 15；更高上限用统一的点数预算继续购买）
const List<int> dnd5eAttrCapOptions = <int>[15, 16, 18, 20];

class Dnd5eSkillDef {
  const Dnd5eSkillDef({
    required this.id,
    required this.name,
    required this.ability,
  });

  final String id;
  final String name;
  final String ability;
}

const List<Dnd5eSkillDef> dnd5eSkills = <Dnd5eSkillDef>[
  Dnd5eSkillDef(id: 'athletics', name: '运动', ability: 'str'),
  Dnd5eSkillDef(id: 'acrobatics', name: '杂技', ability: 'dex'),
  Dnd5eSkillDef(id: 'sleight_of_hand', name: '巧手', ability: 'dex'),
  Dnd5eSkillDef(id: 'stealth', name: '隐匿', ability: 'dex'),
  Dnd5eSkillDef(id: 'arcana', name: '奥秘', ability: 'int'),
  Dnd5eSkillDef(id: 'history', name: '历史', ability: 'int'),
  Dnd5eSkillDef(id: 'investigation', name: '调查', ability: 'int'),
  Dnd5eSkillDef(id: 'nature', name: '自然', ability: 'int'),
  Dnd5eSkillDef(id: 'religion', name: '宗教', ability: 'int'),
  Dnd5eSkillDef(id: 'animal_handling', name: '驯兽', ability: 'wis'),
  Dnd5eSkillDef(id: 'insight', name: '洞悉', ability: 'wis'),
  Dnd5eSkillDef(id: 'medicine', name: '医药', ability: 'wis'),
  Dnd5eSkillDef(id: 'perception', name: '察觉', ability: 'wis'),
  Dnd5eSkillDef(id: 'survival', name: '求生', ability: 'wis'),
  Dnd5eSkillDef(id: 'deception', name: '欺瞒', ability: 'cha'),
  Dnd5eSkillDef(id: 'intimidation', name: '威吓', ability: 'cha'),
  Dnd5eSkillDef(id: 'performance', name: '表演', ability: 'cha'),
  Dnd5eSkillDef(id: 'persuasion', name: '游说', ability: 'cha'),
];

class Dnd5eTraitDef {
  const Dnd5eTraitDef(this.name, this.desc, {this.level = 1});
  final String name;
  final String desc;
  /// 解锁等级（1 级默认）
  final int level;
}

class Dnd5eSubraceDef {
  const Dnd5eSubraceDef({
    required this.id,
    required this.name,
    this.abilityBonuses = const <String, int>{},
    this.flexibleBonusCount = 0,
    this.speedOverride,
    this.darkvisionOverride,
    this.hpPerLevelBonus = 0,
    this.skillProficiencies = const <String>[],
    this.extraSkillCount = 0,
    this.weaponProficiencies = const <String>[],
    this.armorProficiencies = const <String>[],
    this.extraLanguageCount = 0,
    this.bonusCantrip = false,
    this.traits = const <Dnd5eTraitDef>[],
  });

  final String id;
  final String name;
  final Map<String, int> abilityBonuses;
  final int flexibleBonusCount;
  final int? speedOverride;
  final int? darkvisionOverride;
  final int hpPerLevelBonus;
  final List<String> skillProficiencies;
  final int extraSkillCount;
  final List<String> weaponProficiencies;
  final List<String> armorProficiencies;
  final int extraLanguageCount;
  final bool bonusCantrip;
  final List<Dnd5eTraitDef> traits;
}

class Dnd5eRaceDef {
  const Dnd5eRaceDef({
    required this.id,
    required this.name,
    required this.enName,
    required this.summary,
    required this.speed,
    required this.size,
    this.darkvision = 0,
    this.abilityBonuses = const <String, int>{},
    this.flexibleBonusCount = 0,
    this.languages = const <String>[],
    this.extraLanguageCount = 0,
    this.skillProficiencies = const <String>[],
    this.extraSkillCount = 0,
    this.weaponProficiencies = const <String>[],
    this.armorProficiencies = const <String>[],
    this.hasDragonAncestry = false,
    this.traits = const <Dnd5eTraitDef>[],
    this.subraces = const <Dnd5eSubraceDef>[],
  });

  final String id;
  final String name;
  final String enName;
  final String summary;
  final int speed;
  final String size;
  final int darkvision;
  final Map<String, int> abilityBonuses;
  final int flexibleBonusCount;
  final List<String> languages;
  final int extraLanguageCount;
  final List<String> skillProficiencies;
  final int extraSkillCount;
  final List<String> weaponProficiencies;
  final List<String> armorProficiencies;
  final bool hasDragonAncestry;
  final List<Dnd5eTraitDef> traits;
  final List<Dnd5eSubraceDef> subraces;
}

const List<String> dnd5eDragonAncestries = <String>[
  '黑龙（强酸 · 5×30尺线状）',
  '蓝龙（闪电 · 5×30尺线状）',
  '黄铜龙（火焰 · 5×30尺线状）',
  '青铜龙（闪电 · 5×30尺线状）',
  '赤铜龙（强酸 · 5×30尺线状）',
  '金龙（火焰 · 15尺锥状）',
  '绿龙（毒素 · 15尺锥状）',
  '红龙（火焰 · 15尺锥状）',
  '银龙（寒冷 · 15尺锥状）',
  '白龙（寒冷 · 15尺锥状）',
];

const List<Dnd5eRaceDef> dnd5eRaces = <Dnd5eRaceDef>[
  Dnd5eRaceDef(
    id: 'human',
    name: '人类',
    enName: 'Human',
    summary: '适应力极强、遍布多元宇宙的多面手',
    speed: 30,
    size: '中型',
    languages: <String>['通用语'],
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('多面手', '人类适应各类环境与文化，没有固定局限。'),
    ],
    subraces: <Dnd5eSubraceDef>[
      Dnd5eSubraceDef(
        id: 'standard_human',
        name: '标准人类',
        abilityBonuses: <String, int>{
          'str': 1,
          'dex': 1,
          'con': 1,
          'int': 1,
          'wis': 1,
          'cha': 1,
        },
        extraLanguageCount: 1,
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('全能成长', '全部六项属性值各 +1。'),
        ],
      ),
      Dnd5eSubraceDef(
        id: 'variant_human',
        name: '变体人类',
        flexibleBonusCount: 2,
        extraSkillCount: 1,
        extraLanguageCount: 1,
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('天赋专长', '1级获得一项自选专长（如警觉/战地施法者/神射手等）与1项技能熟练。'),
        ],
      ),
    ],
  ),
  Dnd5eRaceDef(
    id: 'elf',
    name: '精灵',
    enName: 'Elf',
    summary: '优雅长寿、与魔法及自然共鸣的妖精后裔',
    speed: 30,
    size: '中型',
    darkvision: 60,
    abilityBonuses: <String, int>{'dex': 2},
    languages: <String>['通用语', '精灵语'],
    skillProficiencies: <String>['perception'],
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('黑暗视觉', '60尺内微光视如明亮，黑暗视如微光（黑白）。'),
      Dnd5eTraitDef('敏锐感官', '自动获得「察觉」技能熟练。'),
      Dnd5eTraitDef('妖精血统', '对抗魅惑的豁免检定具有优势，魔法无法令你入睡。'),
      Dnd5eTraitDef('出神', '每日仅需冥想 4 小时即可完成长休。'),
    ],
    subraces: <Dnd5eSubraceDef>[
      Dnd5eSubraceDef(
        id: 'high_elf',
        name: '高等精灵',
        abilityBonuses: <String, int>{'int': 1},
        weaponProficiencies: <String>['长剑', '短剑', '短弓', '长弓'],
        extraLanguageCount: 1,
        bonusCantrip: true,
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('精灵武器训练', '熟练使用长剑、短剑、短弓与长弓。'),
          Dnd5eTraitDef('天生戏法', '掌握一个自选法师戏法（以智力施法）。'),
        ],
      ),
      Dnd5eSubraceDef(
        id: 'wood_elf',
        name: '木精灵',
        abilityBonuses: <String, int>{'wis': 1},
        speedOverride: 35,
        weaponProficiencies: <String>['长剑', '短剑', '短弓', '长弓'],
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('迅捷步伐', '基础步行速度提升至 35 尺。'),
          Dnd5eTraitDef('野性面具', '在树叶、暴雨、大雪等自然现象中轻度遮蔽即可尝试躲藏。'),
        ],
      ),
      Dnd5eSubraceDef(
        id: 'drow',
        name: '黑暗精灵（卓尔）',
        abilityBonuses: <String, int>{'cha': 1},
        darkvisionOverride: 120,
        weaponProficiencies: <String>['细剑', '短剑', '手弩'],
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('高级黑暗视觉', '黑暗视觉范围延伸至 120 尺。'),
          Dnd5eTraitDef('卓尔魔法', '掌握戏法「舞光术」；随等级解锁「妖火」「黑暗术」。'),
          Dnd5eTraitDef('日光敏感', '身处阳光直射下时，攻击与依赖视觉的察觉检定具有劣势。'),
        ],
      ),
    ],
  ),
  Dnd5eRaceDef(
    id: 'dwarf',
    name: '矮人',
    enName: 'Dwarf',
    summary: '坚韧沉稳、精于锻造与石工的山丘守卫',
    speed: 25,
    size: '中型',
    darkvision: 60,
    abilityBonuses: <String, int>{'con': 2},
    languages: <String>['通用语', '矮人语'],
    weaponProficiencies: <String>['战斧', '手斧', '轻锤', '战锤'],
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('矮人韧性', '对抗毒素的豁免具有优势，且拥有毒素伤害抗性。'),
      Dnd5eTraitDef('重甲无阻', '穿着重甲时速度不会因力量不足而降低。'),
      Dnd5eTraitDef('岩石学识', '与石制品起源相关的智力（历史）检定熟练加值翻倍。'),
    ],
    subraces: <Dnd5eSubraceDef>[
      Dnd5eSubraceDef(
        id: 'hill_dwarf',
        name: '山丘矮人',
        abilityBonuses: <String, int>{'wis': 1},
        hpPerLevelBonus: 1,
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('矮人坚韧', '生命值上限额外 +1，且每升一级再额外 +1。'),
        ],
      ),
      Dnd5eSubraceDef(
        id: 'mountain_dwarf',
        name: '山地矮人',
        abilityBonuses: <String, int>{'str': 2},
        armorProficiencies: <String>['轻甲', '中甲'],
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('矮人护甲训练', '获得轻甲与中甲的穿戴熟练。'),
        ],
      ),
    ],
  ),
  Dnd5eRaceDef(
    id: 'halfling',
    name: '半身人',
    enName: 'Halfling',
    summary: '乐观敏捷、受幸运眷顾的小巧旅者',
    speed: 25,
    size: '小型',
    abilityBonuses: <String, int>{'dex': 2},
    languages: <String>['通用语', '半身人语'],
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('幸运', '攻击、属性检定或豁免的 d20 掷出 1 时，可重骰一次。'),
      Dnd5eTraitDef('勇敢', '对抗恐慌状态的豁免检定具有优势。'),
      Dnd5eTraitDef('半身人灵巧', '可穿过体型比你大的生物所占据的空间。'),
    ],
    subraces: <Dnd5eSubraceDef>[
      Dnd5eSubraceDef(
        id: 'lightfoot',
        name: '轻足半身人',
        abilityBonuses: <String, int>{'cha': 1},
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('天生隐匿', '当至少大你一个体型的生物遮蔽你时即可尝试躲藏。'),
        ],
      ),
      Dnd5eSubraceDef(
        id: 'stout',
        name: '敦实半身人',
        abilityBonuses: <String, int>{'con': 1},
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('敦实韧性', '对抗毒素的豁免具有优势，且拥有毒素伤害抗性。'),
        ],
      ),
    ],
  ),
  Dnd5eRaceDef(
    id: 'dragonborn',
    name: '龙裔',
    enName: 'Dragonborn',
    summary: '身负真龙血脉、以荣耀为准则的骄傲战士',
    speed: 30,
    size: '中型',
    abilityBonuses: <String, int>{'str': 2, 'cha': 1},
    languages: <String>['通用语', '龙语'],
    hasDragonAncestry: true,
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('龙裔血统', '决定吐息武器形状、伤害类型与对应伤害抗性。'),
      Dnd5eTraitDef('吐息武器', '以动作喷吐 2d6 元素伤害（DC 8+体质调整值+熟练加值），每次短休/长休可用 1 次。'),
      Dnd5eTraitDef('伤害抗性', '对龙裔血统对应的元素伤害类型具有抗性。'),
    ],
  ),
  Dnd5eRaceDef(
    id: 'gnome',
    name: '侏儒',
    enName: 'Gnome',
    summary: '好奇聪慧、热衷发明与幻术的小个子学者',
    speed: 25,
    size: '小型',
    darkvision: 60,
    abilityBonuses: <String, int>{'int': 2},
    languages: <String>['通用语', '侏儒语'],
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('侏儒狡黠', '对抗魔法进行的智力、感知、魅力豁免检定具有优势。'),
    ],
    subraces: <Dnd5eSubraceDef>[
      Dnd5eSubraceDef(
        id: 'rock_gnome',
        name: '岩侏儒',
        abilityBonuses: <String, int>{'con': 1},
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('工匠学识', '涉及魔法物品/炼金/机械装置的智力（历史）检定熟练加值翻倍。'),
          Dnd5eTraitDef('巧手小玩意', '熟练使用工匠工具，可拼装发条玩具、火柴盒或八音盒。'),
        ],
      ),
      Dnd5eSubraceDef(
        id: 'forest_gnome',
        name: '森林侏儒',
        abilityBonuses: <String, int>{'dex': 1},
        traits: <Dnd5eTraitDef>[
          Dnd5eTraitDef('天生幻术师', '掌握戏法「次级幻影」（以智力施法）。'),
          Dnd5eTraitDef('野兽交谈', '可通过声音和手势与小型或更小体型的野兽交流简单信息。'),
        ],
      ),
    ],
  ),
  Dnd5eRaceDef(
    id: 'half_elf',
    name: '半精灵',
    enName: 'Half-Elf',
    summary: '兼有精灵优雅与人类雄心的天然外交官',
    speed: 30,
    size: '中型',
    darkvision: 60,
    abilityBonuses: <String, int>{'cha': 2},
    flexibleBonusCount: 2,
    extraSkillCount: 2,
    languages: <String>['通用语', '精灵语'],
    extraLanguageCount: 1,
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('妖精血统', '对抗魅惑的豁免具有优势，魔法无法令你入睡。'),
      Dnd5eTraitDef('多才多艺', '除「魅力+2」外另选两项不同属性各 +1，并任选 2 项技能熟练。'),
    ],
  ),
  Dnd5eRaceDef(
    id: 'half_orc',
    name: '半兽人',
    enName: 'Half-Orc',
    summary: '体魄强悍、在绝境中愈战愈勇的勇猛混血',
    speed: 30,
    size: '中型',
    darkvision: 60,
    abilityBonuses: <String, int>{'str': 2, 'con': 1},
    skillProficiencies: <String>['intimidation'],
    languages: <String>['通用语', '兽人语'],
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('威吓面容', '自动获得「威吓」技能熟练。'),
      Dnd5eTraitDef('坚韧不屈', '生命值降至 0 且未直接死亡时，可改为降至 1（每次长休 1 次）。'),
      Dnd5eTraitDef('凶蛮攻击', '近战武器攻击重击时，额外多掷一颗武器伤害骰。'),
    ],
  ),
  Dnd5eRaceDef(
    id: 'tiefling',
    name: '提夫林',
    enName: 'Tiefling',
    summary: '身带九狱烙印、神秘而极具个人魅力的施法者',
    speed: 30,
    size: '中型',
    darkvision: 60,
    abilityBonuses: <String, int>{'cha': 2, 'int': 1},
    languages: <String>['通用语', '炼狱语'],
    traits: <Dnd5eTraitDef>[
      Dnd5eTraitDef('地狱抗性', '拥有火焰伤害抗性。'),
      Dnd5eTraitDef('炼狱血统', '掌握戏法「奇术」；3级起可施放「炼狱叱喝」，5级起「黑暗术」（魅力施法）。'),
    ],
  ),
];

class Dnd5eSubclassDef {
  const Dnd5eSubclassDef({
    required this.id,
    required this.name,
    required this.summary,
    this.unarmoredAcFormula = '',
    this.hpPerLevelBonus = 0,
  });

  final String id;
  final String name;
  final String summary;
  final String unarmoredAcFormula;
  final int hpPerLevelBonus;
}

class Dnd5eClassDef {
  const Dnd5eClassDef({
    required this.id,
    required this.name,
    required this.enName,
    required this.summary,
    required this.hitDie,
    required this.primaryAbilities,
    required this.recommendedOrder,
    required this.savingThrows,
    required this.armorProficiencies,
    required this.weaponProficiencies,
    this.toolProficiencies = const <String>[],
    required this.skillCount,
    required this.skillChoices,
    this.anySkill = false,
    this.expertiseCount = 0,
    this.spellcastingAbility = '',
    this.casterType = 'none',
    this.subclassLevel = 3,
    this.subclassLabel = '职业子职',
    this.subclasses = const <Dnd5eSubclassDef>[],
    this.hasFightingStyle = false,
    this.fightingStyleChoices = const <String>[],
    this.unarmoredType = '',
    this.features = const <Dnd5eTraitDef>[],
    this.starterWeapons = const <String>[],
    this.starterArmor = '',
    this.starterShield = false,
    this.starterPack = '冒险者套组',
    this.starterGold = 10,
  });

  final String id;
  final String name;
  final String enName;
  final String summary;
  final int hitDie;
  final List<String> primaryAbilities;
  final List<String> recommendedOrder;
  final List<String> savingThrows;
  final List<String> armorProficiencies;
  final List<String> weaponProficiencies;
  final List<String> toolProficiencies;
  final int skillCount;
  final List<String> skillChoices;
  final bool anySkill;
  final int expertiseCount;
  final String spellcastingAbility;
  /// 'none' | 'full' | 'half' | 'pact'
  final String casterType;
  final int subclassLevel;
  final String subclassLabel;
  final List<Dnd5eSubclassDef> subclasses;
  final bool hasFightingStyle;
  final List<String> fightingStyleChoices;
  /// '' | 'barbarian' | 'monk'
  final String unarmoredType;
  final List<Dnd5eTraitDef> features;
  final List<String> starterWeapons;
  final String starterArmor;
  final bool starterShield;
  final String starterPack;
  final int starterGold;
}

const List<Dnd5eClassDef> dnd5eClasses = <Dnd5eClassDef>[
  Dnd5eClassDef(
    id: 'barbarian',
    name: '野蛮人',
    enName: 'Barbarian',
    summary: '以原始怒火激发超凡体魄与毁灭力的狂战士',
    hitDie: 12,
    primaryAbilities: <String>['str', 'con'],
    recommendedOrder: <String>['str', 'con', 'dex', 'wis', 'cha', 'int'],
    savingThrows: <String>['str', 'con'],
    armorProficiencies: <String>['轻甲', '中甲', '盾牌'],
    weaponProficiencies: <String>['简易武器', '军用武器'],
    skillCount: 2,
    skillChoices: <String>[
      'animal_handling',
      'athletics',
      'intimidation',
      'nature',
      'perception',
      'survival',
    ],
    subclassLevel: 3,
    subclassLabel: '原初道途',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'berserker', name: '狂战士道途', summary: '以狂乱追加附赠近战攻击'),
      Dnd5eSubclassDef(id: 'totem_warrior', name: '图腾勇士道途', summary: '借熊/鹰/狼等图腾灵强化抗性与团队辅助'),
    ],
    unarmoredType: 'barbarian',
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('狂暴（1级）', '附赠动作进入狂暴：近战力量攻击伤害+2，钝/穿/挥伤害抗性，力量检定与豁免优势。'),
      Dnd5eTraitDef('无甲防御（1级）', '未着护甲时，AC = 10 + 敏捷调整值 + 体质调整值（可持盾）。'),
    ],
    starterWeapons: <String>['巨斧', '手斧', '标枪'],
    starterPack: '探索者套组',
    starterGold: 10,
  ),
  Dnd5eClassDef(
    id: 'bard',
    name: '吟游诗人',
    enName: 'Bard',
    summary: '以歌声与言辞编织魔法、鼓舞队友的全能辅助',
    hitDie: 8,
    primaryAbilities: <String>['cha', 'dex'],
    recommendedOrder: <String>['cha', 'dex', 'con', 'wis', 'int', 'str'],
    savingThrows: <String>['dex', 'cha'],
    armorProficiencies: <String>['轻甲'],
    weaponProficiencies: <String>['简易武器', '手弩', '长剑', '细剑', '短剑'],
    toolProficiencies: <String>['三件乐器'],
    skillCount: 3,
    skillChoices: <String>[],
    anySkill: true,
    spellcastingAbility: 'cha',
    casterType: 'full',
    subclassLevel: 3,
    subclassLabel: '诗人学院',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'lore', name: '逸闻学院', summary: '额外技能熟练、嘲讽削弱敌人，擅长奥秘学识'),
      Dnd5eSubclassDef(id: 'valor', name: '勇气学院', summary: '中甲盾牌与军用武器熟练，激励可用于伤害与AC'),
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('施法（1级）', '以魅力为施法关键属性，掌握戏法与1环诗人法术。'),
      Dnd5eTraitDef('诗人激励（1级）', '附赠动作赐予60尺内队友一颗 d6 激励骰（次数等于魅力调整值）。'),
    ],
    starterWeapons: <String>['细剑', '匕首'],
    starterArmor: '皮甲',
    starterPack: '外交官套组',
    starterGold: 15,
  ),
  Dnd5eClassDef(
    id: 'cleric',
    name: '牧师',
    enName: 'Cleric',
    summary: '承载神恩、兼具治愈护佑与神圣惩击的信徒',
    hitDie: 8,
    primaryAbilities: <String>['wis', 'con'],
    recommendedOrder: <String>['wis', 'con', 'str', 'dex', 'cha', 'int'],
    savingThrows: <String>['wis', 'cha'],
    armorProficiencies: <String>['轻甲', '中甲', '盾牌'],
    weaponProficiencies: <String>['简易武器'],
    skillCount: 2,
    skillChoices: <String>[
      'history',
      'insight',
      'medicine',
      'persuasion',
      'religion',
    ],
    spellcastingAbility: 'wis',
    casterType: 'full',
    subclassLevel: 1,
    subclassLabel: '神圣领域',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'life', name: '生命领域', summary: '重甲熟练，治疗法术额外回复 2+法术环阶 点生命值'),
      Dnd5eSubclassDef(id: 'light', name: '光明领域', summary: '额外戏法「光亮术」，可用护御闪光令攻击者劣势'),
      Dnd5eSubclassDef(id: 'war', name: '战争领域', summary: '重甲与军用武器熟练，可用附赠动作追加武器攻击'),
      Dnd5eSubclassDef(id: 'knowledge', name: '知识领域', summary: '额外双语与奥秘/历史/自然/宗教中两项双倍熟练'),
      Dnd5eSubclassDef(id: 'tempest', name: '风暴领域', summary: '重甲与军用武器熟练，近战受击可用闪电/雷鸣反击'),
      Dnd5eSubclassDef(id: 'trickery', name: '诡术领域', summary: '祝福他人隐匿检定优势，擅长幻象与渗透'),
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('施法（1级）', '以感知为施法关键属性，每日可准备 感知调整值+牧师等级 项法术。'),
      Dnd5eTraitDef('神圣领域（1级）', '1级选定侍奉的神圣领域，立即获得领域法术与专属特性。'),
    ],
    starterWeapons: <String>['硬头锤', '轻弩'],
    starterArmor: '鳞甲',
    starterShield: true,
    starterPack: '祭司套组',
    starterGold: 15,
  ),
  Dnd5eClassDef(
    id: 'druid',
    name: '德鲁伊',
    enName: 'Druid',
    summary: '守护荒野平衡、化身野兽并驾驭元素自然之力的祭司',
    hitDie: 8,
    primaryAbilities: <String>['wis', 'con'],
    recommendedOrder: <String>['wis', 'con', 'dex', 'int', 'cha', 'str'],
    savingThrows: <String>['int', 'wis'],
    armorProficiencies: <String>['轻甲','中甲','盾牌'],
    weaponProficiencies: <String>['木棒', '匕首', '飞镖', '标枪', '硬头锤', '长棍', '弯刀', '投石索', '矛'],
    toolProficiencies: <String>['草药工具'],
    skillCount: 2,
    skillChoices: <String>[
      'arcana',
      'animal_handling',
      'insight',
      'medicine',
      'nature',
      'perception',
      'religion',
      'survival',
    ],
    spellcastingAbility: 'wis',
    casterType: 'full',
    subclassLevel: 2,
    subclassLabel: '德鲁伊结社',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'land', name: '大地结社', summary: '自然回响恢复法术位，获得地形结社法术'),
      Dnd5eSubclassDef(id: 'moon', name: '月亮结社', summary: '附赠动作荒野变形并可变身为高挑战度野兽'),
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('德鲁伊语（1级）', '掌握德鲁伊秘密语言，可留下隐秘的自然记号。'),
      Dnd5eTraitDef('施法（1级）', '以感知施法，召唤藤蔓、烈焰与自然治愈。'),
    ],
    starterWeapons: <String>['弯刀', '木棒'],
    starterArmor: '皮甲',
    starterShield: true,
    starterPack: '探索者套组',
    starterGold: 10,
  ),
  Dnd5eClassDef(
    id: 'fighter',
    name: '战士',
    enName: 'Fighter',
    summary: '精通百般兵器与护甲、在战场上屹立不倒的武艺大师',
    hitDie: 10,
    primaryAbilities: <String>['str', 'con'],
    recommendedOrder: <String>['str', 'con', 'dex', 'wis', 'cha', 'int'],
    savingThrows: <String>['str', 'con'],
    armorProficiencies: <String>['轻甲', '中甲', '重甲', '盾牌'],
    weaponProficiencies: <String>['简易武器', '军用武器'],
    skillCount: 2,
    skillChoices: <String>[
      'acrobatics',
      'animal_handling',
      'athletics',
      'history',
      'insight',
      'intimidation',
      'perception',
      'survival',
    ],
    subclassLevel: 3,
    subclassLabel: '武术范型',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'champion', name: '勇士', summary: '重击范围扩大至 19-20，体能超群'),
      Dnd5eSubclassDef(id: 'battle_master', name: '战策大师', summary: '用卓越骰施展摔绊、精准、佯攻等战技'),
      Dnd5eSubclassDef(id: 'eldritch_knight', name: '奥法骑士', summary: '结合重甲武艺与塑能/防护系法师法术'),
    ],
    hasFightingStyle: true,
    fightingStyleChoices: <String>[
      '防御（穿甲时 AC +1）',
      '决斗（单手近战武器伤害 +2）',
      '巨武器战斗（双手武器伤害骰 1或2 可重骰）',
      '箭术（远程武器攻击检定 +2）',
      '守护（持盾时可用反应令对附近队友的攻击劣势）',
      '双武器战斗（副手攻击也可加属性调整值伤害）',
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('战斗风格（1级）', '专精一项战斗流派，直接强化护甲、命中或武器伤害。'),
      Dnd5eTraitDef('回气（1级）', '附赠动作回复 1d10+战士等级 生命值（每次短休/长休 1 次）。'),
    ],
    starterWeapons: <String>['长剑', '长弓'],
    starterArmor: '链甲',
    starterShield: true,
    starterPack: '地城套组',
    starterGold: 15,
  ),
  Dnd5eClassDef(
    id: 'monk',
    name: '武僧',
    enName: 'Monk',
    summary: '以冥想锤炼肉身与内气、化拳脚为神兵的修道者',
    hitDie: 8,
    primaryAbilities: <String>['dex', 'wis'],
    recommendedOrder: <String>['dex', 'wis', 'con', 'str', 'int', 'cha'],
    savingThrows: <String>['str', 'dex'],
    armorProficiencies: <String>[],
    weaponProficiencies: <String>['简易武器', '短剑'],
    toolProficiencies: <String>['一种工匠工具或乐器'],
    skillCount: 2,
    skillChoices: <String>[
      'acrobatics',
      'athletics',
      'history',
      'insight',
      'religion',
      'stealth',
    ],
    subclassLevel: 3,
    subclassLabel: '武道宗派',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'open_hand', name: '散打宗', summary: '疾风连击可击倒、推开或令敌人失去反应'),
      Dnd5eSubclassDef(id: 'shadow', name: '暗影宗', summary: '耗气施放行动无踪/黑暗术，穿梭阴影'),
      Dnd5eSubclassDef(id: 'four_elements', name: '四象宗', summary: '以气驱动火焰、水浪、狂风与磐石之力'),
    ],
    unarmoredType: 'monk',
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('无甲防御（1级）', '未着护甲与盾牌时，AC = 10 + 敏捷调整值 + 感知调整值。'),
      Dnd5eTraitDef('武艺（1级）', '徒手与武僧武器可用敏捷代替力量，伤害骰起跳 1d4，攻击后可附赠徒手打击。'),
    ],
    starterWeapons: <String>['短剑', '飞镖'],
    starterPack: '探索者套组',
    starterGold: 10,
  ),
  Dnd5eClassDef(
    id: 'paladin',
    name: '圣武士',
    enName: 'Paladin',
    summary: '以神圣誓言立身、以至圣斩惩奸除恶的重甲骑士',
    hitDie: 10,
    primaryAbilities: <String>['str', 'cha'],
    recommendedOrder: <String>['str', 'cha', 'con', 'wis', 'dex', 'int'],
    savingThrows: <String>['wis', 'cha'],
    armorProficiencies: <String>['轻甲', '中甲', '重甲', '盾牌'],
    weaponProficiencies: <String>['简易武器', '军用武器'],
    skillCount: 2,
    skillChoices: <String>[
      'athletics',
      'insight',
      'intimidation',
      'medicine',
      'persuasion',
      'religion',
    ],
    spellcastingAbility: 'cha',
    casterType: 'half',
    subclassLevel: 3,
    subclassLabel: '神圣誓言',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'devotion', name: '奉献誓言', summary: '以圣光武器与护佑灵光守护正义'),
      Dnd5eSubclassDef(id: 'ancients', name: '古贤誓言', summary: '以自然之光给予盟友法术伤害抗性'),
      Dnd5eSubclassDef(id: 'vengeance', name: '复仇誓言', summary: '立誓歼灭宿敌，获得持续攻击优势'),
    ],
    hasFightingStyle: true,
    fightingStyleChoices: <String>[
      '防御（穿甲时 AC +1）',
      '决斗（单手近战武器伤害 +2）',
      '巨武器战斗（双手武器伤害骰 1或2 可重骰）',
      '守护（持盾时可用反应令对附近队友的攻击劣势）',
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('神圣感知（1级）', '动作感知 60 尺内的天界生物、邪魔与不死生物方位。'),
      Dnd5eTraitDef('圣疗（1级）', '拥有 圣武士等级×5 生命治疗池，可触碰疗伤或消耗 5 点解毒/祛病。'),
    ],
    starterWeapons: <String>['长剑', '标枪'],
    starterArmor: '链甲',
    starterShield: true,
    starterPack: '祭司套组',
    starterGold: 15,
  ),
  Dnd5eClassDef(
    id: 'ranger',
    name: '游侠',
    enName: 'Ranger',
    summary: '游走边陲荒野、善使弓刃与追踪术的猎手',
    hitDie: 10,
    primaryAbilities: <String>['dex', 'wis'],
    recommendedOrder: <String>['dex', 'wis', 'con', 'int', 'str', 'cha'],
    savingThrows: <String>['str', 'dex'],
    armorProficiencies: <String>['轻甲', '中甲', '盾牌'],
    weaponProficiencies: <String>['简易武器', '军用武器'],
    skillCount: 3,
    skillChoices: <String>[
      'animal_handling',
      'athletics',
      'insight',
      'investigation',
      'nature',
      'perception',
      'stealth',
      'survival',
    ],
    spellcastingAbility: 'wis',
    casterType: 'half',
    subclassLevel: 3,
    subclassLabel: '游侠范型',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'hunter', name: '猎人', summary: '巨像杀手/斩群之刃等猎杀专精'),
      Dnd5eSubclassDef(id: 'beast_master', name: '驯兽师', summary: '与忠诚的野兽伙伴并肩作战'),
    ],
    hasFightingStyle: true,
    fightingStyleChoices: <String>[
      '箭术（远程武器攻击检定 +2）',
      '防御（穿甲时 AC +1）',
      '决斗（单手近战武器伤害 +2）',
      '双武器战斗（副手攻击也可加属性调整值伤害）',
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('宿敌（1级）', '追踪并回忆特定生物情报时获得优势，并学会对应语言。'),
      Dnd5eTraitDef('自然探索者（1级）', '在偏好地形中熟知野外行军、隐踪与觅食，熟练检定加值翻倍。'),
    ],
    starterWeapons: <String>['长弓', '短剑'],
    starterArmor: '鳞甲',
    starterPack: '探索者套组',
    starterGold: 10,
  ),
  Dnd5eClassDef(
    id: 'rogue',
    name: '游荡者',
    enName: 'Rogue',
    summary: '靠精准偷袭、巧手潜行与多面技能主宰战场的专家',
    hitDie: 8,
    primaryAbilities: <String>['dex', 'int'],
    recommendedOrder: <String>['dex', 'con', 'int', 'wis', 'cha', 'str'],
    savingThrows: <String>['dex', 'int'],
    armorProficiencies: <String>['轻甲'],
    weaponProficiencies: <String>['简易武器', '手弩', '长剑', '细剑', '短剑'],
    toolProficiencies: <String>['盗贼工具'],
    skillCount: 4,
    skillChoices: <String>[
      'acrobatics',
      'athletics',
      'deception',
      'insight',
      'intimidation',
      'investigation',
      'perception',
      'performance',
      'persuasion',
      'sleight_of_hand',
      'stealth',
    ],
    expertiseCount: 2,
    subclassLevel: 3,
    subclassLabel: '游荡者范型',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'thief', name: '窃贼', summary: '快手动作、攀爬如履平地'),
      Dnd5eSubclassDef(id: 'assassin', name: '刺客', summary: '偷袭受惊目标必定重击'),
      Dnd5eSubclassDef(id: 'arcane_trickster', name: '诡术师', summary: '以灵巧法师之手与幻术/惑控法术辅助盗行'),
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('专精（1级）', '选择两项熟练技能（或一项技能+盗贼工具），熟练加值翻倍。'),
      Dnd5eTraitDef('偷袭（1级）', '每回合一次：以灵巧/远程武器命中优势目标或友军邻近目标时，额外造成 1d6 伤害。'),
      Dnd5eTraitDef('盗贼黑话（1级）', '掌握地下世界的暗语与暗号。'),
    ],
    starterWeapons: <String>['细剑', '短弓', '匕首'],
    starterArmor: '皮甲',
    starterPack: '盗贼套组',
    starterGold: 15,
  ),
  Dnd5eClassDef(
    id: 'sorcerer',
    name: '术士',
    enName: 'Sorcerer',
    summary: '血脉天生流淌狂野魔力、可用超魔塑形的本能施法者',
    hitDie: 6,
    primaryAbilities: <String>['cha', 'con'],
    recommendedOrder: <String>['cha', 'con', 'dex', 'wis', 'int', 'str'],
    savingThrows: <String>['con', 'cha'],
    armorProficiencies: <String>[],
    weaponProficiencies: <String>['匕首', '飞镖', '投石索', '长棍', '轻弩'],
    skillCount: 2,
    skillChoices: <String>[
      'arcana',
      'deception',
      'insight',
      'intimidation',
      'persuasion',
      'religion',
    ],
    spellcastingAbility: 'cha',
    casterType: 'full',
    subclassLevel: 1,
    subclassLabel: '术法起源',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(
        id: 'draconic',
        name: '龙族血脉',
        summary: '龙鳞护甲（未着甲 AC = 13+敏捷）、每级生命上限额外 +1、元素亲和',
        unarmoredAcFormula: '13+dex',
        hpPerLevelBonus: 1,
      ),
      Dnd5eSubclassDef(
        id: 'wild_magic',
        name: '狂野魔法',
        summary: '混沌潮汐随时获取优势，伴随不可预测的狂野魔法浪涌',
      ),
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('施法（1级）', '以魅力为施法关键属性，1级掌握 4 个戏法与 2 个1环法术。'),
      Dnd5eTraitDef('术法起源（1级）', '1级觉醒体内魔力源头，获得专属防御或混沌特性。'),
    ],
    starterWeapons: <String>['轻弩', '匕首'],
    starterPack: '地城套组',
    starterGold: 15,
  ),
  Dnd5eClassDef(
    id: 'warlock',
    name: '邪术师',
    enName: 'Warlock',
    summary: '与异界超然存在缔结契约、以短休恢复契约魔法的秘术师',
    hitDie: 8,
    primaryAbilities: <String>['cha', 'con'],
    recommendedOrder: <String>['cha', 'con', 'dex', 'wis', 'int', 'str'],
    savingThrows: <String>['wis', 'cha'],
    armorProficiencies: <String>['轻甲'],
    weaponProficiencies: <String>['简易武器'],
    skillCount: 2,
    skillChoices: <String>[
      'arcana',
      'deception',
      'history',
      'intimidation',
      'investigation',
      'nature',
      'religion',
    ],
    spellcastingAbility: 'cha',
    casterType: 'pact',
    subclassLevel: 1,
    subclassLabel: '异界宗主',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'fiend', name: '邪魔宗主', summary: '击杀敌人获得 魅力+等级 点临时生命值'),
      Dnd5eSubclassDef(id: 'archfey', name: '至高妖精', summary: '妖精灵光可令周围生物魅惑或恐慌'),
      Dnd5eSubclassDef(id: 'great_old_one', name: '旧日支配者', summary: '觉醒心灵感应，可在 30 尺内无声传意'),
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('契约魔法（1级）', '以魅力施法，法术位在每次短休后即全部恢复。'),
      Dnd5eTraitDef('异界宗主（1级）', '1级缔结契约，立即获得宗主赐予的恩惠与扩展法术表。'),
    ],
    starterWeapons: <String>['轻弩', '匕首'],
    starterArmor: '皮甲',
    starterPack: '学者套组',
    starterGold: 15,
  ),
  Dnd5eClassDef(
    id: 'wizard',
    name: '法师',
    enName: 'Wizard',
    summary: '以毕生研习魔网奥秘、法术书浩如烟海的奥术宗师',
    hitDie: 6,
    primaryAbilities: <String>['int', 'con'],
    recommendedOrder: <String>['int', 'con', 'dex', 'wis', 'cha', 'str'],
    savingThrows: <String>['int', 'wis'],
    armorProficiencies: <String>[],
    weaponProficiencies: <String>['匕首', '飞镖', '投石索', '长棍', '轻弩'],
    skillCount: 2,
    skillChoices: <String>[
      'arcana',
      'history',
      'insight',
      'investigation',
      'medicine',
      'religion',
    ],
    spellcastingAbility: 'int',
    casterType: 'full',
    subclassLevel: 2,
    subclassLabel: '奥术学派',
    subclasses: <Dnd5eSubclassDef>[
      Dnd5eSubclassDef(id: 'evocation', name: '塑能学派', summary: '塑能法术可避开盟友，避免误伤'),
      Dnd5eSubclassDef(id: 'abjuration', name: '防护学派', summary: '奥术守御护盾抵挡伤害'),
      Dnd5eSubclassDef(id: 'divination', name: '预言学派', summary: '预兆掷出两颗 d20 提前替换任意检定结果'),
    ],
    features: <Dnd5eTraitDef>[
      Dnd5eTraitDef('施法与法术书（1级）', '以智力施法，初始法术书收录 6 个1环法术，可随时仪式施法。'),
      Dnd5eTraitDef('奥术回想（1级）', '每日一次短休时恢复总环阶至多等于 法师等级÷2（向上取整）的法术位。'),
    ],
    starterWeapons: <String>['长棍', '匕首'],
    starterPack: '学者套组',
    starterGold: 15,
  ),
];

class Dnd5eBackgroundDef {
  const Dnd5eBackgroundDef({
    required this.id,
    required this.name,
    required this.summary,
    required this.skills,
    this.extraLanguages = 0,
    this.tools = const <String>[],
    required this.featureName,
    required this.featureDesc,
    required this.gold,
    required this.gear,
    required this.sampleTraits,
    required this.sampleIdeals,
    required this.sampleBonds,
    required this.sampleFlaws,
  });

  final String id;
  final String name;
  final String summary;
  final List<String> skills;
  final int extraLanguages;
  final List<String> tools;
  final String featureName;
  final String featureDesc;
  final int gold;
  final List<String> gear;
  final List<String> sampleTraits;
  final List<String> sampleIdeals;
  final List<String> sampleBonds;
  final List<String> sampleFlaws;
}

const List<Dnd5eBackgroundDef> dnd5eBackgrounds = <Dnd5eBackgroundDef>[
  Dnd5eBackgroundDef(
    id: 'acolyte',
    name: '侍僧',
    summary: '曾侍奉神殿、熟读圣典与仪式秩序的虔诚信徒',
    skills: <String>['insight', 'religion'],
    extraLanguages: 2,
    featureName: '信徒庇护',
    featureDesc: '你与同行者可在同信仰神殿与圣祠获得免费治疗与基本食宿照料。',
    gold: 15,
    gear: <String>['圣徽', '祈祷书', '5根香烛', '法衣'],
    sampleTraits: <String>['我总是引经据典，从过往圣训中寻找指引。', '无论对方信仰如何，我都保持平静与同理心。'],
    sampleIdeals: <String>['慈善：我愿以微薄之力抚慰世间苦难。', '传统：古老的礼法必须被守卫与传承。'],
    sampleBonds: <String>['我发誓找回昔日神殿失落的圣物。', '一位已故的高阶祭司曾将我抚养成人。'],
    sampleFlaws: <String>['我对异端与亵渎之事极度偏执、毫不宽容。', '我总是不自觉地评判他人是否虔诚。'],
  ),
  Dnd5eBackgroundDef(
    id: 'charlatan',
    name: '骗子',
    summary: '长于伪造身份与话术周旋的江湖奇人',
    skills: <String>['deception', 'sleight_of_hand'],
    tools: <String>['易容工具', '文书伪造工具'],
    featureName: '伪造身份',
    featureDesc: '你长期维护着一套文件齐全、人脉可查的第二身份，足以混入上层或官场。',
    gold: 15,
    gear: <String>['华丽服饰', '易容工具', '灌铅骰子或彩色玻璃瓶'],
    sampleTraits: <String>['我逢人便说三分俏话，微笑是最好的盾牌。', '我口袋里永远备着两套不同身份的名片。'],
    sampleIdeals: <String>['独立：我只对自己负责，不替任何权贵打工。', '创造力：高明的骗局本身就是一门艺术。'],
    sampleBonds: <String>['我曾骗光一位冷酷贵族的钱财，如今对方悬赏缉拿我。', '我要赎回被债主扣押的妹妹的自由。'],
    sampleFlaws: <String>['看到防备松懈的阔佬，我的手就忍不住痒起来。', '我吹过的牛皮往往比实力更大。'],
  ),
  Dnd5eBackgroundDef(
    id: 'criminal',
    name: '罪犯',
    summary: '深谙地下黑市规则、惯于潜行与脱身的法外之徒',
    skills: <String>['deception', 'stealth'],
    tools: <String>['一套赌具', '盗贼工具'],
    featureName: '黑道人脉',
    featureDesc: '你在各大城镇均有可靠的地下线人，能传递密信并打听守卫换班或黑市风声。',
    gold: 15,
    gear: <String>['撬棍', '带兜帽的深色便装'],
    sampleTraits: <String>['进任何屋子，我第一眼先看退路和窗户。', '我从不轻易对陌生人吐露真名。'],
    sampleIdeals: <String>['盗亦有道：绝不对付不起代价的弱者下手。', '自由：铁窗与镣铐永远困不住我。'],
    sampleBonds: <String>['我欠当年帮我顶罪的老搭档一条命。', '有人出卖了我们的团伙，我誓要查清内鬼。'],
    sampleFlaws: <String>['遇到闪闪发光的战利品，我常常忽略潜在陷阱。', '我把旧日律法与卫兵一律视为天敌。'],
  ),
  Dnd5eBackgroundDef(
    id: 'entertainer',
    name: '艺人',
    summary: '流连酒馆与宫廷舞台、用歌声和杂耍征服观众的表演者',
    skills: <String>['acrobatics', 'performance'],
    tools: <String>['易容工具', '一种乐器'],
    featureName: '盛名食宿',
    featureDesc: '在任何城镇的酒馆或剧院献艺，都能换取免费食宿与当地传闻情报。',
    gold: 15,
    gear: <String>['一件乐器', '倾慕者的信物', '演出戏服'],
    sampleTraits: <String>['生活就是一场大戏，我绝不让气氛冷场。', '无论处境多危险，我都会记下适合写进歌谣的细节。'],
    sampleIdeals: <String>['美与欢笑：旅途再苦，世界也需要歌声点亮。', '自由：舞台在四海，而非一隅高墙之内。'],
    sampleBonds: <String>['我的乐器是昔日巡演导师留下的唯一遗物。', '我想写出一首能传唱百年的英雄史诗。'],
    sampleFlaws: <String>['我极度渴望掌声，甚至会在潜行任务中想出风头。', '遇到权贵挑衅，我总忍不住当众挖苦对方。'],
  ),
  Dnd5eBackgroundDef(
    id: 'folk_hero',
    name: '平民英雄',
    summary: '出身农庄却挺身保护乡邻、受百姓爱戴的草根义士',
    skills: <String>['animal_handling', 'survival'],
    tools: <String>['一种工匠工具', '陆地载具'],
    featureName: '乡野款待',
    featureDesc: '普通农夫与平民百姓愿意收留、隐藏你与同伴，提供朴素但温暖的庇护。',
    gold: 10,
    gear: <String>['工匠工具', '铁锹', '铁锅', '平民服饰'],
    sampleTraits: <String>['我看重一个人的实际行动，而非虚妄头衔。', '遇到欺压弱小的恶霸，我绝不会袖手旁观。'],
    sampleIdeals: <String>['公平：没人该凌驾于他人之上作威作福。', '命运：微末之人同样能改写时代。'],
    sampleBonds: <String>['我保护的家乡曾遭暴徒或怪物洗劫，我必须变得更强。', '当年我曾打跑领主恶犬，全村至今还留着那面旗帜。'],
    sampleFlaws: <String>['我骨子里不信任贵族与魔法师，总觉得他们别有用心。', '我认定自己背负宿命，有时显得过于鲁莽。'],
  ),
  Dnd5eBackgroundDef(
    id: 'guild_artisan',
    name: '公会工匠',
    summary: '掌握精湛手艺、背靠商旅同业公会的行家',
    skills: <String>['insight', 'persuasion'],
    extraLanguages: 1,
    tools: <String>['一种工匠工具'],
    featureName: '公会成员',
    featureDesc: '同业公会在各地的分会可为你提供住宿、法律支援与商路信息（需按月缴微薄会费）。',
    gold: 15,
    gear: <String>['工匠工具', '公会介绍信', '旅行装'],
    sampleTraits: <String>['凡事讲究章法与工艺水准，粗制滥造令我抓狂。', '我随身带着小账本，计算每一笔收支与成本。'],
    sampleIdeals: <String>['社群：所有工匠同气连枝，共同守望手艺传承。', '精益求精：唯有传世杰作才配得上匠心。'],
    sampleBonds: <String>['我要打造一件足以超越师父的传世作品。', '我必须偿还公会垫付的工坊重建贷款。'],
    sampleFlaws: <String>['我看不得外行对我的专业领域指手画脚。', '谈起价格与稀缺材料时，我很容易被贪念蒙蔽。'],
  ),
  Dnd5eBackgroundDef(
    id: 'hermit',
    name: '隐士',
    summary: '曾在深山修道院或荒野静修、参悟某个秘密真理的求道者',
    skills: <String>['medicine', 'religion'],
    extraLanguages: 1,
    tools: <String>['草药工具'],
    featureName: '隐修顿悟',
    featureDesc: '漫长独处让你窥见了一条关乎神明、宇宙或古老历史的关键秘密（由DM共同设定）。',
    gold: 5,
    gear: <String>['卷轴盒与笔记', '冬毯', '草药工具'],
    sampleTraits: <String>['我习惯沉默聆听，每句开口都经过深思熟虑。', '喧嚣市集常让我头晕目眩，我更喜欢星空与风声。'],
    sampleIdeals: <String>['求真：探究真理的道路远比世俗名利重要。', '万物共生：理解自然循环才能找到平静。'],
    sampleBonds: <String>['我重返尘世，是为了阻止我在冥想中预见的灾厄。', '我手中守护的古卷绝不能落入邪徒之手。'],
    sampleFlaws: <String>['我已久疏人际世故，说话常常直白得令人尴尬。', '一旦遇到未解之谜，我会固执地追查到底。'],
  ),
  Dnd5eBackgroundDef(
    id: 'noble',
    name: '贵族',
    summary: '生于名门望族、熟谙礼仪家徽与政治博弈的贵胄',
    skills: <String>['history', 'persuasion'],
    extraLanguages: 1,
    tools: <String>['一套赌具'],
    featureName: '尊贵特权',
    featureDesc: '普通百姓与下级官吏默认给予你礼遇，上流社会的宴会与领主大厅通常为你敞开。',
    gold: 25,
    gear: <String>['华贵服饰', '家族印章戒指', '族谱卷轴'],
    sampleTraits: <String>['即便在泥泞地城里，我也要保持仪态与体面。', '我天生习惯发号施令，却也懂得承担保护弱者的责任。'],
    sampleIdeals: <String>['荣耀：家族姓氏的声誉比性命更重。', '责任：贵族享有特权，更该为领民遮风挡雨。'],
    sampleBonds: <String>['家族领地正被奸佞觊觎，我必须积攒声望与战力。', '我离家冒险是为了证明自己不靠姓氏也能成大事。'],
    sampleFlaws: <String>['我常在无意间把同伴当成可差遣的随从。', '我总以为世界上所有人都暗中嫉妒我的出身。'],
  ),
  Dnd5eBackgroundDef(
    id: 'outlander',
    name: '化外之民',
    summary: '成长于雪原荒林、与风雪和猛兽搏斗求生的游牧猎手',
    skills: <String>['athletics', 'survival'],
    extraLanguages: 1,
    tools: <String>['一种乐器'],
    featureName: '荒野流浪者',
    featureDesc: '你对地形、路标与地形走势拥有过目不忘的方向感，且每天可轻松为至多6人觅得淡水与食物。',
    gold: 10,
    gear: <String>['长杖', '捕兽夹', '狩猎战利品', '旅者服'],
    sampleTraits: <String>['我对高墙都市里的规矩一无所知，习惯直来直去。', '我像狼群一样护短，决不抛下同行的伙伴。'],
    sampleIdeals: <String>['荣誉：强者不欺弱者，狩猎只为生存而非虐杀。', '自然之道：四季更替自有律法，无人可逆。'],
    sampleBonds: <String>['我的部族遭到灭顶之灾，我是仅存的血脉见证人。', '荒野中有只异兽毁了我的家园，我终将找到它。'],
    sampleFlaws: <String>['面对麦酒与美食，我常毫无节制。', '我觉得城市人个个娇气又虚伪，很难信任他们。'],
  ),
  Dnd5eBackgroundDef(
    id: 'sage',
    name: '智者',
    summary: '终年埋首古籍、追寻失落知识与位面奥秘的学者',
    skills: <String>['arcana', 'history'],
    extraLanguages: 2,
    featureName: '学术求索',
    featureDesc: '当你不知道某项知识时，通常知道去哪座图书馆、档案馆或向哪位大学者查证。',
    gold: 10,
    gear: <String>['墨水瓶与羽毛笔', '小刀', '已故同僚的未解信件', '学者袍'],
    sampleTraits: <String>['我说话时总忍不住用冷僻术语，并且乐于给别人科普。', '见到古代石碑或破旧书籍，我会立刻停下脚步抄录。'],
    sampleIdeals: <String>['知识：追求真相的路上没有禁区。', '自我完善：人生的意义在于不断理解未知。'],
    sampleBonds: <String>['我穷尽一生寻找一座传说中的失落图书馆。', '我曾经写错一份危险法阵的注释，如今正弥补过失。'],
    sampleFlaws: <String>['我常常为了研究稀奇魔法而忘了考虑后果。', '在危机关头我有时会陷入过度的学术分析而错过时机。'],
  ),
  Dnd5eBackgroundDef(
    id: 'sailor',
    name: '水手',
    summary: '见惯惊涛骇浪、走遍港口码头的航海好手',
    skills: <String>['athletics', 'perception'],
    tools: <String>['领航工具', '水上载具'],
    featureName: '船员情谊',
    featureDesc: '你与同伴可在商船或海员处获得免费搭船航行的机会，作为交换在航程中搭把手干活。',
    gold: 10,
    gear: <String>['系缆铁刺', '50尺丝绳', '幸运符', '水手服'],
    sampleTraits: <String>['我说话带着浓重港口俚语，遇事习惯先看风向。', '只要手头有缆绳和朗姆酒，再恶劣的境况也能挺过去。'],
    sampleIdeals: <String>['自由：大海属于所有敢于扬帆的人。', '情义：风暴中拉住你手臂的兄弟永远可信。'],
    sampleBonds: <String>['我的旧船沉没于神秘海怪之手，我要找回幸存船长。', '我在某座港口藏着一笔只有我知道的秘密宝图。'],
    sampleFlaws: <String>['我一旦靠岸喝酒就容易与人起冲突。', '我迷信各种海上禁忌，看到乌鸦或特定日期会极度紧张。'],
  ),
  Dnd5eBackgroundDef(
    id: 'soldier',
    name: '士兵',
    summary: '久经沙场、熟悉军阵号令与武器保养的老兵',
    skills: <String>['athletics', 'intimidation'],
    tools: <String>['一套赌具', '陆地载具'],
    featureName: '军阶威望',
    featureDesc: '你在昔日军队及友好守备队中仍享有军衔认受度，可借调普通马匹、工具或进出营地。',
    gold: 10,
    gear: <String>['军阶徽章', '敌人掉落的战利品', '骨制骰子', '旅者服'],
    sampleTraits: <String>['我行事干脆利落，睡前必擦拭武器。', '我能用三句话让吵闹的新兵立刻闭嘴立正。'],
    sampleIdeals: <String>['大义：我挥剑是为了让平民安睡，而非追逐虚名。', '责任：命令既下，虽千万人吾往矣。'],
    sampleBonds: <String>['我仍保留着战死同袍的铭牌，誓要送回他的故乡。', '有人用一场出卖全连的伏击毁掉了我的军团。'],
    sampleFlaws: <String>['面对曾经交手过的宿敌，我常常丧失冷静。', '我宁可强攻也不愿费心周旋或撤退。'],
  ),
  Dnd5eBackgroundDef(
    id: 'urchin',
    name: '街头孤儿',
    summary: '在大城贫民窟夹缝求生、熟悉屋顶与暗巷捷径的灵巧少年',
    skills: <String>['sleight_of_hand', 'stealth'],
    tools: <String>['易容工具', '盗贼工具'],
    featureName: '都市秘径',
    featureDesc: '你熟悉城市街道与下水道捷径，在城内赶路或带领团队转移时速度翻倍。',
    gold: 10,
    gear: <String>['小刀', '家乡城市地图', '宠物鼠', '父母遗留的信物'],
    sampleTraits: <String>['我吃东西极快，总防着别人抢走盘子里的面包。', '我总是在口袋里攒着各种不起眼的小零件和绳结。'],
    sampleIdeals: <String>['互助：底层人只有互相拉一把才能活下去。', '改变：有朝一日，我要让没人再挨饿受冻。'],
    sampleBonds: <String>['城里曾收留过我的一位老乞丐神秘失踪了。', '我要为同样流浪的孤儿们攒下一笔安身立命的钱。'],
    sampleFlaws: <String>['只要看到食物或金币无人看管，我就难以自控。', '我不相信那些衣着光鲜的大人物的承诺。'],
  ),
];

const List<String> dnd5eAlignments = <String>[
  '守序善良',
  '中立善良',
  '混乱善良',
  '守序中立',
  '绝对中立',
  '混乱中立',
  '守序邪恶',
  '中立邪恶',
  '混乱邪恶',
];

class Dnd5eWeaponDef {
  const Dnd5eWeaponDef({
    required this.name,
    required this.category,
    required this.damage,
    required this.properties,
    this.finesse = false,
    this.ranged = false,
    this.martial = false,
    this.cost = '',
  });

  final String name;
  final String category;
  final String damage;
  final String properties;
  final bool finesse;
  final bool ranged;
  final bool martial;
  final String cost;
}

const List<Dnd5eWeaponDef> dnd5eWeapons = <Dnd5eWeaponDef>[
  // 简易近战
  Dnd5eWeaponDef(name: '木棒', category: '简易近战', damage: '1d4 钝击', properties: '轻型', cost: '1sp'),
  Dnd5eWeaponDef(name: '匕首', category: '简易近战', damage: '1d4 穿刺', properties: '灵巧、轻型、投掷 (20/60)', finesse: true, cost: '2gp'),
  Dnd5eWeaponDef(name: '手斧', category: '简易近战', damage: '1d6 挥砍', properties: '轻型、投掷 (20/60)', cost: '5gp'),
  Dnd5eWeaponDef(name: '标枪', category: '简易近战', damage: '1d6 穿刺', properties: '投掷 (30/120)', cost: '5sp'),
  Dnd5eWeaponDef(name: '轻锤', category: '简易近战', damage: '1d4 钝击', properties: '轻型、投掷 (20/60)', cost: '2gp'),
  Dnd5eWeaponDef(name: '硬头锤', category: '简易近战', damage: '1d6 钝击', properties: '—', cost: '5gp'),
  Dnd5eWeaponDef(name: '长棍', category: '简易近战', damage: '1d6 钝击', properties: '多用途 (1d8)', cost: '2sp'),
  Dnd5eWeaponDef(name: '矛', category: '简易近战', damage: '1d6 穿刺', properties: '投掷 (20/60)、多用途 (1d8)', cost: '1gp'),
  // 简易远程
  Dnd5eWeaponDef(name: '轻弩', category: '简易远程', damage: '1d8 穿刺', properties: '弹药 (80/320)、装填、双手', ranged: true, cost: '25gp'),
  Dnd5eWeaponDef(name: '飞镖', category: '简易远程', damage: '1d4 穿刺', properties: '灵巧、投掷 (20/60)', finesse: true, ranged: true, cost: '5cp'),
  Dnd5eWeaponDef(name: '短弓', category: '简易远程', damage: '1d6 穿刺', properties: '弹药 (80/320)、双手', ranged: true, cost: '25gp'),
  Dnd5eWeaponDef(name: '投石索', category: '简易远程', damage: '1d4 钝击', properties: '弹药 (30/120)', ranged: true, cost: '1sp'),
  // 军用近战
  Dnd5eWeaponDef(name: '战斧', category: '军用近战', damage: '1d8 挥砍', properties: '多用途 (1d10)', martial: true, cost: '10gp'),
  Dnd5eWeaponDef(name: '巨斧', category: '军用近战', damage: '1d12 挥砍', properties: '重型、双手', martial: true, cost: '30gp'),
  Dnd5eWeaponDef(name: '巨剑', category: '军用近战', damage: '2d6 挥砍', properties: '重型、双手', martial: true, cost: '50gp'),
  Dnd5eWeaponDef(name: '戟', category: '军用近战', damage: '1d10 挥砍', properties: '重型、触及、双手', martial: true, cost: '20gp'),
  Dnd5eWeaponDef(name: '长剑', category: '军用近战', damage: '1d8 挥砍', properties: '多用途 (1d10)', martial: true, cost: '15gp'),
  Dnd5eWeaponDef(name: '巨锤', category: '军用近战', damage: '2d6 钝击', properties: '重型、双手', martial: true, cost: '10gp'),
  Dnd5eWeaponDef(name: '长矛（长柄）', category: '军用近战', damage: '1d10 穿刺', properties: '重型、触及、双手', martial: true, cost: '5gp'),
  Dnd5eWeaponDef(name: '细剑', category: '军用近战', damage: '1d8 穿刺', properties: '灵巧', finesse: true, martial: true, cost: '25gp'),
  Dnd5eWeaponDef(name: '弯刀', category: '军用近战', damage: '1d6 挥砍', properties: '灵巧、轻型', finesse: true, martial: true, cost: '25gp'),
  Dnd5eWeaponDef(name: '短剑', category: '军用近战', damage: '1d6 穿刺', properties: '灵巧、轻型', finesse: true, martial: true, cost: '10gp'),
  Dnd5eWeaponDef(name: '战锤', category: '军用近战', damage: '1d8 钝击', properties: '多用途 (1d10)', martial: true, cost: '15gp'),
  Dnd5eWeaponDef(name: '长鞭', category: '军用近战', damage: '1d4 挥砍', properties: '灵巧、触及', finesse: true, martial: true, cost: '2gp'),
  // 军用远程
  Dnd5eWeaponDef(name: '手弩', category: '军用远程', damage: '1d6 穿刺', properties: '弹药 (30/120)、轻型、装填', ranged: true, martial: true, cost: '75gp'),
  Dnd5eWeaponDef(name: '重弩', category: '军用远程', damage: '1d10 穿刺', properties: '弹药 (100/400)、重型、装填、双手', ranged: true, martial: true, cost: '50gp'),
  Dnd5eWeaponDef(name: '长弓', category: '军用远程', damage: '1d8 穿刺', properties: '弹药 (150/600)、重型、双手', ranged: true, martial: true, cost: '50gp'),
];

class Dnd5eArmorDef {
  const Dnd5eArmorDef({
    required this.name,
    required this.category,
    required this.baseAc,
    required this.maxDex,
    this.strReq = 0,
    this.stealthDisadv = false,
    this.cost = '',
  });

  final String name;
  final String category;
  final int baseAc;
  /// -1 表示无上限（轻甲）；2 表示最多 +2（中甲）；0 表示不加敏捷（重甲）
  final int maxDex;
  final int strReq;
  final bool stealthDisadv;
  final String cost;
}

const List<Dnd5eArmorDef> dnd5eArmors = <Dnd5eArmorDef>[
  Dnd5eArmorDef(name: '布甲', category: '轻甲', baseAc: 11, maxDex: -1, stealthDisadv: true, cost: '5gp'),
  Dnd5eArmorDef(name: '皮甲', category: '轻甲', baseAc: 11, maxDex: -1, cost: '10gp'),
  Dnd5eArmorDef(name: '镶钉皮甲', category: '轻甲', baseAc: 12, maxDex: -1, cost: '45gp'),
  Dnd5eArmorDef(name: '兽皮甲', category: '中甲', baseAc: 12, maxDex: 2, cost: '10gp'),
  Dnd5eArmorDef(name: '链甲衫', category: '中甲', baseAc: 13, maxDex: 2, cost: '50gp'),
  Dnd5eArmorDef(name: '鳞甲', category: '中甲', baseAc: 14, maxDex: 2, stealthDisadv: true, cost: '50gp'),
  Dnd5eArmorDef(name: '胸甲', category: '中甲', baseAc: 14, maxDex: 2, cost: '400gp'),
  Dnd5eArmorDef(name: '半身板甲', category: '中甲', baseAc: 15, maxDex: 2, stealthDisadv: true, cost: '750gp'),
  Dnd5eArmorDef(name: '环甲', category: '重甲', baseAc: 14, maxDex: 0, stealthDisadv: true, cost: '30gp'),
  Dnd5eArmorDef(name: '链甲', category: '重甲', baseAc: 16, maxDex: 0, strReq: 13, stealthDisadv: true, cost: '75gp'),
  Dnd5eArmorDef(name: '板条甲', category: '重甲', baseAc: 17, maxDex: 0, strReq: 15, stealthDisadv: true, cost: '200gp'),
  Dnd5eArmorDef(name: '全身板甲', category: '重甲', baseAc: 18, maxDex: 0, strReq: 15, stealthDisadv: true, cost: '1500gp'),
];

class Dnd5ePackDef {
  const Dnd5ePackDef({required this.name, required this.items});
  final String name;
  final List<String> items;
}

const List<Dnd5ePackDef> dnd5ePacks = <Dnd5ePackDef>[
  Dnd5ePackDef(
    name: '探索者套组',
    items: <String>['背包', '铺盖', '野炊用具', '火绒盒', '10支火把', '10日口粮', '水袋', '50尺麻绳'],
  ),
  Dnd5ePackDef(
    name: '地城套组',
    items: <String>['背包', '撬棍', '铁锤', '10根岩钉', '10支火把', '火绒盒', '10日口粮', '水袋', '50尺麻绳'],
  ),
  Dnd5ePackDef(
    name: '学者套组',
    items: <String>['背包', '典籍', '墨水与羽毛笔', '10张羊皮纸', '小沙袋', '小刀'],
  ),
  Dnd5ePackDef(
    name: '祭司套组',
    items: <String>['背包', '毯子', '10根蜡烛', '火绒盒', '施舍盒', '2块香块', '香炉', '法衣', '2日口粮', '水袋'],
  ),
  Dnd5ePackDef(
    name: '盗贼套组',
    items: <String>['背包', '1000颗滚珠', '10尺细线', '小铃铛', '5根蜡烛', '撬棍', '铁锤', '10根岩钉', '遮光提灯', '2瓶灯油', '5日口粮', '火绒盒', '水袋', '50尺麻绳'],
  ),
  Dnd5ePackDef(
    name: '外交官套组',
    items: <String>['木箱', '2个卷轴盒', '精致礼服', '墨水与羽毛笔', '油灯', '2瓶灯油', '5张纸', '香水', '封蜡', '肥皂'],
  ),
  Dnd5ePackDef(
    name: '艺人套组',
    items: <String>['背包', '铺盖', '2套戏服', '5根蜡烛', '5日口粮', '水袋', '易容工具'],
  ),
];

const List<String> dnd5eQuickGear = <String>[
  '治疗药水 (2d4+2)',
  '火把',
  '50尺丝绳',
  '撬棍',
  '火绒盒',
  '盗贼工具',
  '圣徽 / 奥术法器',
  '法术书',
  '口粮（1日）',
  '水袋',
  '防寒斗篷',
  '铁蒺藜',
];

class Dnd5eSpellDef {
  const Dnd5eSpellDef({
    required this.id,
    required this.name,
    required this.level,
    required this.school,
    required this.classes,
    required this.desc,
  });

  final String id;
  final String name;
  /// 0 = 戏法，1..9 = 1..9环法术
  final int level;
  final String school;
  final List<String> classes;
  final String desc;
}

const List<Dnd5eSpellDef> dnd5eSpells = <Dnd5eSpellDef>[
  // 戏法（0环）
  Dnd5eSpellDef(id:'resistance',name:'提升抗力',level:0,school:'防护',classes:<String>['cleric','druid'],desc:'触碰自愿生物，专注至多1分钟，目标可为一次豁免加1d4。'),
  Dnd5eSpellDef(id:'spare_the_dying',name:'维生术',level:0,school:'死灵',classes:<String>['cleric'],desc:'触碰一名生命为0的活物，使其伤势稳定。对不死生物和构装生物无效。'),
  Dnd5eSpellDef(id:'druidcraft',name:'德鲁伊伎俩',level:0,school:'变化',classes:<String>['druid'],desc:'在30尺内创造微小自然现象、预示天气或点燃和熄灭小火源。'),
  Dnd5eSpellDef(id:'chill_touch',name:'冻寒之触',level:0,school:'死灵',classes:<String>['warlock','sorcerer','wizard'],desc:'120尺远程法术攻击，命中造成1d8黯蚀伤害，且目标在你下回合开始前不能恢复生命。'),
  Dnd5eSpellDef(id: 'fire_bolt', name: '火焰箭', level: 0, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '120尺远程法术攻击，造成 1d10 火焰伤害。'),
  Dnd5eSpellDef(id: 'eldritch_blast', name: '魔能爆', level: 0, school: '塑能', classes: <String>['warlock'], desc: '120尺远程法术攻击，造成 1d10 力场伤害。'),
  Dnd5eSpellDef(id: 'mage_hand', name: '法师之手', level: 0, school: '咒法', classes: <String>['bard', 'sorcerer', 'warlock', 'wizard'], desc: '30尺内召唤一只幽灵手，可隔空拿取或操纵轻物。'),
  Dnd5eSpellDef(id: 'prestidigitation', name: '魔法伎俩', level: 0, school: '变化', classes: <String>['bard', 'sorcerer', 'warlock', 'wizard'], desc: '制造微光、火花、清扫或调味等精巧小戏法。'),
  Dnd5eSpellDef(id: 'minor_illusion', name: '次级幻影', level: 0, school: '幻术', classes: <String>['bard', 'sorcerer', 'warlock', 'wizard'], desc: '30尺内制造短暂的静态图像或声音。'),
  Dnd5eSpellDef(id: 'light', name: '光亮术', level: 0, school: '塑能', classes: <String>['bard', 'cleric', 'sorcerer', 'wizard'], desc: '令触碰物体散发半径20尺明亮光照。'),
  Dnd5eSpellDef(id: 'sacred_flame', name: '圣火术', level: 0, school: '塑能', classes: <String>['cleric'], desc: '60尺内目标做敏捷豁免，失败受 1d8 光耀伤害，无视掩蔽。'),
  Dnd5eSpellDef(id: 'guidance', name: '神导术', level: 0, school: '预言', classes: <String>['cleric', 'druid'], desc: '专注：触碰目标1分钟内任意一次属性检定可额外 +1d4。'),
  Dnd5eSpellDef(id: 'thaumaturgy', name: '奇术', level: 0, school: '变化', classes: <String>['cleric'], desc: '放大嗓音、令火把变色、震颤门窗等神迹小征兆。'),
  Dnd5eSpellDef(id: 'vicious_mockery', name: '恶言相加', level: 0, school: '惑控', classes: <String>['bard'], desc: '60尺感知豁免，失败受 1d4 心灵伤害且下次攻击劣势。'),
  Dnd5eSpellDef(id: 'produce_flame', name: '燃火术', level: 0, school: '咒法', classes: <String>['druid'], desc: '掌心燃起照明火焰，也可投出造成 1d8 火焰伤害。'),
  Dnd5eSpellDef(id: 'shillelagh', name: '橡棍术', level: 0, school: '变化', classes: <String>['druid'], desc: '木棒或长棍改用感知加值攻击与伤害，伤害骰变为 1d8。'),
  Dnd5eSpellDef(id: 'ray_of_frost', name: '冷冻射线', level: 0, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '60尺远程法术攻击，造成 1d8 寒冷伤害并减速10尺。'),
  // 1环法术
  Dnd5eSpellDef(id: 'magic_missile', name: '魔法飞弹', level: 1, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '射出3枚必中力场飞弹，每枚造成 1d4+1 点伤害。'),
  Dnd5eSpellDef(id: 'shield', name: '护盾术', level: 1, school: '防护', classes: <String>['sorcerer', 'wizard'], desc: '反应：AC 临时 +5 直至下回合开始，并免疫魔法飞弹。'),
  Dnd5eSpellDef(id: 'mage_armor', name: '法师护甲', level: 1, school: '防护', classes: <String>['sorcerer', 'wizard'], desc: '8小时内未着甲目标基础 AC 变为 13 + 敏捷调整值。'),
  Dnd5eSpellDef(id: 'detect_magic', name: '侦测魔法', level: 1, school: '预言', classes: <String>['bard', 'cleric', 'druid', 'paladin', 'ranger', 'sorcerer', 'wizard'], desc: '仪式/专注：感知30尺内的魔法灵光与学派。'),
  Dnd5eSpellDef(id: 'sleep', name: '睡眠术', level: 1, school: '惑控', classes: <String>['bard', 'sorcerer', 'wizard'], desc: '掷 5d8，使20尺半径内总当前HP不超过总值的生物陷入昏睡。'),
  Dnd5eSpellDef(id: 'burning_hands', name: '燃烧之手', level: 1, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '15尺锥状火焰，敏捷豁免失败受 3d6 火焰伤害（成功减半）。'),
  Dnd5eSpellDef(id: 'find_familiar', name: '寻获魔宠', level: 1, school: '咒法', classes: <String>['wizard'], desc: '仪式：召唤一只可共享视觉与传递触碰法术的魔宠伙伴。'),
  Dnd5eSpellDef(id: 'healing_word', name: '治愈真言', level: 1, school: '塑能', classes: <String>['bard', 'cleric', 'druid'], desc: '附赠动作：60尺内生物回复 1d4+施法调整值 生命值。'),
  Dnd5eSpellDef(id: 'cure_wounds', name: '疗伤术', level: 1, school: '塑能', classes: <String>['bard', 'cleric', 'druid', 'paladin', 'ranger'], desc: '触碰生物回复 1d8+施法调整值 生命值。'),
  Dnd5eSpellDef(id: 'bless', name: '祝福术', level: 1, school: '惑控', classes: <String>['cleric', 'paladin'], desc: '专注：至多3名队友1分钟内攻击与豁免可额外 +1d4。'),
  Dnd5eSpellDef(id: 'guiding_bolt', name: '引导箭', level: 1, school: '塑能', classes: <String>['cleric'], desc: '120尺远程法术攻击，4d6 光耀伤害且下一次对该目标的攻击优势。'),
  Dnd5eSpellDef(id: 'faerie_fire', name: '妖火', level: 1, school: '塑能', classes: <String>['bard', 'druid'], desc: '专注：20尺立方内生物敏捷豁免，失败者显形且受攻击优势。'),
  Dnd5eSpellDef(id: 'entangle', name: '纠缠术', level: 1, school: '咒法', classes: <String>['druid'], desc: '专注：20尺方域内藤蔓纠缠敌人，力量豁免失败则束缚。'),
  Dnd5eSpellDef(id: 'hex', name: '脆弱诅咒', level: 1, school: '惑控', classes: <String>['warlock'], desc: '专注：附赠动作诅咒目标，命中额外 1d6 黯蚀伤害并使其一项属性检定劣势。'),
  Dnd5eSpellDef(id: 'armor_of_agathys', name: '艾嘉西斯之铠', level: 1, school: '防护', classes: <String>['warlock'], desc: '获得5点临时生命值，存在期间近战攻击者反受5点寒冷伤害。'),
  Dnd5eSpellDef(id: 'hunters_mark', name: '猎人印记', level: 1, school: '预言', classes: <String>['ranger'], desc: '专注：附赠动作标记猎物，武器命中额外 1d6 伤害且察觉/求生追踪优势。'),
  Dnd5eSpellDef(id: 'goodberry', name: '神莓术', level: 1, school: '变化', classes: <String>['druid', 'ranger'], desc: '制造至多10颗神莓，每颗吃下回 1 HP 并提供一日温饱。'),
  Dnd5eSpellDef(id: 'shield_of_faith', name: '虔诚护盾', level: 1, school: '防护', classes: <String>['cleric', 'paladin'], desc: '专注：附赠动作令60尺内一名生物 AC +2。'),
  Dnd5eSpellDef(id: 'thunderous_smite', name: '雷鸣斩', level: 1, school: '塑能', classes: <String>['paladin'], desc: '专注：附赠动作充能，下一次近战命中额外 2d6 雷鸣伤害并可击退倒地。'),
  Dnd5eSpellDef(id: 'charm_person', name: '魅惑人类', level: 1, school: '惑控', classes: <String>['bard', 'druid', 'sorcerer', 'warlock', 'wizard'], desc: '30尺类人生物感知豁免，失败则视你为友好熟人。'),
  // 2环法术（高等级可选）
  Dnd5eSpellDef(id: 'misty_step', name: '迷踪步', level: 2, school: '咒法', classes: <String>['sorcerer', 'warlock', 'wizard'], desc: '附赠动作瞬移至30尺内可见空位。'),
  Dnd5eSpellDef(id: 'hold_person', name: '定身术', level: 2, school: '惑控', classes: <String>['bard', 'cleric', 'druid', 'sorcerer', 'warlock', 'wizard'], desc: '专注：60尺类人生物感知豁免失败即陷入麻痹。'),
  Dnd5eSpellDef(id: 'spiritual_weapon', name: '灵体武器', level: 2, school: '塑能', classes: <String>['cleric'], desc: '附赠动作召唤不占专注的浮空武器攻击，造成 1d8+感知 力场伤害。'),
  Dnd5eSpellDef(id: 'pass_without_trace', name: '行动无踪', level: 2, school: '防护', classes: <String>['druid', 'ranger'], desc: '专注：30尺内全队隐匿检定 +10 且不留足迹。'),
  // 3环法术
  Dnd5eSpellDef(id: 'fireball', name: '火球术', level: 3, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '150尺内20尺半径爆燃，敏捷豁免失败受 8d6 火焰伤害（成功减半）。'),
  Dnd5eSpellDef(id: 'counterspell', name: '反制法术', level: 3, school: '防护', classes: <String>['sorcerer', 'warlock', 'wizard'], desc: '反应：打断60尺内正在施放的法术（3环及以下自动成功）。'),
  Dnd5eSpellDef(id: 'revivify', name: '回生术', level: 3, school: '死灵', classes: <String>['cleric', 'paladin'], desc: '触碰死亡未满1分钟的生物令其以 1 HP 复活。'),
  // 4环法术
  Dnd5eSpellDef(id: 'polymorph', name: '变形术', level: 4, school: '变化', classes: <String>['bard', 'druid', 'sorcerer', 'wizard'], desc: '专注：将60尺内一个生物变形为最强 CR 等同等级的野兽。'),
  Dnd5eSpellDef(id: 'dimension_door', name: '任意门', level: 4, school: '咒法', classes: <String>['bard', 'sorcerer', 'warlock', 'wizard'], desc: '在500尺内传送，可带走5尺内一名自愿且体型不大于你的生物。目的地被占据时传送失败，同行者和你各受4d6力场伤害。'),
  Dnd5eSpellDef(id: 'wall_of_fire', name: '火墙术', level: 4, school: '塑能', classes: <String>['druid', 'sorcerer', 'wizard'], desc: '专注：60尺长20尺高的火墙，穿越或停留在墙内受 5d8 火焰伤害。'),
  Dnd5eSpellDef(id: 'ice_storm', name: '冰风暴', level: 4, school: '塑能', classes: <String>['druid', 'sorcerer', 'wizard'], desc: '300尺内20尺圆柱冰雹，敏捷豁免失败受 2d8 钝击+4d6 寒冷伤害。'),
  Dnd5eSpellDef(id: 'greater_invisibility', name: '高等隐形术', level: 4, school: '幻术', classes: <String>['bard', 'sorcerer', 'wizard'], desc: '专注：触碰一名生物隐形至法术结束，攻击与施法不终止。'),
  Dnd5eSpellDef(id: 'guardian_of_faith', name: '信仰守卫', level: 4, school: '咒法', classes: <String>['cleric'], desc: '30尺内空位召唤守卫，持续8小时，无需专注。敌对生物在一回合内首次移动到距守卫10尺内时作敏捷豁免，失败受20点光耀伤害，成功减半。累计造成60点即消失。'),
  Dnd5eSpellDef(id: 'freedom_of_movement', name: '行动自如', level: 4, school: '防护', classes: <String>['bard', 'cleric', 'druid', 'ranger'], desc: '触碰生物1小时内无视困难地形、麻痹与束缚。'),
  // 5环法术
  Dnd5eSpellDef(id: 'cone_of_cold', name: '寒冰锥', level: 5, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '60尺锥状寒气，体质豁免失败受 8d8 寒冷伤害（成功减半）。'),
  Dnd5eSpellDef(id: 'flame_strike', name: '焰击术', level: 5, school: '塑能', classes: <String>['cleric'], desc: '60尺内半径10尺、高40尺的柱形区域，敏捷豁免失败受4d6火焰和4d6光耀伤害，成功减半。'),
  Dnd5eSpellDef(id: 'mass_cure_wounds', name: '群体疗伤术', level: 5, school: '塑能', classes: <String>['bard', 'cleric', 'druid'], desc: '60尺内选一点，其30尺半径内至多6名生物各恢复3d8加施法属性调整值的生命。对不死生物与构装生物无效。'),
  Dnd5eSpellDef(id: 'hold_monster', name: '怪物定身术', level: 5, school: '惑控', classes: <String>['bard', 'sorcerer', 'warlock', 'wizard'], desc: '专注：60尺内生物感知豁免失败即麻痹。'),
  Dnd5eSpellDef(id: 'wall_of_force', name: '力场墙', level: 5, school: '塑能', classes: <String>['wizard'], desc: '专注：创造可塑形的透明力场墙，持续10分钟。'),
  Dnd5eSpellDef(id: 'greater_restoration', name: '高等复原术', level: 5, school: '防护', classes: <String>['bard', 'cleric', 'druid'], desc: '触碰并消耗价值至少100金币的钻石粉。降低一级力竭，或解除一项魅惑、石化、诅咒、单项属性降低或生命上限降低效果。'),
  // 6环法术
  Dnd5eSpellDef(id: 'chain_lightning', name: '连锁闪电', level: 6, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '150尺主目标后弹射最多3个目标，各灵敏豁免受 10d8 闪电伤害。'),
  Dnd5eSpellDef(id: 'disintegrate', name: '解离术', level: 6, school: '变化', classes: <String>['sorcerer', 'wizard'], desc: '60尺内的生物作敏捷豁免，失败受10d6+40力场伤害。若伤害结算后仍为0生命则化为尘埃。物体与力场另判。'),
  Dnd5eSpellDef(id: 'heal', name: '治愈术', level: 6, school: '塑能', classes: <String>['cleric', 'druid'], desc: '60尺内生物回复 70 HP 并治愈目盲、耳聋与疾病。'),
  Dnd5eSpellDef(id: 'mass_suggestion', name: '群体暗示', level: 6, school: '惑控', classes: <String>['bard', 'sorcerer', 'warlock', 'wizard'], desc: '60尺内至多12名能听懂且可被魅惑的目标作感知豁免。失败则遵循同一合理建议。基础持续24小时，无需专注。'),
  Dnd5eSpellDef(id: 'circle_of_death', name: '死亡法阵', level: 6, school: '死灵', classes: <String>['sorcerer', 'wizard'], desc: '150尺内选一点，半径60尺球形区域内的生物作体质豁免。失败受8d6黯蚀伤害，成功减半。'),
  Dnd5eSpellDef(id: 'true_seeing', name: '真实视觉', level: 6, school: '预言', classes: <String>['bard', 'cleric', 'sorcerer', 'warlock', 'wizard'], desc: '1小时内看见隐形的真实形态、以太与魔法暗门。'),
  // 7环法术
  Dnd5eSpellDef(id: 'fire_storm', name: '火焰风暴', level: 7, school: '塑能', classes: <String>['druid', 'sorcerer', 'wizard'], desc: '150尺内十个10尺立方区域爆燃，敏捷豁免失败受 7d10 火焰伤害。'),
  Dnd5eSpellDef(id: 'teleport', name: '传送术', level: 7, school: '咒法', classes: <String>['bard', 'sorcerer', 'wizard'], desc: '将你与至多8名自愿生物传送至位面内任意知名地点。'),
  Dnd5eSpellDef(id: 'plane_shift', name: '位面旅行', level: 7, school: '咒法', classes: <String>['cleric', 'druid', 'sorcerer', 'warlock', 'wizard'], desc: '将至多8名牵手生物送往另一个存在位面。'),
  Dnd5eSpellDef(id: 'divine_word', name: '神圣誓词', level: 7, school: '塑能', classes: <String>['cleric'], desc: '30尺内按当前HP区间使敌人目盲、震慑或即死。'),
  // 8环法术
  Dnd5eSpellDef(id: 'sunburst', name: '阳炎爆', level: 8, school: '塑能', classes: <String>['cleric', 'druid', 'sorcerer', 'wizard'], desc: '150尺内60尺半径强光，体质豁免失败受 12d6 光耀伤害且目盲。'),
  Dnd5eSpellDef(id: 'earthquake', name: '地震术', level: 8, school: '变化', classes: <String>['cleric', 'druid', 'sorcerer'], desc: '专注：500尺内100尺半径震动，造成坍塌、裂缝与倒地。'),
  Dnd5eSpellDef(id: 'mind_blank', name: '心灵屏障', level: 8, school: '防护', classes: <String>['bard', 'wizard'], desc: '24小时内免疫心灵伤害、读心与探知，智力魅力豁免优势。'),
  Dnd5eSpellDef(id: 'holy_aura', name: '圣洁灵光', level: 8, school: '防护', classes: <String>['cleric'], desc: '专注至多1分钟。施法时选定30尺内的生物，其豁免有优势，针对它们的攻击有劣势。邪魔或不死生物近战命中受益者后须作体质豁免，失败则目盲至法术结束。'),
  // 9环法术
  Dnd5eSpellDef(id: 'wish', name: '许愿术', level: 9, school: '咒法', classes: <String>['sorcerer', 'wizard'], desc: '改变现实的最强法术，可复制任意8环以下法术或实现一个愿望。'),
  Dnd5eSpellDef(id: 'time_stop', name: '时间停止', level: 9, school: '变化', classes: <String>['sorcerer', 'wizard'], desc: '令时间停止，连续进行 1d4+1 回合行动后时间恢复。'),
  Dnd5eSpellDef(id: 'meteor_swarm', name: '陨石爆', level: 9, school: '塑能', classes: <String>['sorcerer', 'wizard'], desc: '1英里内选四个可见点，各产生半径40尺球形区域。敏捷豁免失败受20d6火焰和20d6钝击伤害，成功减半。同一生物只结算一次。'),
  Dnd5eSpellDef(id: 'mass_heal', name: '群体治愈术', level: 9, school: '塑能', classes: <String>['cleric'], desc: '将总计最多700点治疗量分配给60尺内任意数量的可见生物，同时治愈疾病、目盲与耳聋。对不死生物与构装生物无效。'),
  Dnd5eSpellDef(id: 'power_word_kill', name: '律令死亡', level: 9, school: '惑控', classes: <String>['bard', 'sorcerer', 'warlock', 'wizard'], desc: '一个当前生命值≤100的生物立即死亡，无需豁免。'),
];

/// 全施法者每级法术位表（Lv 1..20 → 1..9环槽数）
const Map<int, Map<int, int>> dnd5eFullCasterSlots = <int, Map<int, int>>{
  1: <int, int>{1: 2},
  2: <int, int>{1: 3},
  3: <int, int>{1: 4, 2: 2},
  4: <int, int>{1: 4, 2: 3},
  5: <int, int>{1: 4, 2: 3, 3: 2},
  6: <int, int>{1: 4, 2: 3, 3: 3},
  7: <int, int>{1: 4, 2: 3, 3: 3, 4: 1},
  8: <int, int>{1: 4, 2: 3, 3: 3, 4: 2},
  9: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 1},
  10: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2},
  11: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2, 6: 1},
  12: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2, 6: 1},
  13: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2, 6: 1, 7: 1},
  14: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2, 6: 1, 7: 1},
  15: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2, 6: 1, 7: 1, 8: 1},
  16: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2, 6: 1, 7: 1, 8: 1},
  17: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 2, 6: 1, 7: 1, 8: 1, 9: 1},
  18: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 3, 6: 1, 7: 1, 8: 1, 9: 1},
  19: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 3, 6: 2, 7: 1, 8: 1, 9: 1},
  20: <int, int>{1: 4, 2: 3, 3: 3, 4: 3, 5: 3, 6: 2, 7: 2, 8: 1, 9: 1},
};

const List<String> dnd5eAllLanguages = <String>[
  '通用语',
  '精灵语',
  '矮人语',
  '半身人语',
  '巨人语',
  '侏儒语',
  '地精语',
  '兽人语',
  '龙语',
  '炼狱语',
  '深渊语',
  '天界语',
  '木族语',
  '幽暗地域通用语',
];

class Dnd5eCampaignFlavor {
  const Dnd5eCampaignFlavor({
    required this.id,
    required this.label,
    required this.desc,
  });

  final String id;
  final String label;
  final String desc;
}

const List<Dnd5eCampaignFlavor> dnd5eCampaignFlavors = <Dnd5eCampaignFlavor>[
  Dnd5eCampaignFlavor(
    id: 'forgotten_realms',
    label: '被遗忘的国度（经典剑与魔法）',
    desc: '博德之门、深水城、无冬城与剑湾冒险',
  ),
  Dnd5eCampaignFlavor(
    id: 'eberron',
    label: '艾伯伦（魔导朋克奇幻）',
    desc: '飞艇、魔法铁路、战俑与龙纹家族',
  ),
  Dnd5eCampaignFlavor(
    id: 'ravenloft',
    label: '鸦阁（哥特恐怖奇幻）',
    desc: '迷雾笼罩、不死领主与绝望求生',
  ),
  Dnd5eCampaignFlavor(
    id: 'greyhawk',
    label: '灰鹰 / 地下城探索',
    desc: '古老地城、宝藏猎人与经典冒险',
  ),
];

/// 按种族/风味提供的奇幻姓名池（纯本地离线兜底与随机用）
const List<String> dnd5eFantasyNames = <String>[
  '艾拉瑞克·晨星',
  '瑟琳娜·银叶',
  '索林·铁锤',
  '米洛·茶叶袋',
  '凯尔·焰鳞',
  '格罗姆·断牙',
  '莉莉丝·夜影',
  '菲利克斯·齿轮',
  '莱昂·守望者',
  '艾琳·微风',
  '加雷斯·霜刃',
  '维拉·星语',
  '巴林·石盾',
  '诺拉·轻步',
  '卡斯帕·鸦羽',
  '伊芙琳·圣歌',
  '托尔·雷鸣',
  '西尔维娅·月影',
  '奥利弗·灵巧',
  '玛丽亚·红袍',
  '罗兰·破晓',
  '蒂法尼·火花',
  '布兰登·灰狼',
  '艾薇·绿荫',
];

// -------- 查找辅助函数 --------

/// 职业随等级解锁的职业特性（1 级特性仍放在各职业 features 里）。
const Map<String, List<Dnd5eTraitDef>> dnd5eClassFeatureTable =
    <String, List<Dnd5eTraitDef>>{
  'barbarian': <Dnd5eTraitDef>[
    Dnd5eTraitDef('鲁莽攻击', '近战力量攻击可选择取得优势，但直到下回合开始对你的攻击检定也具有优势。', level: 2),
    Dnd5eTraitDef('危险感知', '对抗可见的陷阱或法术等敏捷豁免时具有优势。', level: 2),
    Dnd5eTraitDef('原初道途', '3级选择一条原初道途（狂战士道途/图腾勇士道途）。', level: 3),
    Dnd5eTraitDef('额外攻击', '攻击动作可进行两次武器攻击。', level: 5),
    Dnd5eTraitDef('快速移动', '未穿重甲时速度 +10 尺。', level: 5),
    Dnd5eTraitDef('野性直觉', '先攻检定具有优势。', level: 7),
    Dnd5eTraitDef('凶蛮重击', '近战攻击重击额外掷一颗武器伤害骰。', level: 9),
    Dnd5eTraitDef('不屈狂暴', '狂暴时降至0且未立即死亡可作体质豁免，成功留1点生命。初始DC10，每次使用后加5，短休或长休后重置。', level: 11),
    Dnd5eTraitDef('凶蛮重击（2）', '重击额外武器伤害骰增至两颗。', level: 13),
    Dnd5eTraitDef('持久狂暴', '只会因昏迷或主动结束而提前停止狂暴。', level: 15),
    Dnd5eTraitDef('凶蛮重击（3）', '重击额外武器伤害骰增至三颗。', level: 17),
    Dnd5eTraitDef('原始冠军', '力量与体质各 +4，上限 24。', level: 20),
  ],
  'bard': <Dnd5eTraitDef>[
    Dnd5eTraitDef('万事通', '未加熟练加值的属性检定加一半熟练加值，向下取整，包含先攻。', level: 2),
    Dnd5eTraitDef('专精', '选择两项已熟练技能，使熟练加值翻倍。', level: 3),
    Dnd5eTraitDef('专精（追加）', '再选择两项已熟练技能获得专精。', level: 10),
    Dnd5eTraitDef('诗人学院', '3级选择一所诗人学院（逸闻学院/勇气学院）。', level: 3),
    Dnd5eTraitDef('激励之源', '短休即可恢复所有诗人激励次数。', level: 5),
    Dnd5eTraitDef('激励提升', '诗人激励骰变为 d8。', level: 5),
    Dnd5eTraitDef('反魅惑', '用动作表演至下回合结束。30尺内能听到的自己和友方对魅惑、恐慌的豁免有优势。', level: 6),
    Dnd5eTraitDef('激励提升', '诗人激励骰变为 d10。', level: 10),
    Dnd5eTraitDef('激励提升', '诗人激励骰变为 d12。', level: 15),
    Dnd5eTraitDef('卓越激励', '掷先攻时若诗人激励已耗尽，恢复一次。', level: 20),
  ],
  'cleric': <Dnd5eTraitDef>[
    Dnd5eTraitDef('引导神力', '引导神力，消耗一次使用次数驱散亡灵。', level: 2),
    Dnd5eTraitDef('驱散亡灵', '引导神力：30尺内亡灵感知豁免，失败则被驱散 1 分钟。', level: 2),
    Dnd5eTraitDef('摧毁亡灵', '驱散豁免失败且挑战等级不高于1/2的亡灵被摧毁。', level: 5),
    Dnd5eTraitDef('摧毁亡灵（CR1）', '摧毁阈值提高到挑战等级1。', level: 8),
    Dnd5eTraitDef('摧毁亡灵（CR2）', '摧毁阈值提高到挑战等级2。', level: 11),
    Dnd5eTraitDef('摧毁亡灵（CR3）', '摧毁阈值提高到挑战等级3。', level: 14),
    Dnd5eTraitDef('摧毁亡灵（CR4）', '摧毁阈值提高到挑战等级4。', level: 17),
    Dnd5eTraitDef('领域特性', '按领域获得神圣打击或强力施法等特性，伤害类型依领域而定。', level: 8),
    Dnd5eTraitDef('神圣干预', '用动作祈求神助，百分骰不高于牧师等级则成功。成功后等待7天，失败则长休后可重试。', level: 10),
    Dnd5eTraitDef('领域伤害提升', '仅已获得神圣打击的领域将额外伤害提高到2d8。', level: 14),
    Dnd5eTraitDef('领域特性（高阶）', '获得所选领域的17级特性。', level: 17),
    Dnd5eTraitDef('神圣干预成功', '神圣干预不再有失败几率。', level: 20),
  ],
  'druid': <Dnd5eTraitDef>[
    Dnd5eTraitDef('德鲁伊结社', '2级选择大地结社或月亮结社。', level: 2),
    Dnd5eTraitDef('荒野形态', '以动作变为熟悉的野兽形态，每短休可用两次。', level: 2),
    Dnd5eTraitDef('荒野形态强化', '荒野形态下可变成挑战等级更高的野兽。', level: 4),
    Dnd5eTraitDef('荒野形态（飞行）', '一般上限提高至挑战等级1，解除飞行限制。月亮结社另按结社规则。', level: 8),
    Dnd5eTraitDef('德鲁伊语', '掌握德鲁伊秘密语言。', level: 1),
    Dnd5eTraitDef('兽形施法', '荒野形态可完成德鲁伊法术的言语和姿势成分，仍不能提供材料。', level: 18),
    Dnd5eTraitDef('不老身躯', '每经过10年只衰老1岁。', level: 18),
    Dnd5eTraitDef('大德鲁伊', '不限次数使用荒野形态，且可施放部分法术。', level: 20),
  ],
  'fighter': <Dnd5eTraitDef>[
    Dnd5eTraitDef('动作如潮', '短期内再获得一个额外动作，短休或长休后可再次使用。', level: 2),
    Dnd5eTraitDef('武术范型', '3级选择武者范型（勇士/战策大师/奥法骑士）。', level: 3),
    Dnd5eTraitDef('属性值提升', '可让一项属性 +2 或两项属性各 +1。', level: 4),
    Dnd5eTraitDef('额外攻击', '攻击动作可进行两次武器攻击。', level: 5),
    Dnd5eTraitDef('不屈', '豁免失败时，可重掷一次（每次长休一次）。', level: 9),
    Dnd5eTraitDef('额外攻击（2）', '攻击动作可进行三次武器攻击。', level: 11),
    Dnd5eTraitDef('不屈（2）', '每长休可用两次。', level: 13),
    Dnd5eTraitDef('不屈（3）', '每长休可用三次。', level: 17),
    Dnd5eTraitDef('动作如潮（2）', '每短休或长休可用两次，同一回合仅能用一次。', level: 17),
    Dnd5eTraitDef('四重攻击', '攻击动作可进行四次武器攻击。', level: 20),
  ],
  'monk': <Dnd5eTraitDef>[
    Dnd5eTraitDef('气', '获得相当于武僧等级的「气」点数，可施展气功。', level: 2),
    Dnd5eTraitDef('无甲移动', '不穿甲、不持盾时速度增加10尺，6、10、14、18级各再增加5尺。', level: 2),
    Dnd5eTraitDef('宗派', '3级选择武僧宗派（散打宗/暗影宗/四象宗）。', level: 3),
    Dnd5eTraitDef('轻身落地', '从高处坠落时可用反应减去坠落伤害。', level: 4),
    Dnd5eTraitDef('额外攻击', '攻击动作可进行两次武器攻击。', level: 5),
    Dnd5eTraitDef('震慑拳', '消耗 1 点气：命中后目标体质豁免，失败则震慑。', level: 5),
    Dnd5eTraitDef('真气化劲', '气功攻击可穿过非魔法抗性。', level: 6),
    Dnd5eTraitDef('闪避', '若某效果允许敏捷豁免成功减半伤害，改为成功免伤、失败减半。', level: 7),
    Dnd5eTraitDef('无甲移动（地形）', '在自己的回合内移动时可沿垂直面或水面行进，停止移动时仍会坠落。', level: 9),
    Dnd5eTraitDef('百病不侵', '免疫疾病与毒素。', level: 10),
    Dnd5eTraitDef('日月之语', '理解所有口语，懂得至少一种语言的生物也能听懂你的话。', level: 13),
    Dnd5eTraitDef('金刚魂', '熟练所有豁免。豁免失败时可花1点气重掷并使用新结果。', level: 14),
    Dnd5eTraitDef('不老身躯', '不再因年老而衰弱。', level: 15),
    Dnd5eTraitDef('空灵体', '花4点气以动作隐形1分钟，获得除力场外的伤害抗性。另可花8点气仅对自己施展星界投影。', level: 18),
    Dnd5eTraitDef('完美自我', '掷先攻时若气已耗尽，恢复4点气。', level: 20),
  ],
  'paladin': <Dnd5eTraitDef>[
    Dnd5eTraitDef('战斗风格', '2级获得一项战斗风格。', level: 2),
    Dnd5eTraitDef('施法', '2级起获得圣武士施法能力。', level: 2),
    Dnd5eTraitDef('神圣誓言', '3级选择一项神圣誓言（奉献/古贤/复仇）。', level: 3),
    Dnd5eTraitDef('额外攻击', '攻击动作可进行两次武器攻击。', level: 5),
    Dnd5eTraitDef('守护灵光', '10尺内队友及自身所有豁免获得魅力调整值加值。', level: 6),
    Dnd5eTraitDef('勇气灵光', '10尺内队友及自身免疫恐慌。', level: 10),
    Dnd5eTraitDef('强化神圣打击', '近战武器命中可额外造成 1d8 光耀伤害。', level: 11),
    Dnd5eTraitDef('净化之触', '用动作结束自身或触碰的自愿生物身上的一个法术。每长休可用魅力调整值次，至少一次。', level: 14),
    Dnd5eTraitDef('誓言终极特性', '按所选神圣誓言获得20级特性。', level: 20),
  ],
  'ranger': <Dnd5eTraitDef>[
    Dnd5eTraitDef('战斗风格', '2级获得一项战斗风格。', level: 2),
    Dnd5eTraitDef('施法', '2级起获得游侠施法能力。', level: 2),
    Dnd5eTraitDef('游侠范型', '3级选择游侠范型（猎人/驯兽师）。', level: 3),
    Dnd5eTraitDef('额外攻击', '攻击动作可进行两次武器攻击。', level: 5),
    Dnd5eTraitDef('大地行者', '非魔法困难地形不额外耗费移动力，无害穿行非魔法植物，抵抗魔法植物限制移动时豁免有优势。', level: 8),
    Dnd5eTraitDef('遁于众目', '用1分钟以自然材料伪装，贴靠足够大小的固体表面躲藏时隐匿加10。移动、动作或反应会破坏伪装。', level: 10),
    Dnd5eTraitDef('消失', '可在自己回合以附赠动作躲藏。除非主动留痕，无法被非魔法手段追踪。', level: 14),
    Dnd5eTraitDef('屠灭宿敌', '自己每回合一次，对宿敌的攻击检定或伤害掷骰可加感知调整值，须在结算前决定。', level: 20),
  ],
  'rogue': <Dnd5eTraitDef>[
    Dnd5eTraitDef('灵巧动作', '每回合可用附赠动作进行疾走、撤离或躲藏。', level: 2),
    Dnd5eTraitDef('游荡者范型', '3级选择游荡者范型（窃贼/刺客/诡术师）。', level: 3),
    Dnd5eTraitDef('直觉闪避', '受攻击命中时可反应减半伤害。', level: 5),
    Dnd5eTraitDef('专精（追加）', '再选择两项已有熟练的技能或盗贼工具获得专精。', level: 6),
    Dnd5eTraitDef('闪避', '仅对于敏捷豁免成功可减半伤害的效果，改为成功免伤、失败减半。', level: 7),
    Dnd5eTraitDef('可靠才能', '进行能加入熟练加值的属性检定时，d20低于10可按10处理。', level: 11),
    Dnd5eTraitDef('心智灵敏', '获得感知豁免熟练。', level: 15),
    Dnd5eTraitDef('幸运一击', '将射程内失手攻击改为命中，或将失败的属性检定骰面视为20。短休或长休后恢复。', level: 20),
  ],
  'sorcerer': <Dnd5eTraitDef>[
    Dnd5eTraitDef('术法点', '拥有术法点，可用于制作法术位或发动超魔法。', level: 2),
    Dnd5eTraitDef('超魔法', '消耗术法点强化法术效果。', level: 3),
    Dnd5eTraitDef('术法起源进阶', '获得所选起源的6级特性。', level: 6),
    Dnd5eTraitDef('起源特性', '获得所选起源的14级特性。', level: 14),
    Dnd5eTraitDef('超魔法追加', '再学会一种超魔法。', level: 10),
    Dnd5eTraitDef('超魔法追加', '再学会一种超魔法。', level: 17),
    Dnd5eTraitDef('起源特性', '获得所选起源的18级特性。', level: 18),
    Dnd5eTraitDef('术法复生', '完成短休时恢复4点已消耗的术法点。', level: 20),
  ],
  'warlock': <Dnd5eTraitDef>[
    Dnd5eTraitDef('魔能祈唤', '2级起获得魔能祈唤能力。', level: 2),
    Dnd5eTraitDef('契约恩泽', '3级选择契约恩泽（链/刃/书）。', level: 3),
    Dnd5eTraitDef('魔能', '5级起获得更多魔能祈唤。', level: 5),
    Dnd5eTraitDef('秘法', '11级起获得秘法奥秘。', level: 11),
    Dnd5eTraitDef('魔能宗师', '用1分钟祈求宗主恢复已消耗的契约魔法法术位，长休后才能再次使用。', level: 20),
  ],
  'wizard': <Dnd5eTraitDef>[
    Dnd5eTraitDef('奥术传统', '2级选择奥术传统（塑能/防护/预言学派）。', level: 2),
    Dnd5eTraitDef('法术书', '初始收录六个一环法师法术。以后每升一级免费加入两个可学环阶的法师法术，另外抄录依规则消耗时间和金钱。', level: 1),
    Dnd5eTraitDef('法术精通', '从书中各选一个一环与二环法师法术。已准备时可按最低环阶免法术位施放，升环仍消耗法术位。', level: 18),
    Dnd5eTraitDef('招牌法术', '从书中选两个三环法术，始终准备且不占准备数量。各可按三环免费施放一次，短休或长休后恢复。', level: 20),
  ],
};

/// 子职的专属职业特性（按 "classId:subclassId" 键）。
const Map<String, List<Dnd5eTraitDef>> dnd5eSubclassFeatureTable =
    <String, List<Dnd5eTraitDef>>{
  'wizard:abjuration': <Dnd5eTraitDef>[
    Dnd5eTraitDef('奥术守御', '2级起，施放防护系法术时产生拥有 2×法师等级+智力调整值生命值的奥术守御护盾。', level: 2),
    Dnd5eTraitDef('投射守御', '6级起，当你看见 30 尺内另一生物受到伤害时，可用反应让奥术守御的护盾承受该伤害，且不占用法术位。', level: 6),
    Dnd5eTraitDef('强化守御', '施展需要属性检定的防护系法术时，该检定加入熟练加值。', level: 10),
    Dnd5eTraitDef('法术抗性', '对法术的豁免具有优势，并对法术伤害具有抗性。', level: 14),
  ],
  'wizard:evocation': <Dnd5eTraitDef>[
    Dnd5eTraitDef('塑能学派', '2级起，施展塑能系法术时可避开盟友，避免误伤。', level: 2),
    Dnd5eTraitDef('强力戏法', '伤害戏法的目标豁免成功时仍受一半伤害，其他效果不生效。', level: 6),
    Dnd5eTraitDef('强化塑能', '法师塑能法术的一次伤害掷骰加智力调整值。', level: 10),
  ],
  'wizard:divination': <Dnd5eTraitDef>[
    Dnd5eTraitDef('预兆', '2级起，预知未来，可提前掷出两颗 d20 替换检定结果。', level: 2),
  ],
  'fighter:champion': <Dnd5eTraitDef>[
    Dnd5eTraitDef('强化重击', '3级起，武器攻击重击范围扩大至 19-20。', level: 3),
    Dnd5eTraitDef('运动健将', '未加熟练加值的力量、敏捷、体质检定加一半熟练加值，向上取整，助跑跳远增加力量调整值尺。', level: 7),
  ],
  'cleric:life': <Dnd5eTraitDef>[
    Dnd5eTraitDef('生命领域法术', '1级起，生命领域法术总是已准备。', level: 1),
    Dnd5eTraitDef('祝福医者', '施展一环或更高法术为他人恢复生命时，自身恢复2加法术环阶的生命。', level: 6),
  ],
  'sorcerer:draconic': <Dnd5eTraitDef>[
    Dnd5eTraitDef('龙族血脉', '1级起，未着甲时 AC = 13 + 敏捷调整值。', level: 1),
    Dnd5eTraitDef('元素亲和', '6级起，与龙族血脉元素相同的法术造成额外伤害。', level: 6),
  ],
  'warlock:fiend': <Dnd5eTraitDef>[
    Dnd5eTraitDef('黑暗者赐福', '1级起，击杀敌人时获得魅力调整值+等级点临时生命值。', level: 1),
  ],
};

Dnd5eRaceDef? dnd5eRaceById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final r in dnd5eRaces) {
    if (r.id == id) return r;
  }
  return null;
}

Dnd5eSubraceDef? dnd5eSubraceById(Dnd5eRaceDef? race, String? subId) {
  if (race == null || subId == null || subId.isEmpty) return null;
  for (final sr in race.subraces) {
    if (sr.id == subId) return sr;
  }
  return null;
}

Dnd5eClassDef? dnd5eClassById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final c in dnd5eClasses) {
    if (c.id == id) return c;
  }
  return null;
}

Dnd5eBackgroundDef? dnd5eBackgroundById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final b in dnd5eBackgrounds) {
    if (b.id == id) return b;
  }
  return null;
}

Dnd5eSkillDef? dnd5eSkillById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final s in dnd5eSkills) {
    if (s.id == id) return s;
  }
  return null;
}

Dnd5eWeaponDef? dnd5eWeaponByName(String? name) {
  if (name == null || name.isEmpty) return null;
  for (final w in dnd5eWeapons) {
    if (w.name == name) return w;
  }
  return null;
}

Dnd5eArmorDef? dnd5eArmorByName(String? name) {
  if (name == null || name.isEmpty) return null;
  for (final a in dnd5eArmors) {
    if (a.name == name) return a;
  }
  return null;
}

Dnd5eSpellDef? dnd5eSpellById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final sp in dnd5eSpells) {
    if (sp.id == id) return sp;
  }
  return null;
}

String dnd5eAbilityName(String key) {
  for (final a in dnd5eAbilities) {
    if (a.key == key) return a.name;
  }
  return key.toUpperCase();
}

String dnd5eAbilityAbbr(String key) {
  for (final a in dnd5eAbilities) {
    if (a.key == key) return a.abbr;
  }
  return key.toUpperCase();
}
