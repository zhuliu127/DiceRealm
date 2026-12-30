// ============================================================
// D&D 5E 对外只读快照。按展示字段白名单构造，不上传构建过程、房间档或私有标记。
import '../domain/character.dart';
import '../domain/js_compat.dart';
import '../domain/dnd5e/dnd5e_data.dart';
import '../domain/dnd5e/dnd5e_rules.dart';

typedef _Row = Map<String, Object?>;
String _text(Object? value) => value is String || value is num ? '$value' : '';
_Row _take(Map m, List<String> fields) => {
  for (final key in fields)
    if (m[key] is String || m[key] is num || m[key] is bool) key: m[key],
};
List<_Row> _rows(Object? list, List<String> keys) => [
  for (final row in asList(list))
    if (row is Map) _take(row, keys),
];
List<String> _words(Object? list) =>
    asList(list).whereType<String>().where((x) => x.trim().isNotEmpty).toList();

Map<String, Object?> dndSharePayload(Character c, int sharedAt) {
  final d = asMap(c.raw['dnd5e']), stats = c.derivedStats;
  final cls = dnd5eClassById(_text(d['classId']));
  final sub = cls?.subclasses.where((s) => s.id == d['subclassId']).firstOrNull;
  final race = dnd5eRaceById(_text(d['raceId']));
  final variant = dnd5eSubraceById(race, _text(d['subraceId']));
  final bg = dnd5eBackgroundById(_text(d['backgroundId']));
  final level = dnd5eLevelOf(c);
  final identity = _take(c.basicInfo, [
    'gender',
    'genderCustom',
    'age',
    'raceName',
    'className',
    'backgroundName',
    'residence',
    'birthplace',
  ]);
  final title =
      'Lv.$level ${identity['raceName'] ?? ''} ${identity['className'] ?? ''}${sub == null ? '' : ' · ${sub.name}'}';
  final name = _text(c.raw['characterName']).trim().isEmpty
      ? '未命名冒险者'
      : c.characterName;
  final abilities = dnd5eAbilityKeys;
  final attributes = _take(c.attributes, abilities);
  final derived = <String, Object?>{
    ..._take(stats, [
      'maxHP',
      'ac',
      'speed',
      'initiative',
      'proficiencyBonus',
      'passivePerception',
      'hitDice',
      'darkvision',
      'spellSaveDC',
      'spellAttackBonus',
    ]),
    'languages': _words(stats['languages']),
    'modifiers': _take(asMap(stats['modifiers']), abilities),
    'savingThrows': _take(asMap(stats['savingThrows']), abilities),
    'saveProficiencies': _words(stats['saveProficiencies']),
    'spellSlots': _take(asMap(stats['spellSlots']), [
      for (int i = 1; i <= 9; i++) '$i',
    ]),
  };
  final status = _take(c.status, [
    'currentHP',
    'tempHP',
    'body',
    'inspiration',
    'unconscious',
    'dying',
    'deathSaveSuccess',
    'deathSaveFail',
  ]);
  final skills = _rows(c.raw['skills'], [
    'name',
    'key',
    'total',
    'proficient',
    'expertise',
  ]);
  final spellIds = <String, Set<String>>{};
  void addSpells(String source, List<String> ids) {
    for (final id in ids) {
      if (dnd5eSpellById(id) != null) {
        (spellIds[id] ??= <String>{}).add(source);
      }
    }
  }

  addSpells('种族', [_text(d['raceCantrip'])]);
  addSpells('戏法', _words(d['cantrips']));
  addSpells('已选', _words(d['spells']));
  addSpells('法术书', _words(d['spellbook']));
  final spells = <_Row>[
    for (final s in dnd5eSpells)
      if (spellIds.containsKey(s.id))
        {
          'id': s.id,
          'name': s.name,
          'level': s.level,
          'school': s.school,
          'source': spellIds[s.id]!.join(' / '),
          'desc': s.desc,
        },
  ];
  final items = _rows(c.raw['items'], ['name', 'quantity', 'description']);
  final armors = _rows(c.raw['armors'], [
    'name',
    'baseAc',
    'category',
    'equipped',
  ]);
  final features = <_Row>[
    for (final t in [...?race?.traits, ...?variant?.traits])
      {'source': '种族', 'name': t.name, 'desc': t.desc},
    if (cls != null)
      for (final t in dnd5eUnlockedFeatures(c))
        {'source': '职业', 'name': t.name, 'desc': t.desc, 'level': t.level},
    if (bg != null)
      {'source': '背景', 'name': bg.featureName, 'desc': bg.featureDesc},
  ];
  final details = <String, Object?>{
    ..._take(d, [
      'xp',
      'alignment',
      'fightingStyle',
      'shieldEquipped',
      'dragonAncestry',
    ]),
    'level': level,
    'subclassName': sub?.name ?? '',
    'currency': _take(asMap(d['currency']), ['cp', 'sp', 'ep', 'gp', 'pp']),
    'pact': d['classId'] == 'warlock',
    'spells': spells,
    'features': features,
  };
  // 旧版 /coc 页面只认识 CoC 表格。附带纯文本摘要，部署新版模板后隐藏摘要。
  String signed(Object? n) => dnd5eSigned(jsNum(n));
  final summary = <String, String>{
    'D&D 5E': title,
    '战斗':
        'AC ${derived['ac']} · 先攻 ${signed(derived['initiative'])} · 速度 ${derived['speed']} 尺 · 被动察觉 ${derived['passivePerception']}',
    '六维与豁免': [
      for (final k in abilities)
        '${dnd5eAbilityName(k)} ${attributes[k]}（豁免 ${signed(asMap(derived['savingThrows'])[k])}）',
    ].join(' · '),
    '技能': [for (final s in skills) '${s['name']} ${signed(s['total'])}']
        .join(' · '),
    if (armors.isNotEmpty) '护甲': armors.map((a) => a['name']).join('、'),
    if (spells.isNotEmpty)
      '施法':
          'DC ${derived['spellSaveDC']} · 法术攻击 ${signed(derived['spellAttackBonus'])} · ${spells.map((s) => s['name']).join('、')}',
  };
  return {
    'name': name,
    'visibility': c.raw['shareVisibility'] == 'private' ? 'private' : 'link',
    'data': <String, Object?>{
      'ruleSystemId': Dnd5e.id,
      'ruleShortName': Dnd5e.shortName,
      'sharedAt': sharedAt,
      'characterName': name,
      'playerName': _text(c.raw['playerName']),
      'basicInfo': {...identity, 'occupationName': title, 'era': 'D&D 5E'},
      'attributes': attributes,
      'derivedStats': derived,
      'status': status,
      'dnd5e': details,
      'skills': skills,
      'armors': armors,
      'weapons': _rows(c.raw['weapons'], [
        'name',
        'attackBonus',
        'damage',
        'damageBonus',
        'damageType',
        'properties',
        'range',
        'proficient',
      ]),
      'background': _take(c.background, [
        'description',
        'traits',
        'ideology',
        'significantPeople',
        'flaws',
        'backstory',
      ]),
      'items': [
        for (final e in summary.entries)
          {'summary': true, 'name': e.key, 'description': e.value},
        ...items,
      ],
    },
  };
}
