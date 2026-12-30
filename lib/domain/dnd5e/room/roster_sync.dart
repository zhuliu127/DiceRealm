// ============================================================
// roster_sync.dart — 名册只写入明确选择的字段，生命与死亡豁免作为一致的状态组。
import 'dart:convert';

import '../../character.dart';
import '../../js_compat.dart';
import 'magic.dart';
import 'hit_points.dart';

const coinKeys = ['cp', 'sp', 'ep', 'gp', 'pp'];

class RosterDiff {
  RosterDiff(Character card, this.actor, this.session)
    : snapshot = jsonEncode(card.raw) {
    if (card.ruleSystemId != 'dnd5e' ||
        actor['npc'] == true ||
        session.isEmpty) {
      throw const FormatException('名册卡或房间不匹配');
    }
    final s = card.status;
    final b = asMap(card.raw['dnd5e']);
    final hp = jsNum(s['currentHP']);
    local = {
      'hp': hp,
      'tempHp': jsNum(s['tempHP']),
      'inspiration': s['inspiration'] == true,
      'lifeState': s['body'] == '死亡'
          ? 'dead'
          : hp > 0
          ? 'active'
          : s['unconscious'] == true && s['dying'] != true
          ? 'stable'
          : 'down',
      'passed': jsNum(s['deathSaveSuccess']),
      'failed': jsNum(s['deathSaveFail']),
      'xp': jsNum(b['xp']),
      for (final k in coinKeys) k: jsNum(asMap(b['currency'])[k]),
    };
    final seen = asMap(asMap(card.raw['_dndLoot'])[session]);
    for (final e in asMap(actor['loot']).entries) {
      final available = jsNum(e.value);
      final total = jsNum(asMap(actor['lootIssued'])[e.key] ?? available);
      final count = (total - jsNum(seen[e.key])).clamp(0, available);
      if (count > 0) items[e.key] = count;
    }
  }
  final String snapshot, session;
  final Unit actor;
  late final Unit local;
  late final room = snapshotFields(actor);
  late final entry = asMap(actor['entry']);
  final items = <String, int>{};
  String display(Unit data, String k) {
    if (data.isEmpty) return '未知';
    if (k == 'hp') {
      return '${data['hp']} ${condition(data)}${data['lifeState'] == 'down' ? ' ${data['passed']}/${data['failed']}' : ''}';
    }
    if (k == 'inspiration') return data[k] == true ? '有' : '无';
    return '${data[k]}';
  }

  Character merge(Set<String> selected) {
    final c = Character(asMap(jsonDecode(snapshot)));
    final s = c.status, b = asMap(c.raw['dnd5e']);
    if (selected.contains('hp')) {
      if (local['lifeState'] == 'dead' && room['lifeState'] != 'dead') {
        throw const FormatException('名册角色已死亡，不可通过房间同步复活');
      }
      if (jsNum(room['hp']) > jsNum(s['maxHP'])) {
        throw const FormatException('房内 HP 超过名册上限，请核对等级');
      }
      final life = room['lifeState'];
      s.addAll({
        'currentHP': room['hp'],
        'body': life == 'dead' ? '死亡' : '正常',
        'dying': life == 'down',
        'unconscious': life != 'active',
        'deathSaveSuccess': room['passed'],
        'deathSaveFail': room['failed'],
        '_hpTouched': true,
      });
    }
    if (selected.contains('tempHp')) s['tempHP'] = room['tempHp'];
    if (selected.contains('inspiration')) {
      s['inspiration'] = room['inspiration'];
    }
    if (selected.contains('xp')) b['xp'] = room['xp'];
    for (final k in coinKeys) {
      if (selected.contains(k)) asMap(b['currency'])[k] = room[k];
    }
    for (final e in items.entries) {
      if (!selected.contains('loot.${e.key}')) continue;
      final receipts = asMap(
        c.raw.putIfAbsent('_dndLoot', () => <String, Object?>{}),
      );
      asMap(receipts.putIfAbsent(session, () => <String, Object?>{}))[e.key] =
          asMap(actor['lootIssued'])[e.key] ?? asMap(actor['loot'])[e.key];
      c.raw['items'] = [
        ...asList(c.raw['items']),
        {
          'id': uid(),
          'name': e.key,
          'quantity': e.value,
          'description': '跑团奖励',
          'equipped': false,
        },
      ];
    }
    return c;
  }
}
