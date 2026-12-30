// ============================================================
// hit_points.dart — 武器骰式、生命值与死亡豁免结算。
// ============================================================
import 'dart:math' as math;

import '../../js_compat.dart';

typedef Unit = Map<String, Object?>;
Never rejectBattle(String why) => throw FormatException(why);
int bounded(Object? v, int low, int high) {
  if (v is! int || v < low || v > high) rejectBattle('数值必须在 $low 至 $high 之间');
  return v;
}

int battleDie(JsRng rng, int faces) =>
    1 + (rng() * faces).floor().clamp(0, faces - 1);
bool conscious(Unit a) =>
    a['lifeState'] == 'active' &&
    jsNum(a['hp']) > 0 &&
    a['disabled'] != true &&
    a['magicDisabled'] != true;
String condition(Unit a) =>
    const {
      'active': '正常',
      'down': '濒死',
      'dead': '死亡',
      'stable': '稳定',
      'out': '退场',
    }[a['lifeState']] ??
    '未知';
void setLife(Unit a, String life) {
  a['lifeState'] = life;
  if (life != 'down') {
    a['passed'] = 0;
    a['failed'] = 0;
  }
  if (life != 'active') {
    a['reaction'] = false;
    a.remove('prepared');
    a.remove('dodge');
  }
}

void healUnit(Unit a, int amount) {
  if (a['lifeState'] == 'dead' || a['lifeState'] == 'out') {
    rejectBattle('死亡或退场单位无法接受普通治疗');
  }
  a['hp'] = math.min(
    jsNum(a['maxHp']),
    jsNum(a['hp']) + bounded(amount, 1, 99999),
  );
  setLife(a, 'active');
}

void hurtUnit(
  Unit a,
  int amount, {
  bool critical = false,
  bool knockout = false,
}) {
  bounded(amount, 0, 999999);
  if (a['lifeState'] == 'dead' || a['lifeState'] == 'out') {
    rejectBattle('目标已退场或死亡');
  }
  if (amount == 0) return;
  final temp = jsNum(a['tempHp']), hp = jsNum(a['hp']);
  a['tempHp'] = math.max(0, temp - amount);
  final lost = math.max(0, amount - temp);
  a['hp'] = math.max(0, hp - lost);
  if (jsNum(a['hp']) > 0) return;
  if (hp > 0 && knockout) {
    setLife(a, 'stable');
    return;
  }
  if (a['npc'] == true && a['important'] != true) {
    setLife(a, 'out');
    return;
  }
  if (lost - hp >= jsNum(a['maxHp'])) {
    setLife(a, 'dead');
    return;
  }
  setLife(a, 'down');
  if (hp == 0) {
    a['failed'] = jsNum(a['failed']) + (critical ? 2 : 1);
    if (jsNum(a['failed']) >= 3) setLife(a, 'dead');
  }
}

void deathSave(Unit a, int face, [int bonus = 0]) {
  if (a['lifeState'] != 'down') rejectBattle('无需死亡豁免');
  bounded(face, 1, 20);
  if (face == 20) {
    healUnit(a, 1);
    return;
  }
  final success = face != 1 && face + bonus >= 10;
  final field = success ? 'passed' : 'failed';
  final n = jsNum(a[field]) + (face == 1 ? 2 : 1);
  a[field] = n;
  if (n >= 3) setLife(a, success ? 'stable' : 'dead');
}

Unit attackRoll(
  JsRng rng,
  int bonus,
  int ac, {
  bool advantage = false,
  bool disadvantage = false,
}) {
  final x = battleDie(rng, 20);
  final y = advantage == disadvantage ? x : battleDie(rng, 20);
  final face = advantage ? math.max(x, y) : math.min(x, y);
  return {
    'rolls': [x, if (advantage != disadvantage) y],
    'face': face,
    'bonus': bonus,
    'total': face + bonus,
    'hit': face == 20 || (face != 1 && face + bonus >= ac),
    'critical': face == 20,
  };
}

/// 一段伤害可含多组骰和固定值，同类型先合并再处理抗性。
Unit damageRoll(JsRng rng, String expression, {bool critical = false}) {
  final expr = expression.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  final parts = RegExp(
    r'[+-]?(?:(?:\d{1,2})?d(?:100|20|12|10|8|6|4|3|2)|\d{1,4})',
  ).allMatches(expr).map((m) => m[0]!).toList();
  if (expr.isEmpty ||
      parts.length > 8 ||
      parts.join() != expr ||
      parts.skip(1).any((x) => !x.startsWith('+') && !x.startsWith('-'))) {
    rejectBattle('无法识别伤害骰，请用 1d8+3 或 1d8+2d6+3');
  }
  var sum = 0;
  final rolls = <int>[];
  for (final part in parts) {
    if (!part.contains('d')) {
      sum += int.parse(part);
      continue;
    }
    final pair = part.replaceFirst(RegExp(r'^[+-]'), '').split('d');
    final n =
        bounded(int.tryParse(pair.first) ?? 1, 1, 30) * (critical ? 2 : 1);
    for (int i = 0; i < n; i++) {
      final v =
          (part.startsWith('-') ? -1 : 1) *
          battleDie(rng, int.parse(pair.last));
      rolls.add(v);
      sum += v;
    }
  }
  return {'formula': expr, 'rolls': rolls, 'raw': math.max(0, sum)};
}

int mitigate(
  int n, {
  bool half = false,
  bool immune = false,
  bool resist = false,
  bool vulnerable = false,
}) {
  if (immune) return 0;
  if (half) n ~/= 2;
  if (resist) n ~/= 2;
  return vulnerable ? n * 2 : n;
}

int strikes(Unit a) {
  final build = asMap(asMap(a['build'])['dnd5e']);
  final cls = build['classId'];
  final lv = jsNum(a['level']);
  if (cls == 'fighter' && lv >= 11) return lv >= 20 ? 4 : 3;
  if (lv >= 5 &&
      const [
        'fighter',
        'barbarian',
        'monk',
        'paladin',
        'ranger',
      ].contains(cls)) {
    return 2;
  }
  return 1;
}

List<Unit> attackOptions(Unit a) {
  final stats = asMap(a['stats']);
  final str = jsNum(asMap(stats['modifiers'])['str']);
  final options = <Unit>[];
  for (final w in asList(a['weapons']).map(asMap)) {
    final damage = jsStr(w['damage'] ?? '').trim().split(RegExp(r'\s+'));
    final bonus = int.tryParse(jsStr(w['damageBonus'] ?? '')) ?? 0;
    final prop = jsStr(w['properties'] ?? '');
    final two = RegExp(r'多用途\s*[(（](\d+d\d+)').firstMatch(prop);
    final style = jsStr(
      asMap(asMap(a['build'])['dnd5e'])['fightingStyle'] ?? '',
    );
    final duel =
        style.startsWith('决斗') &&
        w['grip'] != 'two' &&
        w['grip'] != 'dual' &&
        !prop.contains('双手') &&
        w['ranged'] != true;
    void add(String label, String expr, int fixed, bool ranged) {
      options.add({
        'name': '${w['name']}$label',
        'hit': jsNum(w['attackBonus']),
        'dice':
            '$expr${fixed == 0
                ? ""
                : fixed > 0
                ? "+$fixed"
                : "$fixed"}',
        'type': damage.length > 1 ? damage.last : w['damageType'] ?? '物理',
        'ranged': ranged,
        'sneak':
            w['ranged'] == true || w['finesse'] == true || prop.contains('灵巧'),
        if (prop.contains('弹药')) 'ammo': jsStr(w['name']),
      });
    }

    add('', damage.first, bonus, w['ranged'] == true);
    if (two != null) add(' · 双手', two[1]!, bonus - (duel ? 2 : 0), false);
    if (prop.contains('投掷') && w['ranged'] != true) {
      add(' · 投掷', damage.first, bonus, true);
    }
  }
  if (a['npc'] != true) {
    options.add({
      'name': '徒手',
      'hit': str + jsNum(stats['proficiencyBonus']),
      'dice': '${math.max(0, 1 + str)}',
      'type': '钝击',
      'ranged': false,
    });
  }
  return options;
}
