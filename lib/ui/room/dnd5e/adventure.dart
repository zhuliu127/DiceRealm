// ============================================================
// adventure.dart — 房内资源、施法与待办。弹窗只收集意图。
part of 'table.dart';

String _poolLabel(String k, Data p) => switch (k) {
  'hitDice' => '生命骰 ${p['die']}',
  'surge' => '动作如潮',
  _ => roomText(
    p['name'] ??
        '${k.startsWith('pact') ? '契约位' : '法术位'} ${k.split('.').last} 环',
  ),
};
const _abilities = {
  'str': '力量',
  'dex': '敏捷',
  'con': '体质',
  'wis': '感知',
  'int': '智力',
  'cha': '魅力',
};
const _casting = {
  'fire_bolt': '动作 · 120 尺 · 言语、姿势 · 远程攻击',
  'cure_wounds': '动作 · 接触 · 言语、姿势',
  'healing_word': '附赠动作 · 60 尺 · 言语',
  'shield': '受到命中时反应 · 自身 · 言语、姿势',
  'bless': '动作 · 30 尺 · 言语、姿势、材料 · 专注 10 轮',
  'fireball': '动作 · 150 尺 · 言语、姿势、材料 · 敏捷豁免',
};

extension _Arts on _BattlePanel {
  Data get spell => asMap(data['spell']);
  Data get rest => asMap(data['rest']);
  Data get checks => asMap(data['focusChecks']);
  bool get busy =>
      spell.isNotEmpty ||
      rest.isNotEmpty ||
      checks.isNotEmpty ||
      pending['shieldWindow'] == true;
  Future<void> act(String op, [Data args = const {}]) => send('dnd.adventure', {
    ...args,
    'move': op,
    'revision': data['revision'],
    'pendingId': pending['id'],
    'spellId': spell['id'],
  });
  Future<void> respondSave(BuildContext ctx, String id, String move) async {
    final args = <String, Object?>{'actor': id};
    if (dm) {
      final x = await _sheet<Data>(
        ctx,
        StatefulBuilder(
          builder: (c, update) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${name(id)} · DM 代答'),
              if (spell['ability'] == 'dex')
                row([
                  for (final n in [0, 2, 5])
                    ChoiceChip(
                      label: Text('掩护 +$n'),
                      selected: (args['cover'] ?? 0) == n,
                      onSelected: (_) => update(() => args['cover'] = n),
                    ),
                ]),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: '指定 D20 骰面，留空由主机掷骰',
                ),
                keyboardType: TextInputType.number,
                onChanged: (s) =>
                    args['manual'] = s.isEmpty ? null : int.tryParse(s) ?? 0,
              ),
              button('确认代答', () => Navigator.pop(c, args), primary: true),
            ],
          ),
        ),
      );
      if (x == null || !ctx.mounted) return;
    }
    await act(move, args);
  }

  Future<void> settle(BuildContext context) async {
    final overrides = <String, Data>{};
    final ids = asList(spell['targets']).map(roomText);
    for (final id in ids) {
      overrides[id] = {
        for (final k in ['immune', 'resist', 'vulnerable'])
          k: roomText(actor(id)[k])
              .split(RegExp(r'[,，、\s]+'))
              .contains(spell['type']),
      };
    }
    final ok = await _sheet<bool>(
      context,
      StatefulBuilder(
        builder: (c, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${spell['title']} · ${asMap(spell['roll'])['raw']} ${spell['type']} · 核对减免',
              style: Theme.of(c).textTheme.titleMedium,
            ),
            for (final id in ids) ...[
              const Divider(),
              Text(
                '${name(id)} · ${asMap(asMap(spell['responses'])[id])['success'] == true ? '豁免减半' : '全额'} · 承受 ${spellAmount(spell, actor(id), overrides[id]!)}',
              ),
              row([
                for (final e in const {
                  'resist': '抗性',
                  'immune': '免疫',
                  'vulnerable': '易伤',
                }.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: overrides[id]![e.key] == true,
                    onSelected: (v) => update(() => overrides[id]![e.key] = v),
                  ),
              ]),
            ],
            button('确认应用全部伤害', () => Navigator.pop(c, true), primary: true),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await act('settle', {'overrides': overrides});
    }
  }

  Future<void> scope(BuildContext ctx) async {
    final selected = asList(spell['targets']).map(roomText).toSet();
    final ok = await _sheet<bool>(
      ctx,
      StatefulBuilder(
        builder: (c, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('核对火球术范围 · 已豁免的目标保留本次结果'),
            for (final id in fighting ? order : roster)
              if (!['dead', 'out'].contains(actor(id)['lifeState']))
                CheckboxListTile(
                  title: Text(
                    '${name(id)}${actor(id)['hidden'] == true ? ' · 仅 DM 可见' : ''}',
                  ),
                  value: selected.contains(id),
                  onChanged: asMap(spell['responses']).containsKey(id)
                      ? null
                      : (b) => update(() {
                          if (b == true) {
                            selected.add(id);
                          } else {
                            selected.remove(id);
                          }
                        }),
                ),
            button('确认范围', () => Navigator.pop(c, true), primary: true),
          ],
        ),
      ),
    );
    if (ok == true && ctx.mounted) {
      await act('scope', {'ids': selected.toList()});
    }
  }

  Widget waiting(BuildContext ctx) {
    final ids = asList(spell['targets']).map(roomText);
    final results = asMap(spell['responses']);
    final target = roomText(pending['target']);
    return _panelBox([
      if (rest.isNotEmpty) ...[
        Text('${rest['long'] == true ? '长' : '短'}休中 · 恢复预览'),
        for (final raw in asList(rest['ids'])) campLine(roomText(raw)),
        if (dm) button('完成休息并结算', () => act('finishRest'), primary: true),
      ] else if (checks.isNotEmpty) ...[
        const Text('等待专注豁免'),
        for (final e in checks.entries)
          if (units.containsKey(e.key))
            button(
              '${name(e.key)} · 体质 DC ${e.value}',
              () => respondSave(ctx, e.key, 'focusSave'),
              primary: true,
            ),
      ] else if (spell.isNotEmpty) ...[
        Text(roomText(spell['title'] ?? '等待 DM 处理法术')),
        if (dm)
          Text(
            '${asMap(spell['roll'])['rolls']} · ${asMap(spell['roll'])['raw']} ${spell['type']} ${spell['save'] == true ? ' · DC ${spell['dc']}' : ''}',
          ),
        if (dm && spell['spell'] == 'fireball')
          button('核对误伤和隐藏单位', () => scope(ctx)),
        for (final id in asList(spell['missileReactions']).map(roomText)) ...[
          Text('${name(id)} · 可用反应免疫魔法飞弹'),
          row([
            for (final k in poolsFor(actor(id), 1))
              if (left(actor(id), k) > 0)
                button(
                  '护盾术 · ${_poolLabel(k, {})}',
                  () => act('missile', {'actor': id, 'pool': k}),
                ),
            button('放弃', () => act('missile', {'actor': id, 'decline': true})),
          ]),
        ],
        if (spell['save'] == true)
          for (final id in ids)
            if (results[id] == null)
              button(
                '${name(id)} · ${_abilities[spell['ability']]}豁免',
                () => respondSave(ctx, id, 'save'),
                primary: true,
              )
            else
              Text(
                '${name(id)} · ${asMap(results[id])['total']} · ${asMap(results[id])['success'] == true ? '成功' : '失败'}',
              ),
        if (dm)
          row([
            if (asList(spell['missileReactions']).isEmpty &&
                (spell['save'] != true || results.length == ids.length))
              button('逐人预览', () => settle(ctx), primary: true),
            button('中止并保留消耗', () async {
              final s = await _ask(ctx, '中止施法', '填写原因');
              if (s != null) await act('abort', {'reason': s});
            }),
          ]),
      ] else ...[
        Text('${name(target)} 被命中 · 可用反应施放护盾术，AC +5 至下回合开始'),
        row([
          for (final k in poolsFor(actor(target), 1))
            if (left(actor(target), k) > 0)
              button(
                '消耗 ${_poolLabel(k, {})}（余 ${left(actor(target), k)}）',
                () => act('shield', {'actor': target, 'pool': k}),
                primary: true,
              ),
          button('放弃', () => act('shield', {'actor': target, 'decline': true})),
        ]),
      ],
    ]);
  }

  Widget campLine(String id) {
    final a = actor(id), b = asMap(jsonDecode(jsonEncode(a)));
    final long = rest['long'] == true;
    recover(b, long, rest['food'] == true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${name(id)} · HP ${a['hp']} → ${b['hp']} · 临时 ${a['tempHp']} → ${b['tempHp']}',
        ),
        Text(
          [
            for (final e in asMap(a['pools']).entries)
              if (left(a, e.key) != left(b, e.key) || e.key == 'hitDice')
                '${_poolLabel(e.key, asMap(e.value))} ${left(a, e.key)} → ${left(b, e.key)}',
          ].join('  '),
        ),
        if (!long && left(a, 'hitDice') > 0 && a['hp'] != a['maxHp'])
          button('使用一颗生命骰', () => act('die', {'actor': id})),
      ],
    );
  }

  Widget tools(BuildContext ctx) => row([
    if (dm || roster.contains(mine))
      button(
        '法术与资源',
        () => menu(ctx, 'main'),
        key: 'magic',
        icon: Icons.auto_awesome,
      ),
    if (dm && !fighting) button('休息与时间', () => menu(ctx, 'rest'), key: 'rest'),
    if (!dm && actor(mine)['gift'] != null)
      button('待领奖励', () => menu(ctx, 'main'), primary: true),
  ]);

  Future<void> menu(BuildContext ctx, String page) async {
    String id = dm
        ? (roster.contains(active) ? active : roster.firstOrNull ?? '')
        : mine;
    Data v = {};
    final result = await _sheet<Data>(
      ctx,
      StatefulBuilder(
        builder: (c, update) {
          final a = actor(id),
              pools = asMap(a['pools']),
              focus = asMap(a['focus']),
              gift = asMap(a['gift']);
          final stats = asMap(a['stats']);
          final pc = a.isNotEmpty && a['npc'] != true;
          void to(String dest, [Data args = const {}]) => update(() {
            page = dest;
            v = {...args};
          });
          void submit(String op, [Data more = const {}]) => Navigator.pop(
            c,
            <String, Object?>{...v, ...more, 'actor': id, 'move': op},
          );
          Widget field(String key, String label, {bool number = false}) =>
              TextFormField(
                key: ValueKey('$page-$key'),
                initialValue: roomText(v[key] ?? ''),
                keyboardType: number
                    ? const TextInputType.numberWithOptions(signed: true)
                    : TextInputType.text,
                decoration: InputDecoration(labelText: label),
                onChanged: (s) =>
                    update(() => v[key] = number ? int.tryParse(s) ?? s : s),
              );
          Widget flag(String key, String label) => CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label),
            value: v[key] == true,
            onChanged: (b) => update(() => v[key] = b),
          );
          Widget pick(
            String key,
            Map<Object, String> options, {
            bool multi = false,
          }) => row([
            for (final e in options.entries)
              FilterChip(
                label: Text(e.value),
                selected: multi
                    ? asList(v[key]).contains(e.key)
                    : v[key] == e.key,
                onSelected: (b) => update(() {
                  if (multi) {
                    final list = asList(v[key]).toList();
                    if (b) {
                      list.add(e.key);
                    } else {
                      list.remove(e.key);
                    }
                    v[key] = list;
                  } else {
                    v[key] = e.key;
                  }
                }),
              ),
          ]);
          Widget chips(String key, List<String> labels) =>
              pick(key, {for (final s in labels) s: s});
          Widget head(String s) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(s, style: Theme.of(c).textTheme.titleMedium),
          );
          final sid = roomText(v['spell']);
          final def = dnd5eSpellById(sid);
          final manual = !automated.contains(sid);
          final base = def?.level ?? jsNum(v['base']);
          final options = poolsFor(a, base).where((k) => left(a, k) > 0);
          final list = known(a);
          final prep = page == 'prepare';
          final mode = v['mode'];
          final long = v['long'] == true;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (page != 'main' && page != 'rest')
                button('返回 · ${name(id)}', () => to('main')),
              if (page == 'rest') ...[
                head('扎营 · 选择参与者'),
                pick('long', {false: '短休', true: '长休'}),
                pick('ids', {
                  for (final s in roster)
                    if (actor(s)['npc'] != true && jsNum(actor(s)['hp']) > 0)
                      s: name(s),
                }, multi: true),
                if (long) flag('food', '有充足食物和饮水，力竭减一级'),
                flag(
                  'confirmed',
                  long
                      ? '已核对至少 8 小时、未中断、开始时有 HP，24 小时内未重复获益'
                      : '已核对至少 1 小时且未被打断',
                ),
                if (v['confirmed'] == true &&
                    v['long'] != null &&
                    asList(v['ids']).isNotEmpty)
                  button('开始休息', () => submit('startRest'), primary: true),
                const Divider(),
                field('rounds', '独立推进游戏时间（轮，每轮 6 秒）', number: true),
                button('推进时间', () => submit('clock')),
              ] else if (page == 'main') ...[
                head('法术与资源'),
                if (dm)
                  row([
                    for (final s in roster)
                      ChoiceChip(
                        label: Text(name(s)),
                        selected: s == id,
                        onSelected: (_) => update(() => id = s),
                      ),
                  ]),
                if (a.isEmpty)
                  const Text('请先准备角色或添加 NPC')
                else ...[
                  Text(
                    '${name(id)} · HP ${a['hp']}/${a['maxHp']} · 力竭 ${a['exhaustion'] ?? 0} 级${a['shield'] == true ? ' · 护盾术 AC +5' : ''}',
                  ),
                  if (pc)
                    Text(
                      '法术攻击 ${signed(stats['spellAttackBonus'])} · 豁免 DC ${stats['spellSaveDC']}',
                    ),
                  if (focus.isNotEmpty)
                    button(
                      '停止专注 · ${focus['name']} 余 ${focus['rounds']} 轮',
                      () => submit('stopFocus'),
                    ),
                  if (gift.isNotEmpty) ...[
                    head('待领取 · ${gift['name']} × ${gift['amount']}'),
                    row([
                      for (final accept in [true, false])
                        button(
                          accept ? '领取' : '退回',
                          () => submit('take', {
                            'gift': gift['id'],
                            'accept': accept,
                          }),
                        ),
                    ]),
                  ],
                  if (pc)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text('奖励与钱包 · 经验 ${buildOf(a)['xp'] ?? 0}'),
                      children: [
                        for (final kind in ['loot', 'currency'])
                          for (final e in asMap(
                            kind == 'loot' ? a['loot'] : buildOf(a)['currency'],
                          ).entries)
                            if (jsNum(e.value) > 0)
                              ListTile(
                                title: Text('${e.key} × ${e.value}'),
                                trailing: button(
                                  '使用',
                                  () => to('consume', {
                                    'kind': kind,
                                    'key': e.key,
                                    'amount': 1,
                                  }),
                                ),
                              ),
                        for (final e in asMap(a['ammo']).entries)
                          Text('${e.key} · 弹药 ${e.value}'),
                      ],
                    ),
                  if (a['proposal'] != null) ...[
                    Text(
                      '待核对 · ${asList(a['proposal']).map((s) => dnd5eSpellById(roomText(s))?.name).join("、")}',
                    ),
                    if (dm)
                      row([
                        for (final ok in [true, false])
                          button(
                            ok ? '批准准备' : '退回重选',
                            () => submit('approveSpells', {'accept': ok}),
                          ),
                      ]),
                  ],
                  row([
                    if (pc)
                      button(
                        '法术书',
                        () => to('book', {'view': '可用'}),
                        primary: true,
                      ),
                    if (!fighting && prepares(a))
                      button(
                        '准备法术',
                        () => to('prepare', {
                          'ids': a['proposal'] ?? a['preparedSpells'] ?? [],
                        }),
                      ),
                    if (dm)
                      button(
                        '手动施法',
                        () => to('cast', {
                          'spell': 'manual',
                          'base': 0,
                          'mode': '叙事',
                        }),
                      ),
                    if (dm) button('添加状态', () => to('status', {'rounds': 0})),
                    if (dm && pc)
                      button(
                        '发放奖励',
                        () => to('reward', {'type': 'gp', 'amount': 1}),
                      ),
                    if (dm && pc)
                      button(
                        '新增资源',
                        () => to('resource', {'recovery': '短休', 'amount': 1}),
                      ),
                    if (fighting &&
                        active == id &&
                        enc['action'] != true &&
                        enc['surged'] != true &&
                        left(a, 'surge') > 0)
                      button('使用动作如潮', () => submit('surge'), primary: true),
                  ]),
                  if (dm)
                    for (final t in asMap(data['templates']).entries)
                      button('模板 · ${t.key}', () => to('cast', asMap(t.value))),
                  for (final e in pools.entries)
                    if (e.key.startsWith('custom.'))
                      button(
                        '消耗 ${_poolLabel(e.key, asMap(e.value))} · ${left(a, e.key)}/${asMap(e.value)['max']} · ${asMap(e.value)['recovery']}',
                        () => submit('useResource', {'pool': e.key}),
                      )
                    else
                      Text(
                        '${_poolLabel(e.key, asMap(e.value))}   ${left(a, e.key)}/${asMap(e.value)['max']}',
                      ),
                  for (final e in asMap(a['effects']).entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${asMap(e.value)['name']} · ${asMap(e.value)['rounds'] ?? '持续'}',
                      ),
                      subtitle: Text(roomText(asMap(e.value)['source'])),
                      trailing: dm
                          ? IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  submit('removeStatus', {'effect': e.key}),
                            )
                          : null,
                    ),
                  if (asMap(a['effects']).isNotEmpty)
                    const Text('请核对距离、感官及状况带来的优劣势。'),
                ],
              ] else if (prep || page == 'book') ...[
                if (prep) ...[
                  head('今日准备 ${asList(v['ids']).length}/${a['limit']}'),
                  pick('ids', {
                    for (final s in dnd5eSpells)
                      if (list.contains(s.id) && s.level > 0)
                        s.id: '${s.level}环 ${s.name}',
                  }, multi: true),
                  button(
                    dm ? '确认准备' : '提交 DM 核对',
                    () => submit('prepare'),
                    primary: true,
                  ),
                ] else ...[
                  chips('view', ['可用', '已知', '全部参考']),
                  if (v['view'] == '可用' && !list.any((s) => available(a, s)))
                    const Text('暂无可用法术，请核对准备列表。'),
                  for (final s in dnd5eSpells)
                    if (v['view'] == '全部参考' ||
                        (v['view'] == '已知'
                            ? list.contains(s.id)
                            : available(a, s.id)))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${s.level == 0 ? '戏法' : '${s.level}环'} · ${s.name}',
                        ),
                        subtitle: Text(
                          '${s.desc}${s.id == 'shield'
                              ? ' 命中时响应。'
                              : !automated.contains(s.id)
                              ? ' 由 DM 使用模板。'
                              : ''}',
                        ),
                        onTap:
                            s.id != 'shield' &&
                                available(a, s.id) &&
                                (dm || automated.contains(s.id))
                            ? () => to('cast', {'spell': s.id, 'mode': '叙事'})
                            : null,
                      ),
                ],
              ] else if (page == 'cast') ...[
                head(def?.name ?? '手动施法'),
                if (def != null) Text(def.desc),
                if (!manual)
                  Text(
                    '${_casting[sid]} · 攻击 ${signed(stats['spellAttackBonus'])} / DC ${stats['spellSaveDC']}',
                  ),
                if (sid == 'manual') ...[
                  field('name', '名称与来源'),
                  field('base', '基础环阶（免费或仪式填 0）', number: true),
                ],
                if (manual) ...[
                  chips('mode', ['攻击', '豁免', '治疗', '固定伤害', '叙事']),
                  if (mode == '叙事')
                    field('note', '效果与裁定')
                  else
                    field('dice', '骰式（含固定加值）'),
                  if (!['叙事', '治疗'].contains(mode)) field('damageType', '伤害类型'),
                  if (mode == '攻击') field('attack', '攻击加值', number: true),
                  if (mode == '豁免') ...[
                    pick('save', _abilities),
                    field('dc', '豁免 DC，成功减半', number: true),
                  ],
                  flag('bonus', '附赠动作'),
                  flag('focus', '需要专注'),
                  if (v['focus'] == true)
                    field('duration', '专注轮数（默认 10）', number: true),
                  flag('saveTemplate', '保存为本团模板'),
                ],
                if (sid == 'fire_bolt' || mode == '攻击') ...[
                  pick('cover', {0: '无遮挡', 2: '半掩护', 5: '四分之三掩护'}),
                  flag('adv', '优势'),
                  flag('dis', '劣势'),
                ],
                if (fighting && !manual && sid != 'healing_word') ...[
                  flag('readySpell', '预备法术 · 现在支付并维持专注'),
                  if (v['readySpell'] == true) field('trigger', '触发条件（至下回合开始）'),
                ],
                if ((sid == 'bless' ||
                        v['focus'] == true ||
                        v['readySpell'] == true) &&
                    focus.isNotEmpty)
                  flag('replace', '确认替换 ${focus['name']}'),
                if (base > 0) ...[
                  head('消耗 1 个法术位'),
                  if (options.isEmpty) const Text('没有足够的法术位'),
                  pick('pool', {
                    for (final s in options)
                      s: '${_poolLabel(s, {})} · 余 ${left(a, s)}',
                  }),
                ],
                head('目标 · 请核对距离、视线、成分与类型'),
                pick('targets', {
                  for (final s in fighting ? order : roster) s: name(s),
                }, multi: true),
                if (asList(v['targets']).isNotEmpty &&
                    (base == 0 || options.contains(v['pool'])))
                  button(
                    v['readySpell'] == true ? '确认预备' : '确认施放',
                    () => submit('cast'),
                    primary: true,
                    key: 'cast',
                  ),
              ] else ...[
                if (page == 'consume') ...[
                  head('使用 ${v['key']}${fighting ? ' · 消耗动作' : ''}'),
                  field('amount', '数量', number: true),
                  const Text('仅消耗房内数量，特殊效果由 DM 裁定。已写入名册的物品请在名册单独调整。'),
                ] else if (page == 'status') ...[
                  head('状态与来源'),
                  chips('name', ailments),
                  if (v['name'] == '力竭') ...[
                    field('amount', '级别 0–6', number: true),
                    const Text('效果累积。1 级检定劣势，2 级速度减半，3 级攻击和豁免劣势，4 级生命上限减半，5 级速度归零，6 级死亡。'),
                  ] else ...[
                    field('note', '来源、解除或复判条件'),
                    field('rounds', '剩余轮数（0 为手动解除）', number: true),
                  ],
                ] else ...[
                  if (page == 'reward')
                    pick('type', {
                      'xp': '经验',
                      'gp': '金币',
                      'sp': '银币',
                      'cp': '铜币',
                      'ep': '银金币',
                      'pp': '铂金币',
                      'item': '物品',
                      'ammo': '弹药',
                    }),
                  if (page == 'resource') chips('recovery', ['短休', '长休']),
                  if (page == 'resource' ||
                      ['item', 'ammo'].contains(v['type']))
                    field('name', v['type'] == 'ammo' ? '武器全名' : '名称与来源'),
                  field(
                    'amount',
                    page == 'resource' ? '次数上限' : '数量',
                    number: true,
                  ),
                ],
                button('确认', () => submit(page), primary: true),
              ],
            ],
          );
        },
      ),
    );
    if (result != null && ctx.mounted) {
      await act(roomText(result.remove('move')), result);
    }
  }
}
