// ============================================================
// projection.dart — 隔离主持、本人、队友及旁观视角，供全量同步和事件共用。
// ============================================================
import '../../js_compat.dart';
import '../../room_model_state.dart';
import '../../room_rule_module.dart';
import '../../room_types.dart';

/// 成员、实时事件、完整同步及个人档共用，禁止下发请求摘要、设备标识和主持人档。
List<Map<String, Object?>> visibleMembers(List<Map<String, Object?>> members) =>
    [
      for (final m in members)
        RoomModule.select(m, const [
          'seat',
          'nickname',
          'role',
          'online',
          'ready',
          'spec',
          'joinedAt',
        ]),
    ];

Map<String, Object?> projectDnd(
  Map<String, Object?> data,
  String seat, {
  bool spectator = false,
}) {
  if (seat == kHostSeat) return asMap(roomClone(data));
  final visible = <String, Object?>{};
  final actors = <String, Object?>{};
  for (final entry in asMap(data['bindings']).entries) {
    final own = !spectator && entry.key == seat;
    final binding = asMap(entry.value);
    final actor = asMap(asMap(data['actors'])[binding['actorId']]);
    if (own) {
      visible[seat] = roomClone(binding);
      actors[binding['actorId'] as String] = roomClone(actor);
    } else if (binding['review'] == 'approved') {
      visible[entry.key] = RoomModule.select(binding, const [
        'actorId',
        'review',
        'ready',
      ]);
      actors[binding['actorId'] as String] = {
        ...RoomModule.select(actor, const [
          'id',
          'name',
          'className',
          'avatar',
        ]),
        if (!spectator) 'injury': injury(actor),
      };
    }
  }
  final encounter = asMap(data['encounter']);
  final pending = asMap(data['combatPending']);
  final order = asList(encounter['order']);
  for (final raw in order) {
    final a = asMap(asMap(data['actors'])[raw]);
    if (a['hidden'] == true) continue;
    if (a['npc'] == true) {
      actors[raw as String] = RoomModule.select(a, const [
        'id',
        'name',
        'npc',
        'avatar',
        'type',
        'size',
      ]);
      if (!spectator) asMap(actors[raw])['injury'] = injury(a);
    }
    final shown = asMap(actors[raw]);
    if (shown.isNotEmpty) {
      shown.addAll(
        RoomModule.select(a, const [
          'initiative',
          'lifeState',
          'disabled',
          'surprised',
        ]),
      );
    }
  }
  final ownId = asMap(visible[seat])['actorId'];
  final spell = asMap(data['spell']);
  final checks = asMap(data['focusChecks']);
  final rest = asMap(data['rest']);
  final self = !spectator && ownId is String;
  if (self) {
    final a = asMap(actors[ownId]);
    asMap(a['focus']).remove('targets');
    a.remove('readiedSpell');
  }
  final active = encounter['active'];
  final receipt = asMap(asMap(data['receipts'])[seat]);
  return {
    ...RoomModule.select(data, const ['sessionId', 'revision', 'phase']),
    if (spell.isNotEmpty)
      'spell': self && asList(spell['missileReactions']).contains(ownId)
          ? {
              'id': spell['id'],
              'title': '魔法飞弹',
              'missileReactions': [ownId],
            }
          : self &&
                asList(spell['targets']).contains(ownId) &&
                spell['save'] == true
          ? {
              ...RoomModule.select(spell, const [
                'id',
                'title',
                'ability',
                'save',
              ]),
              'targets': [ownId],
              'responses': {
                if (asMap(spell['responses'])[ownId] != null)
                  ownId: roomClone(asMap(spell['responses'])[ownId]),
              },
            }
          : {'waiting': true},
    if (checks.isNotEmpty)
      'focusChecks': self && checks.containsKey(ownId)
          ? {ownId: checks[ownId]}
          : {'waiting': true},
    if (rest.isNotEmpty)
      'rest': {
        'long': rest['long'],
        'food': rest['food'],
        'ids': [if (self && asList(rest['ids']).contains(ownId)) ownId],
      },
    if (encounter.isNotEmpty)
      'encounter': <String, Object?>{
        'round': encounter['round'],
        'order': order.where(actors.containsKey).toList(),
        'done': asList(encounter['done']).where(actors.containsKey).toList(),
        'active': actors.containsKey(active) ? active : null,
        if (!spectator && ownId == active)
          ...RoomModule.select(encounter, const [
            'feet',
            'action',
            'bonus',
            'strikes',
            'disengaged',
            'deathDue',
          ]),
      },
    if (pending.isNotEmpty)
      'combatPending':
          self && pending['target'] == ownId && pending['shieldWindow'] == true
          ? RoomModule.select(pending, const ['id', 'target', 'shieldWindow'])
          : !spectator &&
                ownId != null &&
                pending['kind'] == 'reaction' &&
                pending['actor'] == ownId
          ? RoomModule.select(pending, const [
              'id',
              'actor',
              'kind',
              'target',
              'prepared',
            ])
          : <String, Object?>{'kind': 'waiting'},
    'bindings': visible,
    'actors': actors,
    if (!spectator)
      'receipt': RoomModule.select(receipt, const [
        'commandId',
        'seq',
        'counter',
      ]),
    'history': [
      for (final raw in asList(data['history']))
        if (asMap(raw)['visibility'] == 'public' ||
            (!spectator && asMap(raw)['to'] == seat))
          RoomModule.select(asMap(raw), const [
            'actor',
            'label',
            'detail',
            'total',
            'base',
            'visibility',
            'rolls',
            'bonus',
            'success',
            'text',
            'seq',
          ]),
    ],
    'requests': <String, Object?>{
      if (!spectator)
        for (final e in asMap(data['requests']).entries)
          if (asMap(e.value)['seat'] == seat)
            e.key: RoomModule.select(asMap(e.value), const [
              'id',
              'kind',
              'key',
              'mode',
              'adjustment',
              'extra',
              'ability',
              'helpedBy',
              'visibility',
              'label',
            ]),
    },
  };
}

String injury(Map actor) {
  final hp = jsNum(actor['hp']);
  final max = jsNum(actor['maxHp']);
  if (hp <= 0) return '倒地';
  if (hp >= max) return '完好';
  return hp * 2 <= max ? '重伤' : '受伤';
}
