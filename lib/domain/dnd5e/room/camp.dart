// ============================================================
// camp.dart — 休息结算、状态来源、个人资源和战利品。
part of 'combat.dart';

void recover(Unit a, bool long, bool food) {
  if (long) {
    a['tempHp'] = 0;
    endFocus(a);
    if (food && jsNum(a['exhaustion']) > 0) {
      setExhaustion(a, jsNum(a['exhaustion']) - 1);
    }
    healUnit(a, jsNum(a['maxHp']));
  }
  for (final e in asMap(a['pools']).entries) {
    final pool = asMap(e.value);
    final max = jsNum(pool['max']);
    if (e.key == 'hitDice') {
      if (long) {
        pool['remaining'] = math.min(
          max,
          left(a, e.key) + math.max(1, max ~/ 2),
        );
      }
    } else if (pool['recovery'] != '手动' &&
        (long ||
            e.key.startsWith('pact.') ||
            e.key == 'surge' ||
            pool['recovery'] == '短休')) {
      pool['remaining'] = max;
    }
  }
}

extension Camp on EncounterCommand {
  void restAction() {
    if (battle.isNotEmpty || asMap(table['requests']).isNotEmpty) {
      rejectBattle('请先结束战斗与检定');
    }
    final rest = asMap(table['rest']);
    if (rest.isEmpty) {
      authority();
      if (op == 'clock') {
        final n = bounded(p['rounds'], 1, 100000);
        for (final a in actors.values.map(asMap)) {
          tickMagic(a, n);
        }
        log('时间推进 $n 轮');
        return;
      }
      final ids = asList(p['ids']).map(jsStr).toSet();
      if (op != 'startRest' || p['confirmed'] != true || ids.isEmpty) {
        rejectBattle('请确认休息条件');
      }
      for (final id in ids) {
        final a = actor(id);
        if (!links.values
                .map(asMap)
                .any((b) => b['actorId'] == id && b['ready'] == true) ||
            jsNum(a['hp']) < 1 ||
            a['lifeState'] != 'active') {
          rejectBattle('请核对休息人员和 HP');
        }
      }
      table['rest'] = {
        'ids': ids.toList(),
        'long': p['long'] == true,
        'food': p['food'] == true,
      };
      log('开始${p['long'] == true ? '长' : '短'}休');
      return;
    }
    final ids = asList(rest['ids']);
    final long = rest['long'] == true;
    if (op == 'die') {
      control(source);
      if (long || !ids.contains(source)) rejectBattle('不在短休中');
      final a = actor(source);
      if (a['hp'] == a['maxHp']) rejectBattle('已满血');
      spend(a, 'hitDice');
      final die = jsStr(asMap(asMap(a['pools'])['hitDice'])['die']);
      final face = battleDie(
        rng,
        bounded(int.tryParse(die.replaceFirst('d', '')), 4, 12),
      );
      final amount = math.max(0, face + checkBonus(a, 'ability', 'con'));
      if (amount > 0) healUnit(a, amount);
      say(a, '生命骰 $die 掷出 $face · 治疗 $amount · HP ${a['hp']}');
      return;
    }
    authority();
    if (op != 'finishRest') rejectBattle('请先完成休息');
    for (final a in actors.values.map(asMap)) {
      tickMagic(a, long ? 4800 : 600);
    }
    for (final id in ids) {
      recover(actor(id), long, rest['food'] == true);
    }
    table.remove('rest');
    log('休息结束 · 已按来源恢复资源');
  }

  void manage(Unit a) {
    if (op == 'consume') {
      control(source);
      if (!conscious(a) ||
          a['surprised'] == true ||
          battle.isNotEmpty && source != current) {
        rejectBattle('当前不能使用物品');
      }
      final kind = need('kind');
      final key = need('key', 40);
      final qty = bounded(p['amount'], 1, 999999);
      if (kind != 'loot' && kind != 'currency') {
        rejectBattle('来源无效');
      }
      final amounts = kind == 'loot'
          ? asMap(a['loot'])
          : asMap(buildOf(a)['currency']);
      final n = jsNum(amounts[key]);
      if (qty > n) {
        rejectBattle('持有数量不足');
      }
      if (battle.isNotEmpty) {
        useAction();
      }
      amounts[key] = n - qty;
      say(a, '使用 $key × $qty');
      return;
    }
    if (op == 'take') {
      control(source);
      final g = asMap(a.remove('gift'));
      if (g.isEmpty || p['gift'] != g['id']) rejectBattle('奖励已过期');
      if (p['accept'] != true) {
        say(a, '退回奖励');
        return;
      }
      final type = jsStr(g['type']);
      final name = jsStr(g['name']);
      final data = buildOf(a);
      final item = type == 'item' || type == 'ammo';
      final map = item
          ? asMap(
              a.putIfAbsent(
                type == 'item' ? 'loot' : 'ammo',
                () => <String, Object?>{},
              ),
            )
          : type == 'xp'
          ? data
          : asMap(data.putIfAbsent('currency', () => <String, Object?>{}));
      final key = item ? name : type;
      map[key] = jsNum(map[key]) + jsNum(g['amount']);
      if (type == 'item') {
        final counts = asMap(
          a.putIfAbsent('lootIssued', () => <String, Object?>{}),
        );
        counts[key] = jsNum(counts[key]) + jsNum(g['amount']);
      }
      say(a, '领取 $key × ${g['amount']}');
      return;
    }
    if (op == 'useResource') {
      control(source);
      final key = need('pool');
      if (!key.startsWith('custom.') ||
          !conscious(a) ||
          a['surprised'] == true ||
          battle.isNotEmpty && source != current) {
        rejectBattle('无法使用能力');
      }
      spend(a, key);
      say(
        a,
        '使用 ${asMap(asMap(a['pools'])[key])['name']} · 剩余 ${left(a, key)}',
      );
      return;
    }
    authority();
    if (op == 'reward') {
      final type = need('type');
      if (a['npc'] == true ||
          a['gift'] != null ||
          ![
            'xp',
            'gp',
            'pp',
            'cp',
            'sp',
            'ep',
            'item',
            'ammo',
          ].contains(type)) {
        rejectBattle('请先处理待领取奖励');
      }
      a['gift'] = {
        'id': 'g-$seq',
        'type': type,
        'amount': bounded(p['amount'], 1, 999999),
        'name': ['item', 'ammo'].contains(type) ? need('name', 40) : type,
      };
      say(a, '有一份待领取奖励');
      return;
    }
    if (op == 'resource') {
      final pools = asMap(a['pools']);
      final max = bounded(p['amount'], 1, 999);
      if (a['npc'] == true ||
          pools.length > 40 ||
          !['短休', '长休', '手动'].contains(p['recovery'])) {
        rejectBattle('资源配置无效');
      }
      pools['custom.$seq'] = {
        'name': need('name', 40),
        'max': max,
        'remaining': max,
        'recovery': p['recovery'],
      };
      say(a, '新增资源 ${need('name', 40)}');
      return;
    }
    final effects = asMap(a.putIfAbsent('effects', () => <String, Object?>{}));
    if (op == 'removeStatus') {
      if (effects.remove(p['effect']) == null) rejectBattle('状态已解除');
      say(a, '解除指定来源的状态');
    } else {
      final name = need('name', 24);
      if (name == '力竭') {
        final oldSpeed = walkingSpeed(a);
        setExhaustion(a, bounded(p['amount'], 0, 6));
        if (battle.isNotEmpty && source == current) {
          battle['feet'] = math.max(
            0,
            jsNum(battle['feet']) + walkingSpeed(a) - oldSpeed,
          );
        }
        if (a['lifeState'] == 'dead') {
          remove(source);
        }
        say(a, '力竭 ${a['exhaustion']} 级');
      } else {
        if (effects.length >= 50) rejectBattle('状态数量达到上限');
        final rounds = bounded(p['rounds'] ?? 0, 0, 99999);
        effects['f-$seq'] = {
          'name': name,
          'source': need('note', 100),
          'start': seq,
          if (rounds > 0) 'rounds': rounds,
        };
        say(a, '获得 $name');
      }
    }
    a['magicDisabled'] = blocksAction(a);
    if (immobile(a)) a.remove('dodge');
    if (!conscious(a)) {
      endFocus(a);
      a['reaction'] = false;
      a.remove('dodge');
      a.remove('prepared');
    }
  }
}
