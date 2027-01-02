// ============================================================
// battle_panel.dart — 战斗席位、先攻排序与主持人伤害确认。
// ============================================================
part of 'table.dart';

/// 一切结算交给主机。弹窗使用打开时的版本，避免替已变化的回合提交。
class _BattlePanel extends StatelessWidget {
  const _BattlePanel(
    this.data,
    this.dm,
    this.seat,
    this.watch,
    this.send,
    this.tip, {
    this.compact = false,
  });
  final bool compact;
  final Data data;
  final bool dm, watch;
  final String seat;
  final Future<void> Function(String, Data) send;
  final void Function(String) tip;
  Data get units => asMap(data['actors']);
  Data get enc => asMap(data['encounter']);
  Data get pending => asMap(data['combatPending']);
  String get active => roomText(enc['active']);
  List<String> get order => asList(enc['order']).map(roomText).toList();
  String get mine => roomText(_binding(data, seat)['actorId']);
  Data actor(String id) => asMap(units[id]);
  String name(String id) => roomText(actor(id)['name']);
  bool get fighting => enc.isNotEmpty;
  List<String> get roster => [
    for (final row in asMap(data['bindings']).values.map(asMap))
      if (row['ready'] == true) roomText(row['actorId']),
    for (final a in units.values.map(asMap))
      if (a['npc'] == true) roomText(a['id']),
  ];
  Future<void> go(String move, [Data args = const {}]) => send('dnd.combat', {
    ...args,
    'move': move,
    'revision': data['revision'],
    'pendingId': pending['id'],
  });
  Widget button(
    String title,
    VoidCallback onTap, {
    String? key,
    bool primary = false,
    IconData? icon,
  }) {
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 5)],
        Text(title),
      ],
    );
    final k = key == null ? null : Key('battle.$key');
    return primary
        ? FilledButton(key: k, onPressed: onTap, child: child)
        : OutlinedButton(key: k, onPressed: onTap, child: child);
  }

  Widget row(List<Widget> widgets) =>
      Wrap(spacing: 7, runSpacing: 3, children: widgets);
  Future<void> form(
    BuildContext ctx,
    String move,
    String title,
    Data initial, {
    String confirm = '确认',
    List<String>? ids,
  }) async {
    final result = await _sheet<Data>(
      ctx,
      _BattleForm(
        panel: this,
        move: move,
        title: title,
        values: initial,
        confirm: confirm,
        ids: ids ?? roster,
      ),
    );
    if (result != null && ctx.mounted) {
      await go(roomText(result.remove('_op') ?? move), result);
    }
  }

  Future<void> ask(
    BuildContext ctx,
    String op,
    String title,
    String hint,
  ) async {
    final reason = await _ask(ctx, title, hint);
    if (reason != null && reason.isNotEmpty && ctx.mounted) {
      await go(op, {'reason': reason});
    }
  }

  void addNpc(BuildContext ctx) => form(ctx, 'npc', '快速建怪', {
    'name': '守卫',
    'maxHp': 11,
    'ac': 16,
    'initiative': 1,
    'speed': 30,
    'weapon': '矛',
    'hit': 3,
    'dice': '1d6+1',
    'damageType': '穿刺',
    'avatar': '盾',
  }, confirm: '加入备战席');
  void attack(BuildContext ctx, String id, {bool reaction = false}) {
    final targets = order.where((s) => s != id).toList();
    final weapons = attackOptions(actor(id));
    final w = weapons.indexWhere((e) => !reaction || e['ranged'] != true);
    if (targets.isEmpty || w < 0) {
      tip('没有可用的目标或武器');
      return;
    }
    final enemy = targets
        .where((s) => actor(s)['npc'] != actor(id)['npc'])
        .firstOrNull;
    form(
      ctx,
      reaction ? 'respond' : 'attack',
      reaction ? '借机攻击' : '武器攻击',
      {
        'actor': id,
        'target': reaction ? pending['target'] : enemy ?? targets.first,
        'weapon': w,
        'cover': 0,
        'adjust': 0,
      },
      confirm: '掷攻击骰',
      ids: targets,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canAct = dm || active == mine && mine.isNotEmpty;
    final a = actor(active);
    final due = enc['deathDue'] == true;
    final latest = asList(data['history']).reversed.map(asMap).firstOrNull;
    final paused = data['phase'] == 'paused';
    final remaining = order.where(
      (id) => id != active && !asList(enc['done']).contains(id),
    );
    final next = remaining.firstOrNull ?? order.firstOrNull;
    final needsCare = roster
        .where((s) => ['down', 'stable'].contains(actor(s)['lifeState']))
        .toList();
    if (!paused && busy) return waiting(context);
    if (!fighting &&
        !dm &&
        needsCare.isEmpty &&
        pending.isEmpty &&
        (watch || !roster.contains(mine))) {
      return const SizedBox.shrink();
    }
    return _panelBox([
      if (fighting) ...[
        Row(
          children: [
            const Icon(Icons.shield_moon_outlined, color: _gold),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '第 ${enc['round']} 轮   ·   ${active.isEmpty ? "DM 处理中" : name(active)}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: _gold,
                ),
              ),
            ),
          ],
        ),
        if (next != null && active.isNotEmpty)
          Text('顺序下一位 · ${name(next)}', style: const TextStyle(color: _soft)),
        if (canAct && active.isNotEmpty) ...[
          const SizedBox(height: 6),
          if (a['surprised'] == true)
            const Text('受突袭 · 首回合结束后恢复反应')
          else if (due)
            const Text('回合开始 · 请先进行死亡豁免', style: TextStyle(color: _gold))
          else if (!conscious(a))
            Text(a['disabled'] == true ? '失能' : condition(a))
          else
            Text(
              '移动 ${enc['feet']} 尺   ·   动作 ${enc['action'] == true ? 1 : 0}   ·   附赠 ${enc['bonus'] == true ? 1 : 0}   ·   反应 ${a['reaction'] == true ? 1 : 0}',
            ),
          if (jsNum(enc['strikes']) > 0) Text('本次攻击还可出手 ${enc['strikes']} 次'),
          if (enc['disengaged'] == true) const Text('本回合已撤离'),
        ],
      ] else if (dm)
        const Text(
          '遭遇准备',
          style: TextStyle(
            color: _gold,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
      if (fighting &&
          latest != null &&
          latest['text'] != null &&
          pending.isEmpty &&
          latest['label'] == '第 ${enc['round']} 轮')
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(9),
          decoration: const BoxDecoration(
            color: _ink,
            border: Border(left: BorderSide(color: _gold, width: 2)),
          ),
          child: Text(
            '${latest['visibility'] == 'dm' ? '仅 DM · ' : ''}${latest['text']}',
            style: const TextStyle(fontSize: 13, color: Colors.white),
          ),
        ),
      if (!watch && !paused && pending.isEmpty) tools(context),
      if (paused)
        const Text('已暂停，继续后可处理待办')
      else if (pending.isNotEmpty)
        _pending(context)
      else if (fighting && canAct && !watch)
        row([
          if (due)
            ...deathButtons(context, active)
          else ...[
            if (conscious(a) && a['surprised'] != true) ...[
              if (enc['action'] == true || jsNum(enc['strikes']) > 0)
                button(
                  '攻击',
                  () => attack(context, active),
                  primary: true,
                  key: 'attack',
                  icon: Icons.gps_fixed,
                ),
              if (jsNum(enc['feet']) > 0)
                button(
                  '移动',
                  () => form(context, 'walk', '申报移动', {
                    'actor': active,
                    'feet': 5,
                  }),
                  key: 'walk',
                ),
              button(
                '其他动作',
                () => form(context, 'action', '选择行动', {
                  'actor': active,
                  'action': '疾走',
                }),
                key: 'action',
              ),
            ],
            button(
              dm ? '下一位' : '结束回合',
              () => go('next', {'actor': active}),
              key: 'next',
            ),
          ],
        ]),
      if (!fighting)
        for (final id in needsCare) ...[
          Text('${name(id)} · ${condition(actor(id))}'),
          if ((id == mine || dm) &&
              !paused &&
              pending.isEmpty &&
              actor(id)['lifeState'] == 'down')
            row(deathButtons(context, id)),
        ],
      if (dm && !paused && pending.isEmpty)
        row([
          button('加单位', () => addNpc(context), key: 'npc', icon: Icons.add),
          if (!fighting)
            button(
              '发起先攻',
              () => form(context, 'start', '选择参战单位', {
                'selected': roster
                    .where(
                      (s) => !['out', 'dead'].contains(actor(s)['lifeState']),
                    )
                    .toList(),
                'shared': true,
              }, confirm: '开始战斗'),
              key: 'start',
              primary: true,
            ),
          if (fighting)
            button('结束遭遇', () async {
              if (await _confirm(context, '结束遭遇？', '保留当前生命、伤势和消耗，回到探索。')) {
                await go('finish');
              }
            }, key: 'finish'),
        ]),
      if (!compact && !dm && !watch && !paused && mine.isNotEmpty)
        TextButton(
          onPressed: () => ask(context, 'request', '申请更正', '写明需要更正的内容和原因'),
          child: const Text('申请更正'),
        ),
      if (fighting && compact)
        Text('先攻顺序', style: const TextStyle(color: _soft)),
      if (fighting && compact)
        Text(
          order.map((s) => name(s)).join(' → '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      if (fighting && !compact) ...[
        const Divider(),
        const Text('先攻顺序', style: TextStyle(color: _soft)),
        if (dm)
          const Text(
            '长按拖动调序，当前回合保持不变',
            style: TextStyle(fontSize: 12, color: _soft),
          ),
        for (final id in order)
          if (dm && !paused && pending.isEmpty)
            DragTarget<String>(
              onWillAcceptWithDetails: (e) =>
                  e.data != id && order.contains(e.data),
              onAcceptWithDetails: (e) =>
                  go('order', {'actor': e.data, 'index': order.indexOf(id)}),
              builder: (_, candidates, ignored) => LongPressDraggable<String>(
                data: id,
                axis: Axis.vertical,
                feedback: Material(
                  color: _panel,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(name(id), style: const TextStyle(color: _gold)),
                  ),
                ),
                child: ColoredBox(
                  color: candidates.isEmpty
                      ? Colors.transparent
                      : Colors.white12,
                  child: _unit(context, id),
                ),
              ),
            )
          else
            _unit(context, id),
      ],
      if (!compact && dm && roster.any((s) => !order.contains(s)))
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(fighting ? '候场与增援' : '备战名单 · ${roster.length}'),
          initiallyExpanded: !fighting,
          children: [
            for (final id in roster)
              if (!order.contains(id)) _unit(context, id),
          ],
        ),
    ]);
  }

  List<Widget> deathButtons(BuildContext context, String id) => [
    button(
      '死亡豁免',
      () => go('death', {'actor': id}),
      key: 'death.$id',
      primary: true,
    ),
    if (dm)
      button(
        '手录',
        () => form(context, 'death', '录入死亡豁免骰面', {'actor': id, 'manual': 10}),
      ),
  ];
  Widget _unit(BuildContext ctx, String id) {
    final a = actor(id);
    final npc = a['npc'] == true;
    final full = dm || mine == id;
    final playing = order.contains(id);
    final controls = dm && data['phase'] == 'exploration' && pending.isEmpty;
    final title = Text(
      '${name(id)}${a['hidden'] == true ? " · 隐藏" : ""}${a['surprised'] == true ? " · 突袭" : ""}',
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: active == id ? _gold : null,
      ),
    );
    final description = [
      if (full)
        'HP ${a['hp']}/${a['maxHp']} +${jsNum(a['tempHp'])} · AC ${asMap(a['stats'])['ac']}',
      if (!full && a['injury'] != null) roomText(a['injury']),
      if (a['lifeState'] != null && a['lifeState'] != 'active') condition(a),
      if (full && a['lifeState'] == 'down')
        '${jsNum(a['passed'])} 成 ${jsNum(a['failed'])} 败',
      if (a['disabled'] == true) '失能',
      if (full && playing && a['reaction'] == true) '有反应',
      if (full && a['prepared'] != null) '预备 ${a['prepared']}',
      if (full && a['focus'] != null) '专注 · ${asMap(a['focus'])['name']}',
      if (full && a['shield'] == true) '护盾术 AC +5',
      if (full)
        for (final e in asMap(a['effects']).values.map(asMap))
          roomText(e['name']),
      if (full && a['dodge'] == true) '闪避',
      if (full)
        for (final e in asMap(a['ammo']).entries) '${e.key} 弹药 ${e.value}',
    ].join(' · ');
    final tile = Row(
      children: [
        if (!npc) _portrait(a, 34),
        if (!npc && playing) const SizedBox(width: 5),
        if (npc || playing)
          Container(
            width: 36,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: id == active ? _gold : RoomFinish.adventure.selected,
              gradient: id == active
                  ? RoomFinish.adventure.button(hot: true).gradient
                  : null,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              playing
                  ? '${a['initiative']}'
                  : npc
                  ? roomText(a['avatar'] ?? '怪')
                  : 'PC',
              style: TextStyle(color: id == active ? _ink : Colors.white),
            ),
          ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              if (description.isNotEmpty)
                Text(
                  description,
                  style: const TextStyle(fontSize: 12, color: _soft),
                ),
            ],
          ),
        ),
      ],
    );
    if (!dm) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: tile,
      );
    }
    return ExpansionTile(
      key: ValueKey('fight.$id'),
      title: tile,
      tilePadding: EdgeInsets.zero,
      children: [
        if (npc)
          Text(
            [
              for (final k in [
                'privateName',
                'type',
                'size',
                'saves',
                'skillsText',
                'features',
                'note',
                'resist',
                'immune',
                'vulnerable',
              ])
                if (jsTruthy(a[k]))
                  '${const {'privateName': '私名', 'type': '类型', 'size': '体型', 'saves': '豁免', 'skillsText': '技能', 'features': '特性', 'note': '备注', 'resist': '抗性', 'immune': '免疫', 'vulnerable': '易伤'}[k]} ${a[k]}',
            ].join(' · '),
          ),
        if (controls)
          row([
            button(
              '调整与伤害',
              () => form(ctx, 'adjust', '${name(id)} · DM 裁定', {
                'target': id,
                'change': '伤害',
                'amount': 1,
                'damageType': '挥砍',
              }),
              key: 'adjust.$id',
            ),
            if (npc) ...[
              button(
                a['hidden'] == true ? '公开' : '隐藏',
                () => go('reveal', {'actor': id}),
              ),
              button('复制', () => go('npc', {'copy': id})),
              if (!playing)
                button('移除', () async {
                  if (await _confirm(ctx, '移除单位？', name(id))) {
                    await go('delete', {'actor': id});
                  }
                }),
            ],
            if (fighting && !playing)
              button(
                '增援',
                () => form(
                  ctx,
                  'join',
                  '增援 · ${name(id)}',
                  {'actor': id},
                  ids: [id],
                ),
              ),
            if (playing) ...[
              if (active != id && a['reaction'] == true)
                button('借机攻击', () => go('react', {'actor': id})),
              if (a['prepared'] != null && a['reaction'] == true)
                button(
                  '触发预备',
                  () => go('react', {'actor': id, 'prepared': true}),
                ),
              if (order.indexOf(id) > 0)
                button(
                  '上移',
                  () => go('order', {
                    'actor': id,
                    'index': order.indexOf(id) - 1,
                  }),
                ),
              if (order.last != id)
                button(
                  '下移',
                  () => go('order', {
                    'actor': id,
                    'index': order.indexOf(id) + 1,
                  }),
                ),
              button('撤出', () async {
                if (await _confirm(ctx, '撤出本次遭遇？', name(id))) {
                  await go('leave', {'actor': id});
                }
              }),
            ],
          ]),
      ],
    );
  }

  Widget _pending(BuildContext ctx) {
    final id = roomText(pending['actor']);
    if (pending['kind'] == 'reaction') {
      final ready = pending['prepared'] == true;
      if (!dm && mine != id) return const Text('等待反应');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${name(id)} · ${ready ? actor(id)['prepared'] : "借机攻击"}',
            style: const TextStyle(color: _gold),
          ),
          row([
            button(
              ready ? '执行预备' : '选择武器',
              () => ready
                  ? go('respond', {'actor': id})
                  : attack(ctx, id, reaction: true),
              primary: true,
            ),
            button('放弃', () => go('respond', {'actor': id, 'decline': true})),
          ]),
        ],
      );
    }
    if (!dm) return const Text('DM 处理中');
    final b = actor(roomText(pending['target']));
    final total = damageTotal(pending);
    final loss = (total - jsNum(b['tempHp'])).clamp(0, jsNum(b['hp']));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Text(
          '${pending['line']}${pending['ac'] == null ? "" : " · AC ${pending['ac']}"}',
        ),
        for (final part in asList(pending['parts']).map(asMap))
          if (part['formula'] != null)
            Text(
              '${part['formula']} · 骰面 ${asList(part['rolls']).join("、")} = ${part['raw']}',
            ),
        for (final l in asList(pending['lines']).map(asMap))
          Text(
            '${l['type']} ${l['value']} ${[
              for (final k in ['half', 'immune', 'resist', 'vulnerable'])
                if (l[k] == true) const {'half': '减半', 'immune': '免疫', 'resist': '抗性', 'vulnerable': '易伤'}[k],
            ].join(" ")} → ${lineDamage(l)}',
          ),
        if (pending['correction'] != null)
          Text('更正 · ${pending['correction']}'),
        Text(
          '${b['name']} 承受 $total · HP ${b['hp']} → ${jsNum(b['hp']) - loss}',
          style: const TextStyle(color: _gold, fontWeight: FontWeight.bold),
        ),
        row([
          if (pending['sneak'] == true) button('确认偷袭条件并加骰', () => act('sneak')),
          button('应用伤害', () => go('apply'), key: 'apply', primary: true),
          if (pending['melee'] == true && loss == b['hp'] && loss > 0)
            button('击昏并稳定', () => go('apply', {'knockout': true})),
          button('修订', () => form(ctx, 'revise', '调整伤害 · 保留原骰面', {})),
          button('取消结算', () => ask(ctx, 'cancel', '取消本次伤害', '请说明原因，出手次数仍然消耗')),
        ]),
      ],
    );
  }
}
