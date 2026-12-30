// ============================================================
// magic.dart — 房内施法资源、准备列表、专注和状态时钟。
// ============================================================
import '../../js_compat.dart';
import '../../character.dart';
import '../dnd5e_rules.dart';
import '../dnd5e_data.dart';
import 'hit_points.dart';

const automated = {
  'fire_bolt',
  'cure_wounds',
  'healing_word',
  'shield',
  'bless',
  'fireball',
};
const ailments = [
  '目盲',
  '魅惑',
  '耳聋',
  '恐慌',
  '被擒抱',
  '失能',
  '隐形',
  '麻痹',
  '石化',
  '中毒',
  '倒地',
  '束缚',
  '震慑',
  '昏迷',
  '力竭',
];
Unit buildOf(Unit a) => asMap(asMap(a['build'])['dnd5e']);
String job(Unit a) => jsStr(buildOf(a)['classId'] ?? '');
bool prepares(Unit a) =>
    const ['wizard', 'cleric', 'druid', 'paladin'].contains(job(a));
List<String> known(Unit a) {
  final b = buildOf(a);
  final ids = {
    ...asList(b['cantrips']),
    ...asList(b['spells']),
    ...asList(b['spellbook']),
  };
  if (['cleric', 'druid', 'paladin'].contains(job(a))) {
    ids.addAll(
      dnd5eSpells
          .where(
            (s) =>
                s.level > 0 &&
                s.classes.contains(job(a)) &&
                poolsFor(a, s.level).isNotEmpty,
          )
          .map((s) => s.id),
    );
  }
  return ids.map(jsStr).where((id) => dnd5eSpellById(id) != null).toList();
}

bool available(Unit a, String id) =>
    known(a).contains(id) &&
    (!prepares(a) ||
        dnd5eSpellById(id)?.level == 0 ||
        asList(a['preparedSpells']).contains(id));
List<String> poolsFor(Unit a, int minimum) => asMap(a['pools']).entries
    .where(
      (e) =>
          (e.key.startsWith('spell.') || e.key.startsWith('pact.')) &&
          jsNum(e.key.split('.').last) >= minimum &&
          jsNum(asMap(e.value)['max']) > 0,
    )
    .map((e) => e.key)
    .toList();
int left(Unit a, String pool) =>
    jsNum(asMap(asMap(a['pools'])[pool])['remaining']);
void spend(Unit a, String pool) {
  final n = left(a, pool);
  if (n <= 0) rejectBattle('资源不足');
  asMap(asMap(a['pools'])[pool])['remaining'] = n - 1;
}

int surgeMax(Unit a) => job(a) != 'fighter' || jsNum(a['level']) < 2
    ? 0
    : jsNum(a['level']) >= 17
    ? 2
    : 1;
void initAdventure(Unit a) {
  if (a['npc'] == true) return;
  final pools = asMap(a['pools']);
  a.putIfAbsent(
    'limit',
    () => dnd5eSpellLimit(
      Character({
        ...asMap(a['build']),
        'attributes': a['attributes'],
        'derivedStats': a['stats'],
      }),
    ),
  );
  final count = surgeMax(a);
  if (count > 0) {
    pools.putIfAbsent(
      'surge',
      () => <String, Object?>{'max': count, 'remaining': count},
    );
  }
  a.putIfAbsent('entry', () => snapshotFields(a));
}

Unit snapshotFields(Unit a) => {
  'hp': jsNum(a['hp']),
  'tempHp': jsNum(a['tempHp']),
  'inspiration': a['inspiration'] == true,
  'lifeState': a['lifeState'],
  'passed': jsNum(a['passed']),
  'failed': jsNum(a['failed']),
  'xp': jsNum(buildOf(a)['xp']),
  for (final key in ['cp', 'sp', 'ep', 'gp', 'pp'])
    key: jsNum(asMap(buildOf(a)['currency'])[key]),
};
bool hasCondition(Unit a, String name) =>
    asMap(a['effects']).values.map(asMap).any((e) => e['name'] == name);
bool immobile(Unit a) =>
    const [
      '被擒抱',
      '束缚',
      '麻痹',
      '石化',
      '震慑',
      '昏迷',
    ].any((k) => hasCondition(a, k)) ||
    jsNum(a['exhaustion']) >= 5;
// 2014 conditions stack by effect, never by the number of sources.
bool checkDisadvantage(Unit a) =>
    jsNum(a['exhaustion']) >= 1 || hasCondition(a, '中毒');
bool saveDisadvantage(Unit a, String key) =>
    jsNum(a['exhaustion']) >= 3 || (key == 'dex' && hasCondition(a, '束缚'));
bool autoFailSave(Unit a, String key) =>
    ['str', 'dex'].contains(key) &&
    (jsNum(a['hp']) == 0 ||
        ['麻痹', '石化', '震慑', '昏迷'].any((s) => hasCondition(a, s)));
int walkingSpeed(Unit a) {
  if (immobile(a)) return 0;
  final base = jsNum(asMap(a['stats'])['speed']);
  return jsNum(a['exhaustion']) >= 2 ? base ~/ 2 : base;
}

bool dodging(Unit a) =>
    a['dodge'] == true && conscious(a) && walkingSpeed(a) > 0;
bool exposed(Unit b) =>
    jsNum(b['hp']) == 0 || hasCondition(b, '麻痹') || hasCondition(b, '昏迷');
bool attackEdge(Unit a, Unit b) =>
    exposed(b) ||
    hasCondition(a, '隐形') ||
    ['目盲', '石化', '束缚', '震慑'].any((s) => hasCondition(b, s));
bool attackPenalty(Unit a, Unit b) =>
    jsNum(a['exhaustion']) >= 3 ||
    ['目盲', '中毒', '束缚', '倒地'].any((s) => hasCondition(a, s)) ||
    hasCondition(b, '隐形') ||
    (dodging(b) && !hasCondition(b, '目盲') && !hasCondition(a, '隐形'));
int checkDie(Unit a, JsRng rng, {bool save = false}) {
  final face = battleDie(rng, 20);
  if (!(save ? jsNum(a['exhaustion']) >= 3 : checkDisadvantage(a))) return face;
  final other = battleDie(rng, 20);
  return face < other ? face : other;
}

void setExhaustion(Unit a, int level) {
  final full = jsNum(a['restedMaxHp'] ?? a['maxHp']);
  a['exhaustion'] = bounded(level, 0, 6);
  if (level >= 4) {
    a['restedMaxHp'] = full;
    a['maxHp'] = full ~/ 2;
    a['hp'] = jsNum(a['hp']).clamp(0, full ~/ 2);
  } else if (a.remove('restedMaxHp') != null) {
    a['maxHp'] = full;
  }
  if (level == 6 || jsNum(a['maxHp']) == 0) {
    a['hp'] = 0;
    setLife(a, 'dead');
    endFocus(a);
  }
  if (walkingSpeed(a) == 0) a.remove('dodge');
}

void endFocus(Unit a) {
  if (a.remove('readiedSpell') != null) {
    a.remove('prepared');
  }
  a.remove('focus');
}

int blessing(Unit actors, Unit target, JsRng rng) {
  for (final caster in actors.values.map(asMap)) {
    final effect = asMap(caster['focus']);
    if (effect['name'] == '祝福术' &&
        asList(effect['targets']).contains(target['id']) &&
        conscious(caster)) {
      return battleDie(rng, 4);
    }
  }
  return 0;
}

void focusDamage(Unit table, Unit a, int amount) {
  if (a['focus'] == null) return;
  if (!conscious(a)) {
    endFocus(a);
    return;
  }
  if (amount > 0) {
    final checks = asMap(
      table.putIfAbsent('focusChecks', () => <String, Object?>{}),
    );
    checks[jsStr(a['id'])] = (amount ~/ 2).clamp(10, 999999);
  }
}

void tickMagic(Unit a, int rounds) {
  final focus = asMap(a['focus']);
  if (focus.isNotEmpty) {
    focus['rounds'] = jsNum(focus['rounds']) - rounds;
    if (jsNum(focus['rounds']) <= 0) endFocus(a);
  }
  a.remove('shield');
  asMap(a['effects']).removeWhere((_, v) {
    final effect = asMap(v);
    if (effect['rounds'] == null) return false;
    effect['rounds'] = jsNum(effect['rounds']) - rounds;
    return jsNum(effect['rounds']) <= 0;
  });
  a['magicDisabled'] = blocksAction(a);
}

bool blocksAction(Unit a) =>
    const ['失能', '麻痹', '石化', '震慑', '昏迷'].any((k) => hasCondition(a, k));
bool canShield(Unit a, Unit battle) =>
    battle.isNotEmpty &&
    a['reaction'] == true &&
    a['shield'] != true &&
    conscious(a) &&
    available(a, 'shield') &&
    poolsFor(a, 1).any((s) => left(a, s) > 0) &&
    !(battle['active'] == a['id'] && battle['bonusSpell'] == true);
