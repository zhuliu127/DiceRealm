// ============================================================
// spells.dart — 施法确认、反应窗口、群体豁免和逐来源专注。
part of 'combat.dart';

extension AdventureCommands on EncounterCommand {
  void adventure() {
    final sameSave =
        op == 'save' &&
        table['spell'] != null &&
        p['spellId'] == asMap(table['spell'])['id'];
    if ((!sameSave && p['revision'] != table['revision']) ||
        table['phase'] != 'exploration') {
      rejectBattle('局面已变化，请刷新后重试');
    }
    if (!dm && asMap(links[seat])['ready'] != true) rejectBattle('尚未准备');
    final checks = asMap(table['focusChecks']);
    if (checks.isNotEmpty) {
      if (op != 'focusSave' || checks[source] == null) rejectBattle('请先完成专注豁免');
      control(source);
      final a = actor(source);
      final dc = jsNum(checks.remove(source));
      final roll = saveRoll(a, 'con', dc);
      if (roll['success'] != true) endFocus(a);
      say(
        a,
        '专注豁免 ${roll['total']} / DC $dc · ${roll['success'] == true ? '维持' : '中断'}',
      );
      return;
    }
    if (wait.isNotEmpty) {
      if (p['pendingId'] != wait['id']) rejectBattle('响应已过期');
      if (op == 'shield' && wait['shieldWindow'] == true) {
        shield();
        return;
      }
      if (op == 'sneak') {
        sneak();
        return;
      }
      rejectBattle('请先完成伤害或反应');
    }
    final spell = asMap(table['spell']);
    if (spell.isNotEmpty) {
      resolveSpell(spell);
      return;
    }
    if (asMap(table['rest']).isNotEmpty) {
      restAction();
      return;
    }
    if (op == 'startRest' || op == 'clock') {
      restAction();
      return;
    }
    final a = actor(source);
    if (a['npc'] != true &&
        !links.values
            .map(asMap)
            .any((b) => b['actorId'] == source && b['ready'] == true)) {
      rejectBattle('角色未准备');
    }
    if (a['npc'] != true) initAdventure(a);
    if (op == 'status' ||
        op == 'removeStatus' ||
        op == 'reward' ||
        op == 'take' ||
        op == 'consume' ||
        op == 'resource' ||
        op == 'useResource') {
      manage(a);
      return;
    }
    control(source);
    if (op == 'stopFocus') {
      endFocus(a);
      say(a, '停止专注');
      return;
    }
    if (op == 'prepare' || op == 'approveSpells') {
      if (battle.isNotEmpty || !prepares(a)) rejectBattle('请在探索时准备法术');
      if (op == 'approveSpells') {
        authority();
        if (a['proposal'] == null) rejectBattle('没有待核对的准备列表');
        if (p['accept'] == true) a['preparedSpells'] = a['proposal'];
        a.remove('proposal');
      } else {
        final list = asList(p['ids']).map(jsStr).toSet();
        if (list.length > jsNum(a['limit']) ||
            list.any(
              (s) => !known(a).contains(s) || dnd5eSpellById(s)?.level == 0,
            )) {
          rejectBattle('超出准备数量或法术来源不符');
        }
        if (dm) {
          a['preparedSpells'] = list.toList();
          a.remove('proposal');
        } else {
          a['proposal'] = list.toList();
        }
      }
      say(a, '已更新法术准备申请');
      return;
    }
    if (!conscious(a) ||
        a['surprised'] == true ||
        battle.isNotEmpty &&
            (current != source || battle['deathDue'] == true)) {
      rejectBattle('当前不能主动施法或使用能力');
    }
    if (op == 'surge') {
      if (battle.isEmpty ||
          battle['surged'] == true ||
          battle['action'] == true ||
          surgeMax(a) == 0) {
        rejectBattle('本回合不可再使用动作如潮');
      }
      spend(a, 'surge');
      battle['surged'] = true;
      battle['action'] = true;
      say(a, '动作如潮 · 额外获得一个动作');
      return;
    }
    if (op != 'cast') rejectBattle('未知指令');
    cast(a);
  }

  Unit saveRoll(Unit a, String ability, int dc, {int cover = 0}) {
    final mod = a['npc'] == true
        ? jsNum(
            RegExp(
              '${const {'dex': '敏捷', 'con': '体质', 'wis': '感知', 'int': '智力', 'str': '力量', 'cha': '魅力'}[ability]} *([+-]?[0-9]+)',
            ).firstMatch(jsStr(a['saves'] ?? ''))?[1],
          )
        : checkBonus(a, 'save', ability);
    final auto = autoFailSave(a, ability);
    if (auto) return {'total': 0, 'success': false, 'auto': true};
    final manual = dm && p['manual'] != null
        ? bounded(p['manual'], 1, 20)
        : null;
    return rollCheck(
      manual == null ? rng : () => (manual - .5) / 20,
      mod + cover + blessing(actors, a, rng),
      dc: dc,
      advantage: manual == null && ability == 'dex' && dodging(a),
      disadvantage: manual == null && saveDisadvantage(a, ability),
    );
  }

  int cost(Unit a, int minimum) {
    if (minimum == 0) return 0;
    final pool = jsStr(p['pool']);
    if (!poolsFor(a, minimum).contains(pool)) rejectBattle('法术位环阶或来源不符');
    spend(a, pool);
    return jsNum(pool.split('.').last);
  }

  void shield() {
    final b = actor(source);
    control(source);
    if (wait['target'] != source) rejectBattle('不是你的反应');
    wait.remove('shieldWindow');
    if (p['decline'] == true) return;
    if (!canShield(b, battle)) rejectBattle('无法施放护盾术');
    cost(b, 1);
    b['shield'] = true;
    b['reaction'] = false;
    if (current == source) battle['levelSpell'] = true;
    final roll = asMap(wait['roll']);
    wait['ac'] = jsNum(wait['ac']) + 5;
    final miss = roll['face'] != 20 && jsNum(roll['total']) < jsNum(wait['ac']);
    if (miss) table.remove('combatPending');
    say(b, '护盾术 · AC +5 · ${miss ? '改判未命中' : '仍命中'}');
  }

  void sneak() {
    authority();
    final a = actor(wait['actor']);
    if (wait['sneak'] != true ||
        wait['shieldWindow'] == true ||
        battle.isEmpty ||
        a['sneakTurn'] == battle['turn'] ||
        job(a) != 'rogue') {
      rejectBattle('本次无法追加偷袭');
    }
    a['sneakTurn'] = battle['turn'];
    final dice = damageRoll(
      rng,
      '${(jsNum(a['level']) + 1) ~/ 2}d6',
      critical: wait['critical'] == true,
    );
    final line = asMap(asList(wait['lines']).first);
    line['value'] = jsNum(line['value']) + jsNum(dice['raw']);
    asList(wait['parts']).add({...dice, 'type': line['type']});
    wait.remove('sneak');
    wait['id'] = 'd-$seq';
    say(a, 'DM 确认偷袭 · 附加 ${dice['raw']}', actor(wait['target']));
  }

  void cast(Unit a, {bool releasing = false}) {
    final id = need('spell');
    final def = dnd5eSpellById(id);
    final custom = id == 'manual';
    if (custom) {
      authority();
    } else if (def == null || !available(a, id) || id == 'shield') {
      rejectBattle('法术不可用或需要反应时机');
    }
    final manual = custom || !automated.contains(id);
    if (manual) authority();
    final mode = manual ? need('mode') : id;
    if (manual && !['攻击', '豁免', '治疗', '固定伤害', '叙事'].contains(mode)) {
      rejectBattle('模板无效');
    }
    final title = custom ? need('name', 36) : def!.name;
    final base = custom ? bounded(p['base'], 0, 9) : def!.level;
    final bonus = id == 'healing_word' || manual && p['bonus'] == true;
    final concentration = id == 'bless' || manual && p['focus'] == true;
    final ready = !releasing && p['readySpell'] == true;
    if (ready && (manual || bonus || battle.isEmpty || a['prepared'] != null)) {
      rejectBattle('仅可在遭遇中预备一个动作施放的已适配法术');
    }
    if ((concentration || ready) &&
        a['focus'] != null &&
        p['replace'] != true) {
      rejectBattle('请确认替换当前专注');
    }
    final ids = asList(p['targets']).map(jsStr).toSet();
    if (ids.isEmpty || ids.length > 36) rejectBattle('请选择合法目标');
    final targets = <Unit>[];
    for (final s in ids) {
      final b = battle.isEmpty ? actor(s) : participant(s);
      if (['dead', 'out'].contains(b['lifeState']) ||
          b['npc'] != true &&
              !links.values
                  .map(asMap)
                  .any((e) => e['actorId'] == s && e['ready'] == true)) {
        rejectBattle('目标不可用');
      }
      targets.add(b);
    }
    if (!['fireball', 'bless', '豁免', '固定伤害', '叙事'].contains(mode) &&
        ids.length != 1) {
      rejectBattle('此法术只允许一个目标');
    }
    if (battle.isNotEmpty && !releasing) {
      if (bonus) {
        if (battle['bonus'] != true || battle['levelSpell'] == true) {
          rejectBattle('本回合无法施放附赠动作法术');
        }
        battle['bonus'] = false;
        battle['bonusSpell'] = true;
      } else {
        if (base > 0 && battle['bonusSpell'] == true) {
          rejectBattle('本回合只允许动作戏法');
        }
        useAction();
        if (base > 0) battle['levelSpell'] = true;
      }
    }
    final level = releasing ? jsNum(p['paidLevel']) : cost(a, base);
    if (ready) {
      final trigger = need('trigger');
      endFocus(a);
      a['prepared'] = '$title · $trigger';
      a['readiedSpell'] = {
        'actor': source,
        'spell': id,
        'paidLevel': level,
        'targets': ids.toList(),
        for (final key in ['adv', 'dis', 'cover'])
          if (p.containsKey(key)) key: p[key],
      };
      a['focus'] = {'name': '预备 · $title', 'rounds': 1};
      say(a, '预备 $title · 已支付消耗');
      return;
    }
    final stats = asMap(a['stats']);
    final mod =
        jsNum(stats['spellAttackBonus']) - jsNum(stats['proficiencyBonus']);
    final b = targets.first;
    if (concentration) {
      endFocus(a);
      if (id == 'bless' && ids.length > level + 2) rejectBattle('祝福术目标过多');
      a['focus'] = {
        'name': title,
        'targets': ids.toList(),
        'rounds': id == 'bless' ? 10 : bounded(p['duration'] ?? 10, 1, 99999),
      };
    }
    if (manual && p['saveTemplate'] == true) {
      final templates = asMap(
        table.putIfAbsent('templates', () => <String, Object?>{}),
      );
      if (templates.length >= 30 && !templates.containsKey(title)) {
        rejectBattle('模板数量已满');
      }
      templates[title] = {
        for (final k in [
          'spell',
          'mode',
          'name',
          'base',
          'dice',
          'damageType',
          'save',
          'dc',
          'attack',
          'duration',
          'bonus',
          'focus',
          'note',
        ])
          if (p.containsKey(k)) k: p[k],
      };
    }
    say(a, '施放 $title${level == 0 ? '' : ' · $level 环'}');
    if (mode == 'bless' || mode == '叙事') {
      if (mode == '叙事') say(a, need('note', 200));
      return;
    }
    if (['healing_word', 'cure_wounds', '治疗'].contains(mode)) {
      if (['构装', '不死', '亡灵', '构装生物', '不死生物'].contains(b['type'])) {
        rejectBattle('此治疗对该目标无效');
      }
      final roll = damageRoll(
        rng,
        manual ? need('dice', 40) : '${level}d${id == 'healing_word' ? 4 : 8}',
      );
      final amount = math.max(0, jsNum(roll['raw']) + (manual ? 0 : mod));
      if (amount > 0) healUnit(b, amount);
      say(b, '$title · 治疗 $amount');
      return;
    }
    final type = manual ? need('damageType', 18) : '火焰';
    if (mode == 'fire_bolt' || mode == '攻击') {
      final cover = p['cover'] ?? 0;
      if (![0, 2, 5].contains(cover)) rejectBattle('掩护无效');
      final ac =
          jsNum(asMap(b['stats'])['ac']) +
          jsNum(cover) +
          (b['shield'] == true ? 5 : 0);
      final hit = attackRoll(
        rng,
        (manual
                ? bounded(p['attack'], -99, 99)
                : jsNum(stats['spellAttackBonus'])) +
            blessing(actors, a, rng),
        ac,
        advantage: p['adv'] == true || attackEdge(a, b),
        disadvantage: p['dis'] == true || attackPenalty(a, b),
      );
      final line =
          '$title → ${b['name']} · 攻击 ${hit['total']} · ${hit['hit'] == true ? '命中' : '未命中'}';
      say(a, line, b);
      if (hit['hit'] != true) return;
      final lv = jsNum(a['level']);
      final crit = hit['critical'] == true;
      final dice = manual
          ? need('dice', 40)
          : '${lv >= 17
                ? 4
                : lv >= 11
                ? 3
                : lv >= 5
                ? 2
                : 1}d10';
      preview(
        b,
        [
          {...damageRoll(rng, dice, critical: crit), 'type': type},
        ],
        {
          'line': line,
          'actor': source,
          'roll': hit,
          'ac': ac,
          'critical': crit,
          'melee': false,
        },
        targetId: ids.first,
      );
      return;
    }
    final save = mode != '固定伤害';
    final ability = manual ? jsStr(p['save'] ?? 'dex') : 'dex';
    if (!['str', 'dex', 'con', 'int', 'wis', 'cha'].contains(ability)) {
      rejectBattle('豁免属性错误');
    }
    final roll = damageRoll(rng, manual ? need('dice', 40) : '${level + 5}d6');
    table['spell'] = {
      'id': 's-$seq',
      'caster': source,
      'spell': id,
      if (title == '魔法飞弹' && !save)
        'missileReactions': [
          for (final t in targets)
            if (canShield(t, battle)) t['id'],
        ],
      'title': title,
      'type': type,
      'roll': roll,
      'dc': manual && save
          ? bounded(p['dc'], 1, 99)
          : jsNum(stats['spellSaveDC']),
      'ability': ability,
      'responses': <String, Object?>{},
      'targets': ids.toList(),
      'save': save,
    };
  }

  void resolveSpell(Unit spell) {
    if (p['spellId'] != spell['id']) rejectBattle('已过期的施法');
    final ids = asList(spell['targets']);
    final results = asMap(spell['responses']);
    if (op == 'scope') {
      authority();
      if (spell['spell'] != 'fireball') rejectBattle('仅火球术可修订范围');
      final next = asList(p['ids']).map(jsStr).toSet();
      if (next.isEmpty || next.length > 36 || !next.containsAll(results.keys)) {
        rejectBattle('不得移除已答目标，至少选择一个目标');
      }
      for (final id in next) {
        final b = battle.isEmpty ? actor(id) : participant(id);
        if (['dead', 'out'].contains(b['lifeState']) ||
            b['npc'] != true &&
                !links.values
                    .map(asMap)
                    .any((e) => e['actorId'] == id && e['ready'] == true)) {
          rejectBattle('目标不可用');
        }
      }
      spell['targets'] = next.toList();
      log('DM 已核对火球术范围 · ${next.length} 名目标', secret: true);
      return;
    }
    final reactions = asList(spell['missileReactions']);
    if (op == 'missile') {
      control(source);
      if (!reactions.remove(source)) rejectBattle('不在反应窗口');
      if (p['decline'] == true) return;
      final b = actor(source);
      if (!canShield(b, battle)) rejectBattle('无法施放护盾术');
      cost(b, 1);
      b['reaction'] = false;
      b['shield'] = true;
      if (current == source) battle['levelSpell'] = true;
      say(b, '护盾术 · 免疫魔法飞弹');
      return;
    }
    if (op == 'save') {
      control(source);
      if (spell['save'] != true ||
          !ids.contains(source) ||
          results.containsKey(source)) {
        rejectBattle('已经应答或目标错误');
      }
      final a = actor(source);
      final cover = dm && spell['ability'] == 'dex' ? p['cover'] ?? 0 : 0;
      if (![0, 2, 5].contains(cover)) rejectBattle('掩护无效');
      results[source] = saveRoll(
        a,
        jsStr(spell['ability']),
        jsNum(spell['dc']),
        cover: jsNum(cover),
      );
      return;
    }
    authority();
    if (op == 'abort') {
      log('DM 中止施法 · ${need('reason')} · 保留消耗');
      table.remove('spell');
      return;
    }
    if (op != 'settle' ||
        reactions.isNotEmpty ||
        spell['save'] == true && results.length != ids.length) {
      rejectBattle('还有待答目标');
    }
    final removeIds = <String>[];
    for (final id in ids) {
      final b = actor(id);
      final amount = spellAmount(spell, b, asMap(asMap(p['overrides'])[id]));
      hurtUnit(b, amount);
      focusDamage(table, b, amount);
      say(b, '${spell['title']} · 受到 $amount 点${spell['type']}伤害');
      if (['out', 'dead'].contains(b['lifeState'])) removeIds.add(jsStr(id));
    }
    table.remove('spell');
    for (final id in removeIds.where((s) => s != current)) {
      remove(id);
    }
    if (removeIds.contains(current)) remove(jsStr(current));
  }
}

int spellAmount(Unit spell, Unit b, Unit override) {
  bool test(String k) => override[k] is bool
      ? override[k] == true
      : jsStr(b[k] ?? '').split(RegExp(r'[,，、\s]+')).contains(spell['type']);
  if (spell['title'] == '魔法飞弹' && b['shield'] == true) return 0;
  return mitigate(
    jsNum(asMap(spell['roll'])['raw']),
    half: asMap(asMap(spell['responses'])[b['id']])['success'] == true,
    immune: test('immune'),
    resist: test('resist'),
    vulnerable: test('vulnerable'),
  );
}
