part of 'prep_pack_reader.dart';

Iterable<String> _refs(Object? raw) => raw is List
    ? raw.whereType<String>().where(_validId).toSet()
    : const <String>[];

List<RoomPrepEncounter> _encounters(List items, String Function(String) ref) {
  final entries = items.cast<Map<String, dynamic>>();
  final index = {for (final e in entries) e['id']: e};
  final result = <RoomPrepEncounter>[];
  for (final e in entries.where((it) => it['type'] == 'combat')) {
    final actors = <String>[];
    var missing = 0;
    for (final id in _refs(e['actorIds'])) {
      final type = index[id]?['type'];
      if (type == 'npc' || type == 'monster') {
        actors.add(ref(id));
      } else if (type != 'player') {
        missing++;
      }
    }
    final scenes = _refs(e['sceneIds'])
        .where((s) => index[s]?['type'] == 'scene')
        .toList();
    result.add(
      RoomPrepEncounter(
        id: ref(e['id'] as String),
        name: _label(e['name'], 80, '未命名遭遇'),
        description: _label(e['desc'], 1600),
        scenes: [
          for (final s in scenes) _label(index[s]?['name'], 80, '未命名地点'),
        ],
        actorIds: actors,
        sceneIds: scenes.map(ref).toList(),
        unresolved: missing,
      ),
    );
  }
  return result;
}

// 雾灯 attack5 与骰境的伤害表达式范围不同。先用房间骰式校验，
// 未解析的动作仅保留文字，避免编造攻击或在出手时才发现无法结算。
RoomPrepUnit _dndUnit(
  Map<String, dynamic> e,
  PrepUnitKind kind,
  String Function(String) ref,
) {
  final dex = _int(e['dex'], 1, 30);
  final ac = _int(e['ac'], 0, 99);
  final hp = _int(e['hp'], 0, 99999);
  final max = _int(e['maxHP'], 1, 99999);
  final current = hp ?? max ?? 10;
  final bonus = _int(e['initiative'], -99, 99);
  final speed = _int(e['speed'], 0, 999);
  final weapons = <Map<String, Object?>>[];
  final other = <String>[];
  for (final raw
      in const LineSplitter()
          .convert(e['attack5'] is String ? e['attack5'] as String : '')
          .take(81)) {
    if (raw.trim().isEmpty) continue;
    final line = _label(raw, 240);
    final fields = line.split(RegExp('[|｜]')).map((x) => x.trim()).toList();
    if (fields.length >= 4 && fields[0].isNotEmpty && fields[3].isNotEmpty) {
      final hit = _int(fields[1], -99, 99);
      final dice = fields[2].replaceAll(RegExp(r'\s+'), '').toLowerCase();
      if (hit != null && dice.length <= 40) {
        try {
          damageRoll(() => 0, dice);
          final type = _label(fields[3], 18).replaceAll(RegExp(r'\s+'), '');
          weapons.add({
            'name': _label(fields[0], 32),
            'attackBonus': hit,
            'damage': '$dice $type',
            'ranged':
                fields.length > 4 &&
                (fields[4].contains('远程') ||
                    fields[4].toLowerCase() == 'ranged'),
          });
          continue;
        } on FormatException {
          /* 交由 DM 裁定 */
        }
      }
    }
    other.add(line);
  }
  final checks = e['checks'] is Map ? e['checks'] as Map : const {};
  const labels = {
    'str': '力量',
    'dex': '敏捷',
    'con': '体质',
    'int': '智力',
    'wis': '感知',
    'cha': '魅力',
  };
  final saves = <String>[];
  final mods = <String, int>{};
  for (final row in labels.entries) {
    final value = _int(e[row.key], 1, 30);
    if (value != null) mods[row.key] = ((value - 10) / 2).floor();
    final save = _int(checks['${row.value}豁免'], -99, 99) ?? mods[row.key];
    if (save != null) saves.add('${row.value}${save >= 0 ? "+" : ""}$save');
  }
  String text(String key, [int len = 300]) => _label(e[key], len);
  String defense(String key) => text(key).replaceAll(RegExp('[；;|｜/、]+'), '、');
  final features = [
    if (text('immuneCond5').isNotEmpty) '状态免疫 ${text("immuneCond5")}',
    text('features'),
    text('spells'),
    text('stats'),
    if (weapons.isEmpty) text('weaponsText'),
  ].where((s) => s.isNotEmpty).join(' · ');
  final name = _label(e['name'], 30, kind == PrepUnitKind.npc ? 'NPC' : '怪物');
  return RoomPrepUnit(
    id: ref(e['id'] as String),
    kind: kind,
    name: name,
    dex: dex ?? 10,
    hp: current,
    maxHp: (max ?? current).clamp(current == 0 ? 1 : current, 99999),
    armor: 0,
    actions: 1,
    missingStats:
        ac == null ||
        (hp == null && max == null) ||
        (dex == null && bonus == null) ||
        speed == null ||
        (max != null && max < current),
    dnd: {
      'stats': {
        'ac': ac ?? 10,
        'speed': speed ?? 30,
        'initiative': bonus ?? mods['dex'] ?? 0,
        'modifiers': mods,
      },
      'tempHp': _int(e['tempHP'], 0, 99999) ?? 0,
      'weapons': weapons,
      if (other.isNotEmpty) 'manualAttacks': _label(other.join('；'), 800),
      'resist': defense('resist5'),
      'immune': defense('immune5'),
      'vulnerable': defense('weak5'),
      'saves': saves.join('、'),
      'skillsText': _label(
        [
          for (final k in checks.keys.whereType<String>().take(64))
            if (!k.endsWith('豁免') && _int(checks[k], -99, 99) != null)
              '$k ${checks[k]}',
        ].join('、'),
        300,
      ),
      'note': text('desc', 800),
      'features': _label(features, 1000),
      'sceneIds': _refs(e['sceneIds']).map(ref).toList(),
      'cr': _label(e['cr']?.toString(), 20),
    },
  );
}
