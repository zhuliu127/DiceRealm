// ============================================================
// exploration.dart — 2014 版探索检定、待办和逐席线索。
// ============================================================
import '../../js_compat.dart';
import '../../room_model_state.dart';
import '../../room_types.dart';
import '../dnd5e_data.dart';
import 'checks.dart';
import 'magic.dart';

typedef Row = Map<String, Object?>;
Never invalid(String message) => throw FormatException(message);
String checkTitle(String kind, String key) {
  if (kind == 'skill') return dnd5eSkills.firstWhere((s) => s.id == key).name;
  final label = dnd5eAbilities.firstWhere((s) => s.key == key).name;
  return kind == 'save' ? '$label豁免' : '$label检定';
}

int _limited(Object? v, int min, int max) {
  if (v is! int || v < min || v > max) invalid('数值超出范围');
  return v;
}

void explore(Row table, Row p, String sender, int seq, JsRng rng) {
  final dm = sender == kHostSeat;
  final op = p['op'];
  final pending = asMap(table['requests']);
  final bindings = asMap(table['bindings']);
  final actors = asMap(table['actors']);
  final feed = asList(table['history']);
  final groups = asMap(table.putIfAbsent('groups', () => <String, Object?>{}));
  void record(Row log) {
    feed.add({...log, 'seq': seq});
    while (feed.length > 100) {
      feed.removeAt(0);
    }
  }

  Row actorOf(String seat) {
    final b = asMap(bindings[seat]);
    if (b['ready'] != true || b['review'] != 'approved') invalid('角色尚未准备');
    return asMap(actors[b['actorId']]);
  }

  if (op == 'dnd.cancel') {
    if (!dm) invalid('仅 DM 可以取消检定');
    final item = asMap(pending.remove(p['requestId']));
    if (item.isEmpty) invalid('检定已处理');
    final gid = item['group'];
    if (gid != null) {
      groups.remove(gid);
      pending.removeWhere((_, v) => asMap(v)['group'] == gid);
    }
    record({
      'text': 'DM 取消了${item['label']}请求',
      'visibility': item['visibility'],
      'to': item['seat'],
    });
    return;
  }
  if (table['phase'] != 'exploration') invalid('当前未在探索');
  if (op == 'dnd.clue') {
    final text = cleanText(p['text'] ?? '', 500);
    final seat = p['seat'];
    if (!dm || text.isEmpty || (seat != '*' && !bindings.containsKey(seat))) {
      invalid('线索或接收席位无效');
    }
    record({
      'visibility': seat == '*' ? 'public' : 'personal',
      'to': seat,
      'text': text,
      'label': 'DM 线索',
    });
    return;
  }
  if (op == 'dnd.dice') {
    final dice = RegExp(r'^(\d{1,2})?[dD](4|6|8|10|12|20|100)([+-]\d{1,3})?$')
        .firstMatch(jsStr(p['dice']).trim());
    if (dice == null) invalid('请输入例如 2d6+3 的骰式');
    final n = _limited(int.parse(dice[1] ?? '1'), 1, 30);
    final size = int.parse(dice[2]!);
    final mod = int.parse(dice[3] ?? '0');
    final rolls = [for (int i = 0; i < n; i++) (rng() * size).floor() + 1];
    record({
      'visibility': dm && p['dark'] == true ? 'dm' : 'public',
      'actor': dm ? 'DM' : actorOf(sender)['name'],
      'label': dice[0],
      'rolls': rolls,
      'bonus': mod,
      'total': rolls.reduce((a, b) => a + b) + mod,
    });
    return;
  }
  if (op == 'dnd.inspiration') {
    if (!dm) invalid('仅 DM 能授予灵感');
    final a = actorOf(jsStr(p['seat']));
    a['inspiration'] = p['grant'] == true;
    record({
      'visibility': 'personal',
      'to': p['seat'],
      'text': a['inspiration'] == true ? 'DM 授予灵感' : 'DM 收回灵感',
    });
    return;
  }
  final answer = op == 'dnd.check.answer';
  final request = op == 'dnd.check.request';
  if (request && !dm) invalid('仅 DM 可发起指定检定');
  final input = answer ? asMap(pending[p['requestId']]) : p;
  if (answer && (input.isEmpty || (!dm && input['seat'] != sender))) {
    invalid('该检定不属于你或已处理');
  }
  final seats = answer
      ? [jsStr(input['seat'])]
      : !dm
      ? [sender]
      : p['seats'] is List
      ? asList(p['seats']).map(jsStr).toSet().toList()
      : [jsStr(p['seat'])];
  if (seats.isEmpty || seats.length > 6) invalid('请选择目标');
  final dc = dm || answer ? input['dc'] : null;
  if (dc != null) _limited(dc, 0, 99);
  final vis = dm || answer ? input['visibility'] ?? 'public' : 'public';
  if (!const ['public', 'personal', 'dm'].contains(vis)) invalid('无效的公开范围');
  final type = request ? input['groupType'] : null;
  if (type != null &&
      (!const ['contest', 'group'].contains(type) ||
          seats.length < 2 ||
          vis == 'personal' ||
          (type == 'contest' && seats.length != 2) ||
          (type == 'group' && (dc == null || input['kind'] == 'save')))) {
    invalid('团体检定需要 DC 且不能使用豁免；对抗需恰好两人');
  }
  final gid = answer
      ? input['group']
      : type == null
      ? null
      : 'batch-$seq';
  if (type != null) {
    groups[gid as String] = {
      'type': type,
      'seats': seats,
      'results': <String, Object?>{},
    };
  }
  for (final seat in seats) {
    final actor = actorOf(seat);
    if (answer && input['actorId'] != actor['id']) invalid('目标已变更');
    final second = type == 'contest' && seat == seats.last;
    final kind = jsStr(
      second ? input['otherKind'] ?? input['kind'] : input['kind'],
    );
    final key = jsStr(
      second ? input['otherKey'] ?? input['key'] : input['key'],
    );
    final ability = input['ability'];
    var bonus = checkBonus(actor, kind, key);
    if (kind == 'ability') bonus += jsNum(asMap(actor['stats'])['jackOfAllTrades']);
    final label = checkTitle(kind, key);
    if (kind == 'skill' && ability != null) {
      final source = dnd5eSkills.firstWhere((s) => s.id == key).ability;
      bonus +=
          checkBonus(actor, 'ability', jsStr(ability)) -
          checkBonus(actor, 'ability', source);
    }
    final adj = _limited(input['adjustment'] ?? 0, -99, 99);
    final extra = _limited(input['extra'] ?? 0, -20, 20);
    if (!const [0, 4, 6, 8, 10, 12, 20].contains(extra.abs())) invalid('附加骰无效');
    final helper = dm && !answer ? input['helper'] : null;
    if (helper != null &&
        (helper is! String ||
            seats.length != 1 ||
            helper == seat ||
            kind == 'save' ||
            type != null)) {
      invalid('协助需要另一名已准备的角色，且仅可协助单人属性或技能检定');
    }
    final helpedBy = answer
        ? input['helpedBy']
        : helper is String
        ? actorOf(helper)['name']
        : null;
    final adv = input['advantage'] == true || helpedBy != null;
    final dis =
        input['disadvantage'] == true ||
        (kind == 'skill' && key == 'stealth' && (ability == null || ability == 'dex') &&
          asMap(actor['stats'])['stealthDisadv'] == true) ||
        (kind == 'save'
            ? saveDisadvantage(actor, key)
            : checkDisadvantage(actor));
    if (request && vis != 'dm' && input['passive'] != true) {
      if (pending.length >= 36) invalid('请先处理已有待办');
      final id = 'check-$seq-$seat';
      pending[id] = {
        'id': id,
        'seat': seat,
        'actorId': actor['id'],
        'dc': dc,
        'kind': kind,
        'key': key,
        'label': label,
        'visibility': vis,
        'advantage': adv,
        'helpedBy': ?helpedBy,
        'disadvantage': dis,
        'group': gid,
        'adjustment': adj,
        'extra': extra,
        'ability': ability,
        'mode': adv == dis
            ? 'normal'
            : adv
            ? 'advantage'
            : 'disadvantage',
      };
      continue;
    }
    final inspiration = p['inspiration'] == true;
    if (inspiration &&
        (actor['inspiration'] != true || input['passive'] == true)) {
      invalid('没有可用灵感');
    }
    if (inspiration) actor['inspiration'] = false;
    final manual = dm && p['manual'] != null
        ? _limited(p['manual'], 1, 20)
        : null;
    final add = extra == 0
        ? 0
        : extra.sign * ((rng() * extra.abs()).floor() + 1);
    final result = rollCheck(
      manual == null ? rng : () => (manual - 0.5) / 20,
      bonus + adj + add + (kind == 'save' ? blessing(actors, actor, rng) : 0),
      dc: dc as int?,
      advantage: manual == null && (adv || inspiration),
      disadvantage: manual == null && dis,
      passive: input['passive'] == true,
    );
    if (kind == 'save' && autoFailSave(actor, key)) {
      result.addAll({
        'auto': true,
        'rolls': <int>[],
        'total': 0,
        'success': false,
      });
    }
    record({
      ...result,
      if (input['passive'] == true)
        'base': (result['total'] as int) - bonus - adj - add,
      'actor': actor['name'],
      'label': label,
      'visibility': vis,
      'to': vis == 'personal' ? seat : null,
      'dc': dc,
      'detail': [
        if (result['auto'] == true) '状态导致自动失败',
        if (manual != null) 'DM 录入',
        if (answer && dm && manual == null) 'DM 代掷',
        if (input['passive'] == true) '被动',
        if (ability != null) '替换属性 $ability',
        if (helpedBy != null) '$helpedBy 协助',
        if (inspiration) '消耗灵感',
        if (adv || dis || inspiration)
          (adv || inspiration) == dis
              ? '优劣抵消'
              : dis
              ? '劣势'
              : '优势',
        if (adj != 0) '调整 $adj',
        if (extra != 0) '附加 ${extra < 0 ? '-' : ''}d${extra.abs()} 掷出 $add',
      ].join(' · '),
    });
    if (answer) pending.remove(input['id']);
    if (gid != null) {
      final group = asMap(groups[gid]);
      final results = asMap(group['results']);
      results[seat] = result;
      final list = asList(group['seats']);
      if (results.length == list.length) {
        String text;
        if (group['type'] == 'contest') {
          final a = list.first, b = list.last;
          final win = contest(
            jsNum(asMap(results[a])['total']),
            jsNum(asMap(results[b])['total']),
          );
          text = win == 'unchanged'
              ? '对抗平手，维持现状'
              : '对抗胜出 · ${actorOf(jsStr(win == 'left' ? a : b))['name']}';
        } else {
          final passed = results.values
              .map((v) => asMap(v)['success'] == true)
              .toList();
          text =
              '团体检定 ${passed.where((v) => v).length}/${passed.length} · ${groupPassed(passed) ? '通过' : '未通过'}';
        }
        record({'text': text, 'visibility': vis});
        groups.remove(gid);
      }
    }
  }
}
