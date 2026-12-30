// ============================================================
// room_rule_module.dart — 锁定房规及存档版本，拒绝将个人视角恢复为主持档。
// ============================================================
import 'character.dart' show uid;
import 'js_compat.dart';
import 'room_model_state.dart';

/// 由主机锁定规则版本。客户端能力只决定能否接入，不能改变房规。
abstract final class RoomModule {
  static const enabled = bool.fromEnvironment('DND_ROOM_M1', defaultValue:true);
  static const coc = 'coc7';
  static const dnd = 'dnd5e';
  static const capability = 'dnd5e.2014.v3';
  static const update = 'dnd.view';
  static const edition = 2014;
  static const schema = 1;

  static String identify(Map meta) {
    final id = meta['rules'] ?? coc;
    if (id == coc && !meta.containsKey('dndSchema')) return coc;
    if (id == dnd &&
        meta['edition'] == edition &&
        meta['dndSchema'] == schema &&
        meta['sessionId'] is String &&
        (meta['sessionId'] as String).trim().isNotEmpty &&
        meta['rulesRevision'] == 1) {
      return dnd;
    }
    throw const FormatException('房规或存档版本不受支持，请保留原档');
  }

  static Map<String, Object?> create(String id, Map<String, Object?> meta) {
    if (id == coc) return {...meta, 'rules': coc};
    if (id != dnd) throw const FormatException('未知的房间规则');
    return {
      ...meta,
      'rules': id,
      'edition': edition,
      'dndSchema': schema,
      'sessionId': uid(),
      'rulesRevision': 1,
    };
  }

  static String hostSave(Map<String, Object?> save) {
    final meta = asMap(save['meta']);
    final id = identify(meta);
    if (save.containsKey('rules') && save['rules'] != id) {
      throw const FormatException('存档内外规则不一致');
    }
    if (id == coc) {
      if (save.containsKey('dnd') ||
          save.containsKey('dndSchema') ||
          save['kind'] == 'playerView') {
        throw const FormatException('不能将 D&D 存档作为 CoC 房间打开');
      }
      return id;
    }
    final data = asMap(save['dnd']);
    if (save['kind'] != 'host' ||
        save['personal'] == true ||
        save['v'] != 2 ||
        save['rules'] != id ||
        save['dndSchema'] != schema ||
        save['members'] is! List ||
        save['code'] != meta['code'] ||
        save['seq'] is! int ||
        save['sessionId'] != meta['sessionId'] ||
        data['sessionId'] != meta['sessionId'] ||
        data['revision'] is! int ||
        data['history'] is! List ||
        data['phase'] is! String ||
        [
          'actors',
          'bindings',
          'receipts',
          'requests',
        ].any((k) => data[k] is! Map)) {
      throw const FormatException('D&D 主持档缺失、版本过高或仅为个人视角');
    }
    final seats = <String>{};
    final players = <String>{};
    for (final raw in asList(save['members'])) {
      final m = asMap(raw);
      final seat = m['seat'];
      if (seat is! String ||
          seat.isEmpty ||
          seat == 'host' ||
          !seats.add(seat) ||
          !const {'player', 'spectator'}.contains(m['role'])) {
        throw const FormatException('席位数据异常');
      }
      if (m['role'] == 'player') players.add(seat);
    }
    final ids = <String>{};
    final bindings = asMap(data['bindings']);
    for (final e in bindings.entries) {
      final b = asMap(e.value);
      final actorId = b['actorId'];
      final actor = asMap(asMap(data['actors'])[actorId]);
      if (!players.contains(e.key) ||
          actorId is! String ||
          !ids.add(actorId) ||
          b['charId'] is! String ||
          actor['id'] != actorId ||
          actor['hp'] is! int ||
          actor['maxHp'] is! int ||
          actor['stats'] is! Map ||
          actor['pools'] is! Map ||
          jsNum(actor['hp']) < 0 ||
          jsNum(actor['hp']) > jsNum(actor['maxHp']) ||
          !const {'pending', 'approved', 'returned'}.contains(b['review']) ||
          (b['ready'] == true && b['review'] != 'approved')) {
        throw const FormatException('席位与角色数据不匹配');
      }
    }
    final encounter = asMap(data['encounter']);
    final pending = asMap(data['combatPending']);
    final actors = asMap(data['actors']);
    final order = asList(encounter['order']);
    if (data['encounter'] != null &&
        (order.isEmpty || order.toSet().length != order.length ||
         !order.contains(encounter['active']) || encounter['round'] is! int ||
         encounter['turn'] is! int || encounter['done'] is! List ||
         asList(encounter['done']).any((id)=>!order.contains(id)||id==encounter['active']) ||
         order.any((id)=>id is! String || asMap(actors[id])['id']!=id ||
            (!ids.contains(id)&&asMap(actors[id])['npc']!=true)))) {
      throw const FormatException('遭遇顺序或当前回合已损坏');
    }
    final spell=asMap(data['spell']);
    final targets=asList(spell['targets']);
    final rest=asMap(data['rest']);
    final checks=asMap(data['focusChecks']);
    if ([data['spell'],data['rest'],data['combatPending'],if(checks.isNotEmpty)checks].where((v)=>v!=null).length>1 ||
        data['spell']!=null && (spell['id'] is! String||!actors.containsKey(spell['caster'])||targets.isEmpty||targets.any((id)=>!actors.containsKey(id))||targets.toSet().length!=targets.length||asMap(spell['roll'])['raw'] is! int||spell['responses'] is! Map||asMap(spell['responses']).keys.any((k)=>!targets.contains(k)))||
        data['rest']!=null && (encounter.isNotEmpty||asList(rest['ids']).isEmpty||asList(rest['ids']).any((k)=>!ids.contains(k)))||
        checks.entries.any((e)=>asMap(actors[e.key])['focus']==null||e.value is! int)){
      throw const FormatException('施法或休息待办不完整');
    }
    if (data['combatPending'] != null &&
        (pending['id'] is! String ||
        (pending['kind']=='reaction' ? !order.contains(pending['actor']) ||
            (pending['prepared']!=true && pending['target']!=encounter['active']) :
          pending['kind']!='damage' || !actors.containsKey(pending['target']) ||
          asList(pending['lines']).isEmpty))) {
      throw const FormatException('战斗待办数据不完整');
    }
    for (final e in asMap(data['requests']).entries) {
      final request = asMap(e.value);
      if (request['id'] != e.key ||
          request['actorId'] == null ||
          asMap(bindings[request['seat']])['actorId'] != request['actorId']) {
        throw const FormatException('未完成的检定找不到所属角色');
      }
    }
    return id;
  }

  static Map<String, Object?> initial(Map meta) => {
    'sessionId': meta['sessionId'],
    'revision': 0,
    'phase': 'lobby',
    'bindings': <String, Object?>{},
    'actors': <String, Object?>{},
    'requests': <String, Object?>{},
    'history': <Object?>[],
    'receipts': <String, Object?>{},
  };

  static Map<String, Object?> select(Map source, List<String> keys) => {
    for (final key in keys)
      if (source.containsKey(key)) key: roomClone(source[key]),
  };
}
