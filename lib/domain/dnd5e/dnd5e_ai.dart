// ============================================================
// dnd5e_ai.dart — D&D 5e AI 车卡的「纯」部分：提示词 / profile 清洗
//
// 纯 Dart，零 Flutter / 零 IO 依赖。
// 核心不变式与 CoC7 一致：
//   AI 负责「种族/职业/背景/阵营/姓名/性格/故事」等创意与设定选择，
//   所有规则数值（调整值、HP、AC、熟练加值、技能加值、武器攻击、法术位）
//   一律由本地 dnd5e_rules / dnd5e_gen 规则引擎计算并兜底。
// ============================================================

import '../character.dart';
import '../js_compat.dart';
import 'dnd5e_data.dart';
import 'dnd5e_gen.dart';

const List<String> _dnd5eSystemPromptLines = <String>[
  '你是一位资深的《龙与地下城》第五版（D&D 5e）地下城主（DM），擅长把玩家一句',
  '简短的灵感扩写成一位立体鲜活、严格符合 5e 玩家手册（PHB）规则的冒险者。',
  '',
  '你的输出必须是**一个 JSON 对象**，从第一个字符 { 到最后一个字符 } 为止，',
  '不要输出任何解释、前后缀、Markdown 代码块围栏或注释。',
  '所有文本字段一律使用简体中文，姓名与故事须贴合剑与魔法奇幻世界观。',
];

final String dnd5eAiSystemPrompt = _dnd5eSystemPromptLines.join('\n');

const List<String> dnd5eAiExamples = <String>[
  '一个曾是城卫队长的轻足半身人游荡者，嘴硬心软，随身带着一把刻着徽记的短剑',
  '在法师塔偷学禁书的提夫林邪术师，与旧日支配者签下了危险的契约',
  '隐居森林的高等精灵游侠，带着一只受伤的银狐寻找失落的古代遗迹',
  '脾气火爆却极度护短的山丘矮人牧师，总在酒馆用战锤帮朋友解围',
  '放弃贵族头衔离家出走的龙裔圣武士，立誓追查摧毁故乡的红龙线索',
  '痴迷机关术的岩侏儒法师，背着装满齿轮与羊皮纸的沉重行囊四处游历',
];

/// 构建 D&D 5e AI 车卡提示词
String buildDnd5ePrompt(
  String desc, {
  int level = 1,
  String? flavorId,
  String? attrMethod,
}) {
  final raceList = dnd5eRaces.map((r) {
    if (r.subraces.isEmpty) return '${r.id}(${r.name})';
    final subs = r.subraces.map((s) => '${s.id}:${s.name}').join('/');
    return '${r.id}(${r.name}: $subs)';
  }).join('、');

  final classList =
      dnd5eClasses.map((c) => '${c.id}(${c.name})').join('、');
  final bgList =
      dnd5eBackgrounds.map((b) => '${b.id}(${b.name})').join('、');
  final alignList = dnd5eAlignments.join('、');

  final flavor = dnd5eCampaignFlavors.where((f) => f.id == flavorId).toList();
  final flavorNote = flavor.isNotEmpty
      ? '战役风味已指定为「${flavor.first.label}（${flavor.first.desc}）」。'
      : '战役风味不限（默认经典剑与魔法奇幻）。';

  final lv = level.clamp(1, 20);
  final out = <String>[
    '请根据下面这段玩家的描述，创建一位 $lv 级 D&D 5e 冒险者：',
    '"""',
    desc.trim(),
    '"""',
    flavorNote,
    '',
    '【可选种族 id（必须从下列 id 中精确选用）】',
    '  $raceList',
    '【可选职业 id（必须从下列 id 中精确选用）】',
    '  $classList',
    '【可选背景 id（必须从下列 id 中精确选用）】',
    '  $bgList',
    '【可选阵营（必须从下列词汇中精确选用）】',
    '  $alignList',
    '',
    '请按以下 JSON 结构输出：',
    '{',
    '  "name": "★ 若玩家描述中明确指定了姓名，必须原样保留；否则起一个符合奇幻种族文化的人名，不要重复常见名字",',
    '  "gender": "男 或 女 或 其他",',
    '  "age": 符合该种族寿命段的整数,',
    '  "raceId": "种族 id（如 elf）",',
    '  "subraceId": "亚种 id（如 high_elf，无亚种留空串）",',
    '  "classId": "职业 id（如 wizard）",',
    '  "subclassId": "子职 id（若该职业 1 级可选或等级已达标则填，否则留空）",',
    '  "backgroundId": "背景 id（如 sage）",',
    '  "alignment": "九宫格阵营之一",',
    '  "attributes": { "str": 8, "dex": 14, "con": 13, "int": 15, "wis": 12, "cha": 10 },',
    '  "background": {',
    '    "description": "外貌、体型、装备细节与气质（1-2句话）",',
    '    "traits": "性格特征（1-2句话）",',
    '    "ideology": "理想与信条（1句话）",',
    '    "significantPeople": "重要羁绊 / 牵绊之人与事物（1句话）",',
    '    "flaws": "性格缺陷 / 弱点（1句话）",',
    '    "backstory": "2-4 句话的背景故事，交代他为何踏上冒险之路"',
    '  }',
    '}',
    '',
    '数值与规则要求：',
    '· attributes 填写**基础六维**（不含种族加值，建议遵循标准数列 [15,14,13,12,10,8] 或 27 点购点，每项 8-15），',
    '  并将最高分分配给该职业的核心主属性。',
    '· 所有 id 必须使用上方给出的英文 id（如 elf / high_elf / wizard / sage）。',
    '· 背景故事要紧扣玩家描述中的线索，有画面感。',
    '',
    '现在只输出这个 JSON。',
  ];
  return out.join('\n');
}

/// 清洗模型返回的 JSON 为安全的 D&D 5e profile（任何脏字段都会回落规则默认）
Map<String, Object?> toDnd5eProfile(Object? raw) {
  final m = raw is Map ? asMap(raw) : <String, Object?>{};
  final out = <String, Object?>{};

  final name = jsStr(m['name']).trim();
  if (name.isNotEmpty && name != 'null') out['name'] = name;

  final gender = jsStr(m['gender']).trim();
  if (gender == '男' || gender == '女' || gender == '其他') {
    out['gender'] = gender;
  }

  final age = jsParseInt(m['age']);
  if (age != null && age >= 12 && age <= 900) {
    out['age'] = age;
  }

  // 种族与亚种按 id 或中文名宽容匹配
  final raceRaw = jsStr(m['raceId']).trim();
  final race = _matchRace(raceRaw) ?? _matchRace(jsStr(m['race']));
  if (race != null) {
    out['raceId'] = race.id;
    final subRaw = jsStr(m['subraceId']).trim();
    final sub = _matchSubrace(race, subRaw) ??
        _matchSubrace(race, jsStr(m['subrace']));
    if (sub != null) out['subraceId'] = sub.id;
  }

  // 职业与子职
  final clsRaw = jsStr(m['classId']).trim();
  final cls = _matchClass(clsRaw) ?? _matchClass(jsStr(m['class']));
  if (cls != null) {
    out['classId'] = cls.id;
    final scRaw = jsStr(m['subclassId']).trim();
    for (final sc in cls.subclasses) {
      if (sc.id == scRaw || sc.name == scRaw) {
        out['subclassId'] = sc.id;
        break;
      }
    }
  }

  // 背景
  final bgRaw = jsStr(m['backgroundId']).trim();
  final bg = _matchBackground(bgRaw) ??
      _matchBackground(jsStr(m['backgroundName']));
  if (bg != null) out['backgroundId'] = bg.id;

  // 阵营
  final align = jsStr(m['alignment']).trim();
  if (dnd5eAlignments.contains(align)) out['alignment'] = align;

  // 属性
  if (m['attributes'] is Map) {
    final am = asMap(m['attributes']);
    final cleanAttrs = <String, int>{};
    var ok = true;
    for (final k in dnd5eAbilityKeys) {
      final v = jsParseInt(am[k]);
      if (v == null || v < 6 || v > 18) {
        ok = false;
        break;
      }
      cleanAttrs[k] = v;
    }
    if (ok) out['attributes'] = cleanAttrs;
  }

  // 背景故事字段
  if (m['background'] is Map) {
    final bm = asMap(m['background']);
    out['background'] = <String, Object?>{
      'description': _cleanStr(bm['description']),
      'traits': _cleanStr(bm['traits']),
      'ideology': _cleanStr(bm['ideology']),
      'significantPeople': _cleanStr(bm['significantPeople']),
      'flaws': _cleanStr(bm['flaws']),
      'backstory': _cleanStr(bm['backstory']),
    };
  }

  return out;
}

String _cleanStr(Object? v) {
  if (v == null) return '';
  final s = v.toString().trim();
  return s == 'null' ? '' : s;
}

Dnd5eRaceDef? _matchRace(String raw) {
  if (raw.isEmpty || raw == 'null') return null;
  final low = raw.toLowerCase();
  for (final r in dnd5eRaces) {
    if (r.id == low || r.name == raw || r.enName.toLowerCase() == low) {
      return r;
    }
  }
  return null;
}

Dnd5eSubraceDef? _matchSubrace(Dnd5eRaceDef race, String raw) {
  if (raw.isEmpty || raw == 'null') return null;
  final low = raw.toLowerCase();
  for (final sr in race.subraces) {
    if (sr.id == low || sr.name == raw) return sr;
  }
  return null;
}

Dnd5eClassDef? _matchClass(String raw) {
  if (raw.isEmpty || raw == 'null') return null;
  final low = raw.toLowerCase();
  for (final c in dnd5eClasses) {
    if (c.id == low || c.name == raw || c.enName.toLowerCase() == low) {
      return c;
    }
  }
  return null;
}

Dnd5eBackgroundDef? _matchBackground(String raw) {
  if (raw.isEmpty || raw == 'null') return null;
  final low = raw.toLowerCase();
  for (final b in dnd5eBackgrounds) {
    if (b.id == low || b.name == raw) return b;
  }
  return null;
}

/// 兜底空名生成
String randomDnd5eName([JsRng? rng]) {
  final r = rng ?? nowRng;
  final idx = (r() * dnd5eFantasyNames.length).floor().clamp(
        0,
        dnd5eFantasyNames.length - 1,
      );
  return dnd5eFantasyNames[idx];
}

// Re-export summaryOfDnd5e / buildFromDnd5eProfile convenience
Character buildDnd5eFromAi(
  Object? raw,
  String desc, {
  int level = 1,
  String? flavorId,
  String? attrMethod,
}) {
  final profile = toDnd5eProfile(raw);
  final profileName = (profile['name'] ?? '').toString().trim();
  if (profileName.isEmpty || profileName == 'null') {
    profile['name'] = randomDnd5eName();
  }
  return buildFromDnd5eProfile(
    profile,
    level: level,
    flavorId: flavorId,
    attrMethod: attrMethod,
  );
}
