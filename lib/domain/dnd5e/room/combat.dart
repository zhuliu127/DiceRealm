// ============================================================
// combat.dart — 遭遇战指令、先攻队列、回合权限及伤害预览。
// ============================================================
import 'dart:math' as math;

import '../../js_compat.dart';
import '../../room_model_state.dart';
import '../../room_types.dart';
import 'checks.dart';
import 'hit_points.dart';
import '../dnd5e_data.dart';
import 'magic.dart';
part 'spells.dart';
part 'camp.dart';
part 'prep_deploy.dart';

/// 每条操作只修改本次指令持有的副本，拒绝时由调用方丢弃。
class EncounterCommand {
  EncounterCommand(this.table, this.p, this.seat, this.seq, this.rng);
  final Unit table, p;
  final String seat;
  final int seq;
  final JsRng rng;
  late final actors = asMap(table['actors']);
  late final links = asMap(table['bindings']);
  late final battle = asMap(table['encounter']);
  late final order = asList(battle['order']);
  late final done = asList(battle['done']);
  late final wait = asMap(table['combatPending']);
  late final op = p['move'];
  late final dm = seat == kHostSeat;
  late final mine = asMap(links[seat])['actorId'];
  late final current = battle['active'];
  late final source = jsStr(p['actor'] ?? '');
  late final target = jsStr(p['target'] ?? '');
  Unit actor(Object? id) {
    final a = asMap(actors[id]);
    if (a.isEmpty || (!dm && a['hidden'] == true)) rejectBattle('单位不可用');
    return a;
  }

  Unit participant(String id) {
    final a = actor(id);
    if (!order.contains(id)) rejectBattle('单位不在本次遭遇中');
    return a;
  }

  void authority() {
    if (!dm) rejectBattle('仅 DM 可操作');
  }

  void control(String id) {
    if (!dm && id != mine) rejectBattle('不能操作其他角色');
  }

  String need(String key, [int max = 80]) {
    final value = cleanText(p[key] ?? '', max);
    if (value.isEmpty) rejectBattle('请填写完整信息');
    return value;
  }

  void log(String text, {bool secret = false, String? recipient}) {
    final feed = asList(table['history']);
    feed.add({
      'seq': seq,
      'text': text,
      'label': '第 ${battle['round'] ?? 0} 轮'.replaceFirst('第 0 轮', '遭遇'),
      'visibility': secret
          ? 'dm'
          : recipient != null
          ? 'personal'
          : 'public',
      'to': ?recipient,
    });
    if (feed.length > 100) feed.removeRange(0, feed.length - 100);
  }

  void say(Unit a, String text, [Unit? other]) {
    log(
      '${a['name']} · $text',
      secret: a['hidden'] == true || other?['hidden'] == true,
    );
  }

  void execute({List<Unit> prepUnits = const []}) {
    if (p['revision'] != table['revision']) rejectBattle('局面已变化，请核对后重试');
    final staging =
        dm &&
        op == 'prep' &&
        p['mode'] == 'reserve' &&
        table['phase'] == 'lobby';
    if (!staging && table['phase'] != 'exploration') rejectBattle('请先开始或继续探索');
    if (!dm && asMap(links[seat])['ready'] != true) rejectBattle('尚未准备');
    if (op == 'request') {
      if (dm) rejectBattle('请选择更正');
      log('${actor(mine)['name']} 申请更正 · ${need('reason')}', recipient: seat);
      return;
    }
    if (wait.isNotEmpty) {
      if (p['pendingId'] != wait['id']) rejectBattle('请先处理当前待办');
      if (wait['kind'] == 'reaction' && op == 'respond') {
        respond();
        return;
      }
      if (wait['kind'] == 'damage' &&
          ['apply', 'cancel', 'revise'].contains(op)) {
        resolve();
        return;
      }
      rejectBattle('请先处理待办');
    }
    if (op == 'prep') {
      deployPrep(prepUnits);
      return;
    }
    if (op == 'npc') {
      createNpc();
      return;
    }
    if (op == 'start') {
      start();
      return;
    }
    if (op == 'adjust' || op == 'harm') {
      adjust();
      return;
    }
    if (op == 'death') {
      final a = actor(source);
      control(source);
      if (battle.isNotEmpty &&
          (source != current || battle['deathDue'] != true)) {
        rejectBattle('还未轮到死亡豁免');
      }
      final face = dm && p['manual'] != null
          ? bounded(p['manual'], 1, 20)
          : checkDie(a, rng, save: true);
      deathSave(a, face, blessing(actors, a, rng));
      if (battle.isNotEmpty) {
        battle['deathDue'] = false;
        if (face == 20 && conscious(a) && a['surprised'] != true) {
          a['reaction'] = true;
        }
      }
      say(
        a,
        '死亡豁免 $face · ${condition(a)} · ${jsNum(a['passed'])} 成功 / ${jsNum(a['failed'])} 失败',
      );
      if (a['lifeState'] == 'dead' && battle.isNotEmpty) remove(source);
      return;
    }
    if (op == 'reveal') {
      authority();
      final a = actor(source);
      if (a['npc'] != true) rejectBattle('仅能切换 NPC 的公开状态');
      a['hidden'] = a['hidden'] != true;
      say(a, a['hidden'] == true ? '转为隐藏' : '现身');
      return;
    }
    if (op == 'delete') {
      authority();
      if (actor(source)['npc'] != true || order.contains(source)) {
        rejectBattle('请先撤出单位');
      }
      actors.remove(source);
      return;
    }
    if (battle.isEmpty) rejectBattle('未开始战斗');
    if (op == 'finish') {
      authority();
      if (asMap(table['requests']).isNotEmpty) rejectBattle('还有未处理的检定');
      finish();
      return;
    }
    if (op == 'join') {
      authority();
      if (order.contains(source)) rejectBattle('已参战');
      enlist(source);
      final position = order.indexWhere(
        (s) =>
            jsNum(actor(s)['initiative']) < jsNum(actor(source)['initiative']),
      );
      if (position >= 0) {
        order.removeLast();
        order.insert(position, source);
      }
      if (asList(battle['spent']).contains(source)) {
        done.add(source);
        actor(source)['reaction'] = false;
      }
      return;
    }
    if (op == 'leave') {
      authority();
      if (asMap(table['requests']).isNotEmpty) rejectBattle('请先处理检定');
      participant(source);
      remove(source);
      return;
    }
    if (op == 'order') {
      authority();
      participant(source);
      final index = bounded(p['index'], 0, order.length - 1);
      order.remove(source);
      order.insert(index, source);
      log('DM 已调整先攻顺序');
      return;
    }
    final a = participant(source);
    if (op == 'react') {
      trigger(a);
      return;
    }
    if (source != current) rejectBattle('尚未轮到该单位');
    control(source);
    if (battle['deathDue'] == true) rejectBattle('需先完成死亡豁免');
    if (op == 'next') {
      if (asMap(table['requests']).isNotEmpty) rejectBattle('还有未处理的检定');
      advance();
      return;
    }
    if (!conscious(a) || a['surprised'] == true) rejectBattle('当前无法行动');
    switch (op) {
      case 'walk':
        if (immobile(a)) rejectBattle('当前无法移动');
        final distance = bounded(p['feet'], 1, 9999);
        final cost = distance * (p['difficult'] == true ? 2 : 1);
        if (jsNum(battle['feet']) < cost) rejectBattle('移动额度不足');
        battle['feet'] = jsNum(battle['feet']) - cost;
        say(a, '移动 $distance 尺 · 剩余 ${battle['feet']} 尺');
      case 'attack':
        attack(a, false);
      case 'action':
        action(a);
      default:
        rejectBattle('未知战斗指令');
    }
  }

  void createNpc() {
    authority();
    if (actors.values.map(asMap).where((a) => a['npc'] == true).length >= 30) {
      rejectBattle('请清理不再使用的单位');
    }
    final id = 'npc-$seq';
    final copy = p['copy'] != null;
    final base = copy ? actor(p['copy']) : p;
    if (copy && base['npc'] != true) rejectBattle('仅能复制 NPC');
    final names = actors.values.map(asMap).map((a) => a['name']).toSet();
    var number = 2;
    while (names.contains('${base['rootName']} $number')) {
      number++;
    }
    final name = copy ? '${base['rootName']} $number' : need('name', 30);
    final hp = bounded(base['maxHp'], 1, 99999);
    final stats = copy ? asMap(base['stats']) : p;
    final a = <String, Object?>{
      'id': id,
      'name': name,
      'npc': true,
      'rootName': base['rootName'] != null && copy ? base['rootName'] : name,
      'template': copy ? base['template'] : id,
      'hidden': base['hidden'] == true,
      'important': base['important'] == true,
      'stats': {
        'ac': bounded(stats['ac'], 0, 99),
        'speed': bounded(stats['speed'] ?? 30, 0, 999),
        'initiative': bounded(stats['initiative'], -99, 99),
      },
      'hp': hp,
      'maxHp': hp,
      'tempHp': 0,
      'lifeState': 'active',
      for (final k in [
        'privateName',
        'type',
        'size',
        'note',
        'resist',
        'immune',
        'vulnerable',
        'saves',
        'skillsText',
        'features',
        'avatar',
      ])
        k: cleanText(base[k] ?? '', 300),
      'weapons': copy
          ? roomClone(base['weapons'])
          : [
              {
                'name': need('weapon', 32),
                'attackBonus': bounded(p['hit'], -99, 99),
                'damage': '${need('dice', 40)} ${need('damageType', 18)}',
                'ranged': p['ranged'] == true,
              },
            ],
    };
    if (!copy) damageRoll(() => 0, need('dice', 40));
    actors[id] = a;
    log('已创建 $name', secret: true);
  }

  void start() {
    authority();
    if (battle.isNotEmpty || asMap(table['requests']).isNotEmpty) {
      rejectBattle('请先完成当前检定或战斗');
    }
    final ids = asList(p['ids']).map(jsStr).toSet();
    if (ids.length < 2 || ids.length > 36) rejectBattle('请至少选择两个不同单位');
    table['encounter'] = battle;
    battle.addAll({'id': 'e-$seq', 'round': 1, 'order': order, 'done': done});
    final shared = <Object?, int>{};
    for (final id in ids) {
      final a = actor(id);
      enlist(id);
      if (p['shared'] == true && a['npc'] == true) {
        a['initiative'] = shared.putIfAbsent(
          a['template'],
          () => jsNum(a['initiative']),
        );
      }
    }
    sortOrder();
    log('遭遇开始 · 先攻已确定');
    begin(order.first);
  }

  void enlist(String id) {
    final a = actor(id);
    if (a['npc'] != true &&
        !links.values
            .map(asMap)
            .any((b) => b['actorId'] == id && b['ready'] == true)) {
      rejectBattle('角色尚未准备');
    }
    if (['dead', 'out'].contains(a['lifeState'])) rejectBattle('该单位不能参战');
    final surprise = asList(p['surprise']).contains(id);
    final fixed = asMap(p['initiative'])[id];
    a.addAll({
      'initiative': fixed == null
          ? checkDie(a, rng) + jsNum(asMap(a['stats'])['initiative'])
          : bounded(fixed, -99, 199),
      'reaction': !surprise && conscious(a),
      'surprised': surprise,
    });
    order.add(id);
    if (battle['active'] != null) say(a, '增援入场');
  }

  void sortOrder() {
    final original = order.toList();
    order.sort((x, y) {
      final c = jsNum(actor(y)['initiative'])
          .compareTo(jsNum(actor(x)['initiative']));
      return c != 0 ? c : original.indexOf(x).compareTo(original.indexOf(y));
    });
  }

  void begin(Object? id) {
    final a = asMap(actors[id]);
    tickMagic(a, 1);
    a.remove('prepared');
    a.remove('help');
    a.remove('dodge');
    a['reaction'] = a['surprised'] != true && conscious(a);
    battle.addAll({
      'active': id,
      'turn': seq,
      'bonusSpell': false,
      'levelSpell': false,
      'surged': false,
      'action': true,
      'bonus': true,
      'feet': walkingSpeed(a),
      'strikes': 0,
      'disengaged': false,
      'deathDue': a['lifeState'] == 'down',
    });
  }

  void advance() {
    final a = asMap(actors[current]);
    if (order.contains(current)) {
      if (a['surprised'] == true) {
        a['surprised'] = false;
        a['reaction'] = conscious(a);
      }
      done.add(current);
    }
    final remaining = order.where((id) => !done.contains(id));
    if (remaining.isEmpty) {
      done.clear();
      battle.remove('spent');
      battle['round'] = jsNum(battle['round']) + 1;
    }
    begin(order.firstWhere((id) => !done.contains(id)));
  }

  void clear(Unit a) {
    if (a['readiedSpell'] != null) endFocus(a);
    for (final k in [
      'initiative',
      'shield',
      'help',
      'reaction',
      'surprised',
      'prepared',
      'dodge',
    ]) {
      a.remove(k);
    }
  }

  void remove(String id) {
    if (!order.remove(id)) return;
    if (done.contains(id) || current == id) {
      final spent = asList(battle.putIfAbsent('spent', () => <Object?>[]));
      if (!spent.contains(id)) spent.add(id);
    }
    done.remove(id);
    clear(asMap(actors[id]));
    if (order.isEmpty) {
      finish();
      return;
    }
    if (current == id) advance();
  }

  void finish() {
    for (final id in order) {
      clear(asMap(actors[id]));
    }
    table.remove('encounter');
    log('遭遇结束 · 保留当前伤势和消耗');
  }

  void useAction() {
    if (battle['action'] != true) rejectBattle('动作已使用');
    battle['action'] = false;
  }

  void strike(Unit a) {
    if (jsNum(battle['strikes']) == 0) {
      useAction();
      battle['strikes'] = strikes(a);
    }
    battle['strikes'] = jsNum(battle['strikes']) - 1;
  }

  void action(Unit a) {
    final kind = need('action');
    if (kind == '附赠动作') {
      if (battle['bonus'] != true) rejectBattle('附赠动作已使用');
      battle['bonus'] = false;
      say(a, '附赠动作 · ${need('detail')}');
      return;
    }
    if (kind == '推撞' || kind == '擒抱') {
      final b = participant(target);
      if (source == target) rejectBattle('请选择其他单位');
      strike(a);
      final x = checkDie(a, rng) + skill(a, 'athletics');
      final y =
          checkDie(b, rng) +
          math.max(skill(b, 'athletics'), skill(b, 'acrobatics'));
      say(
        a,
        '$kind ${b['name']} · $x 对 $y · ${x > y ? "成功，DM 处理位置与状态" : "维持原状"}',
        b,
      );
      return;
    }
    useAction();
    String detail = cleanText(p['detail'] ?? '', 90);
    switch (kind) {
      case '疾走':
        battle['feet'] = jsNum(battle['feet']) + walkingSpeed(a);
      case '撤离':
        battle['disengaged'] = true;
      case '闪避':
        a['dodge'] = true;
      case '预备':
        if (a['readiedSpell'] != null) rejectBattle('请先解除预备法术');
        a['prepared'] = need('detail');
      case '医药':
        final b = participant(target);
        if (b['lifeState'] != 'down') rejectBattle('目标未处于濒死');
        final result = checkDie(a, rng) + skill(a, 'medicine');
        if (result >= 10) setLife(b, 'stable');
        say(a, '医药 $result 对 DC 10 · ${b['name']} ${condition(b)}', b);
        return;
      case '搜索':
      case '躲藏':
        detail =
            '${battleDie(rng, 20) + skill(a, kind == '搜索' ? 'perception' : 'stealth')} · $detail';
      case '协助':
        final friend = participant(target);
        if (target == source ||
            !conscious(friend) ||
            friend['hidden'] == true ||
            a['hidden'] == true) {
          rejectBattle('请选择另一名可公开行动的单位');
        }
        a['help'] = target;
        say(a, '协助 ${friend['name']} · 下次攻击获得优势');
        return;
      case '使用物品':
      case '自定义':
        detail = need('detail');
      default:
        rejectBattle('请选择合法动作');
    }
    say(a, '$kind $detail');
  }

  int skill(Unit a, String key) {
    if (a['npc'] == true) {
      final name = const {
        'medicine': '医药',
        'perception': '察觉',
        'stealth': '隐匿',
        'acrobatics': '体操',
        'athletics': '运动',
      }[key];
      final m = RegExp('$name *([+-]?[0-9]+)')
          .firstMatch(jsStr(a['skillsText']));
      return m == null ? 0 : int.parse(m[1]!);
    }
    return checkBonus(a, 'skill', key);
  }

  void trigger(Unit a) {
    authority();
    if (a['reaction'] != true || !conscious(a) || a['surprised'] == true) {
      rejectBattle('该单位不能反应');
    }
    final ready = p['prepared'] == true;
    if (ready && a['prepared'] == null) rejectBattle('没有有效的预备动作');
    if (!ready && actor(current)['hidden'] == true && a['npc'] != true) {
      rejectBattle('请先公开借机攻击的目标');
    }
    if (!ready &&
        (source == current ||
            battle['disengaged'] == true ||
            !conscious(actor(current)))) {
      rejectBattle('无法触发借机攻击');
    }
    table['combatPending'] = {
      'kind': 'reaction',
      'id': 'r-$seq',
      'actor': source,
      'target': ready ? null : current,
      'prepared': ready,
    };
    say(a, ready ? '可执行预备动作' : '等待借机攻击响应', ready ? null : actor(current));
  }

  void respond() {
    if (source != wait['actor']) rejectBattle('反应已过期');
    control(source);
    final a = participant(source);
    table.remove('combatPending');
    if (p['decline'] == true) {
      say(a, '放弃本次反应');
      return;
    }
    if (a['reaction'] != true || !conscious(a)) rejectBattle('不能反应');
    a['reaction'] = false;
    if (wait['prepared'] == true) {
      final held = asMap(a['readiedSpell']);
      if (held.isNotEmpty) {
        endFocus(a);
        EncounterCommand(table, held, seat, seq, rng).cast(a, releasing: true);
        return;
      }
      say(a, '执行预备 · ${a.remove('prepared')}');
      return;
    }
    if (target != wait['target']) rejectBattle('借机目标已变化');
    attack(a, true);
  }

  void attack(Unit a, bool reaction) {
    final b = participant(target);
    if (target == source || ['dead', 'out'].contains(b['lifeState'])) {
      rejectBattle('目标无效');
    }
    final options = attackOptions(a);
    final weapon = options[bounded(p['weapon'], 0, options.length - 1)];
    if (reaction && weapon['ranged'] == true) rejectBattle('借机攻击需要近战武器');
    if (!reaction) strike(a);
    final cover = p['cover'] ?? 0;
    if (![0, 2, 5].contains(cover)) rejectBattle('全掩护无法直接攻击');
    final ammo = weapon['ammo'];
    if (ammo != null) {
      final pool = asMap(a.putIfAbsent('ammo', () => <String, Object?>{}));
      if (pool[ammo] != null) {
        final available = jsNum(pool[ammo]);
        if (available < 1) rejectBattle('弹药已用完');
        pool[jsStr(ammo)] = available - 1;
      }
    }
    final bonus =
        blessing(actors, a, rng) +
        jsNum(weapon['hit']) +
        bounded(p['adjust'] ?? 0, -99, 99);
    final ac =
        jsNum(asMap(b['stats'])['ac']) +
        jsNum(cover) +
        (b['shield'] == true ? 5 : 0);
    final helpers = order
        .map((id) => asMap(actors[id]))
        .where((u) => u['help'] == source)
        .toList();
    for (final helper in helpers) {
      helper.remove('help');
    }
    final inspired = p['inspiration'] == true;
    if (inspired && a['inspiration'] != true) rejectBattle('没有可用灵感');
    if (inspired) a['inspiration'] = false;
    final roll = attackRoll(
      rng,
      bonus,
      ac,
      advantage:
          p['adv'] == true ||
          attackEdge(a, b) ||
          inspired ||
          helpers.isNotEmpty,
      disadvantage: p['dis'] == true || attackPenalty(a, b),
    );
    final hit = roll['hit'] == true;
    final crit =
        hit && (roll['critical'] == true || (exposed(b) && p['close'] == true));
    final line =
        '${reaction ? "借机 · " : ""}${weapon['name']} → ${b['name']} · D20 ${asList(roll['rolls']).join("/")}，总值 ${roll['total']} · ${!hit
            ? "未命中"
            : crit
            ? "重击"
            : "命中"}';
    say(
      a,
      '$line${inspired ? " · 灵感" : ""}${helpers.isNotEmpty ? " · 协助" : ""}',
      b,
    );
    if (!hit) return;
    final parts = <Unit>[
      {
        ...damageRoll(rng, jsStr(weapon['dice']), critical: crit),
        'type': weapon['type'],
      },
    ];
    if (dm && jsTruthy(p['extra'])) {
      parts.add({
        ...damageRoll(rng, need('extra', 40), critical: crit),
        'type': cleanText(p['extraType'] ?? '', 20).isEmpty
            ? weapon['type']
            : need('extraType', 20),
      });
    }
    preview(b, parts, {
      'actor': source,
      'roll': roll,
      'ac': ac,
      'line': line,
      'critical': crit,
      if (job(a) == 'rogue' &&
          weapon['sneak'] == true &&
          a['sneakTurn'] != battle['turn'])
        'sneak': true,
      'melee': weapon['ranged'] != true,
    });
  }

  void preview(Unit b, List<Unit> parts, Unit info, {String? targetId}) {
    final totals = <String, int>{};
    for (final part in parts) {
      totals.update(
        jsStr(part['type']),
        (n) => n + jsNum(part['raw']),
        ifAbsent: () => jsNum(part['raw']),
      );
    }
    final lines = <Unit>[];
    for (final e in totals.entries) {
      bool has(String k) =>
          jsStr(b[k] ?? '').split(RegExp(r'[,，、\s]+')).contains(e.key);
      lines.add({
        'type': e.key,
        'value': e.value,
        'resist': has('resist'),
        'immune': has('immune'),
        'vulnerable': has('vulnerable'),
        'half': dm && p['half'] == true,
      });
    }
    table['combatPending'] = {
      'kind': 'damage',
      'id': 'd-$seq',
      'target': targetId ?? target,
      if (info['roll'] != null && canShield(b, battle)) 'shieldWindow': true,
      'parts': parts,
      'lines': lines,
      ...info,
    };
  }

  void resolve() {
    authority();
    final b = actor(wait['target']);
    final a = asMap(actors[wait['actor']]);
    table.remove('combatPending');
    if (op == 'cancel') {
      say(b, '取消待应用伤害 · ${need('reason')} · 已付消耗保留', a);
      return;
    }
    final lines = asList(wait['lines']).map(asMap).toList();
    if (op == 'revise') {
      final updates = asList(p['lines']);
      if (updates.length != lines.length) rejectBattle('预览已变化');
      for (int i = 0; i < lines.length; i++) {
        final m = asMap(updates[i]);
        for (final k in ['immune', 'resist', 'vulnerable', 'half']) {
          lines[i][k] = m[k] == true;
        }
        lines[i]['value'] = bounded(m['value'], 0, 99999);
      }
      wait['id'] = 'd-$seq';
      wait['correction'] = need('reason');
      table['combatPending'] = wait;
      log('DM 修订伤害预览 · ${wait['correction']}', secret: true);
      return;
    }
    final amount = damageTotal(wait);
    final knockout = p['knockout'] == true;
    if (knockout && wait['melee'] != true) rejectBattle('仅近战可击昏');
    hurtUnit(b, amount, critical: wait['critical'] == true, knockout: knockout);
    focusDamage(table, b, amount);
    final result = '受到 $amount 点伤害 · ${condition(b)}';
    say(b, result, a);
    if (a['hidden'] == true && b['hidden'] != true) say(b, result);
    if (['dead', 'out'].contains(b['lifeState']) && battle.isNotEmpty) {
      remove(jsStr(b['id']));
    }
    if (b['lifeState'] != 'down' && battle['active'] == b['id']) {
      battle['deathDue'] = false;
    }
  }

  void adjust() {
    authority();
    final b = actor(target);
    if (op == 'harm') {
      final parts = <Unit>[
        {'type': need('damageType', 18), 'raw': bounded(p['amount'], 0, 99999)},
      ];
      preview(b, parts, {
        'line': need('reason'),
        'critical': p['critical'] == true,
      });
      return;
    }
    final reason = need('reason');
    final kind = need('change');
    final amount = bounded(p['amount'] ?? 0, 0, 99999);
    switch (kind) {
      case '治疗':
        healUnit(b, amount);
      case '临时 HP':
        b['tempHp'] = amount;
      case '更正 HP':
        b['hp'] = bounded(amount, 0, jsNum(b['maxHp']));
        setLife(b, amount == 0 ? 'down' : 'active');
      case '稳定':
        if (b['lifeState'] != 'down') rejectBattle('无需稳定');
        setLife(b, 'stable');
      case '自然苏醒':
        if (b['lifeState'] != 'stable') rejectBattle('仅稳定者可苏醒');
        healUnit(b, 1);
      case '失能':
        b['disabled'] = true;
        b['reaction'] = false;
        b.remove('prepared');
        b.remove('dodge');
      case '解除失能':
        b['disabled'] = false;
      case '弹药':
        final pool = asMap(b.putIfAbsent('ammo', () => <String, Object?>{}));
        pool[need('weapon')] = amount;
      case '移动额度':
      case '动作':
      case '附赠动作':
      case '反应':
        if (battle.isEmpty ||
            !order.contains(target) ||
            (kind != '反应' && current != target)) {
          rejectBattle('请指定当前行动者');
        }
        if (kind == '移动额度') {
          battle['feet'] = amount;
        }
        if (kind == '动作') {
          battle['action'] = amount > 0;
          battle['strikes'] = 0;
        }
        if (kind == '附赠动作') battle['bonus'] = amount > 0;
        if (kind == '反应') {
          b['reaction'] = amount > 0 && b['surprised'] != true && conscious(b);
        }
      default:
        rejectBattle('不支持此项更正');
    }
    focusDamage(table, b, 0);
    if (battle.isNotEmpty && current == target && b['lifeState'] != 'down') {
      battle['deathDue'] = false;
    }
    log('${b['name']} · $kind $amount · $reason', secret: true);
    if (b['hidden'] != true) say(b, 'DM 已调整$kind · ${condition(b)}');
  }
}

int lineDamage(Unit line) => mitigate(
  jsNum(line['value']),
  half: line['half'] == true,
  immune: line['immune'] == true,
  resist: line['resist'] == true,
  vulnerable: line['vulnerable'] == true,
);
int damageTotal(Unit preview) =>
    asList(preview['lines'])
        .map(asMap)
        .fold(0, (int n, Unit l) => n + lineDamage(l));
