part of 'table.dart';

class _DeployForm extends StatefulWidget {
  const _DeployForm(this.session, this.item, this.units);
  final RoomSession session;
  final Data item;
  final List<Data> units;
  @override
  State<_DeployForm> createState() => _DeployFormState();
}

class _DeployFormState extends State<_DeployForm> {
  late final table = asMap(widget.session.state['dnd']);
  late final encounter = widget.item.containsKey('actorIds');
  late final fighting = table['encounter'] != null;
  late final active = table['phase'] == 'exploration';
  late final actors = asMap(table['actors']);
  final selected = <Object?, Data>{};
  final existing = <String>{};
  bool busy = false, shared = true;
  String? error;
  int get count => selected.values.fold(0, (a, b) => a + jsNum(b['count']));
  Iterable<Data> get ready sync* {
    for (final b in asMap(table['bindings']).values.map(asMap)) {
      if (b['ready'] == true) yield asMap(actors[b['actorId']]);
    }
    for (final actor in actors.values.map(asMap)) {
      if (actor['npc'] == true && !['out', 'dead'].contains(actor['lifeState'])) {
        yield actor;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final ids = encounter
        ? asList(widget.item['actorIds']).toSet()
        : {widget.item['id']};
    for (final u in widget.units) {
      if (ids.contains(u['id'])) toggle(u, true);
    }
    if (encounter) {
      for (final a in ready) {
        if (a['npc'] != true && a['lifeState'] != 'dead') {
          existing.add(roomText(a['id']));
        }
      }
    }
  }

  void toggle(Data unit, bool add) {
    final id = unit['id'];
    if (add) {
      selected[id] = <String, Object?>{
        'id': id,
        'count': 1,
        'hidden': true,
        'important': unit['kind'] == 'npc',
      };
    } else {
      selected.remove(id);
    }
  }

  Future<void> submit(String mode) async {
    if (busy) return;
    final s = widget.session;
    if (!s.canImportPrep ||
        s.link != RoomLinkState.connected ||
        table['revision'] != asMap(s.state['dnd'])['revision']) {
      setState(() => error = '房间已变化，请返回备团库重新核对。');
      return;
    }
    setState(() {
      error = null;
      busy = true;
    });
    try {
      final cmd = dndCommand(s.state, s.seat, 'dnd.combat', {
        'move': 'prep',
        'mode': mode,
        'revision': table['revision'],
        'shared': shared,
        'units': selected.values.toList(),
        if (mode == 'start') 'ids': existing.toList(),
      });
      await s.sendIntent(RoomIntent.act, cmd);
      if (!mounted) return;
      final receipts = asMap(asMap(s.state['dnd'])['receipts']);
      if (asMap(receipts[s.seat])['commandId'] == cmd['commandId']) {
        Navigator.pop(context, true);
      } else {
        setState(() => error = s.lastNotice ?? '未能部署，请核对单位和待办。');
      }
    } on Exception {
      if (mounted) setState(() => error = '未能确认部署结果，请返回房间核对。');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> adjust(Data unit, Data cfg) async {
    final base = {
      ...asMap(unit['stats']),
      'hp': unit['hp'],
      'maxHp': unit['maxHp'],
      ...cfg,
    };
    final form = GlobalKey<FormState>();
    final changes = <String, int>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(roomText(unit['name'])),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('只影响本次部署的副本'),
              for (final field in const [
                ('ac', 'AC', 0, 99),
                ('hp', '当前 HP', 0, 99999),
                ('maxHp', '最大 HP', 1, 99999),
                ('initiative', '先攻加值', -99, 99),
                ('speed', '速度（尺）', 0, 999),
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: TextFormField(
                    initialValue: roomText(base[field.$1]),
                    decoration: InputDecoration(labelText: field.$2),
                    keyboardType: TextInputType.numberWithOptions(
                      signed: field.$3 < 0,
                    ),
                    validator: (text) {
                      final n = int.tryParse(text?.trim() ?? '');
                      if (n == null || n < field.$3 || n > field.$4) {
                        return '范围 ${field.$3} ～ ${field.$4}';
                      }
                      changes[field.$1] = n;
                      if (field.$1 == 'maxHp' && (changes['hp'] ?? 0) > n) {
                        return '不能低于当前 HP';
                      }
                      return null;
                    },
                  ),
                ),
              const SizedBox(height: 10),
              Text(_traits(unit)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) setState(() => cfg.addAll(changes));
  }

  Widget unitTile(Data unit) {
    final cfg = selected[unit['id']];
    final copy = {
      ...unit,
      ...?cfg,
      'stats': {...asMap(unit['stats']), ...?cfg},
    };
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckboxListTile(
            value: cfg != null,
            onChanged: (v) => setState(() => toggle(unit, v == true)),
            title: Text(
              '${unit['name']} · ${unit['kind'] == 'npc' ? 'NPC' : '怪物'}',
            ),
            subtitle: Text(
              '${_statLine(copy)}${unit['missingStats'] == true ? ' · 请核对' : ''}',
            ),
          ),
          if (cfg != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    tooltip: '减少数量',
                    onPressed: jsNum(cfg['count']) > 1
                        ? () => setState(
                            () => cfg['count'] = jsNum(cfg['count']) - 1,
                          )
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('× ${cfg['count']}'),
                  IconButton(
                    tooltip: '增加数量',
                    onPressed: count < 30
                        ? () => setState(
                            () => cfg['count'] = jsNum(cfg['count']) + 1,
                          )
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  TextButton(
                    onPressed: () => adjust(unit, cfg),
                    child: const Text('核对数值'),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    selected: cfg['hidden'] == true,
                    onSelected: (v) => setState(() => cfg['hidden'] = v),
                    label: Text(cfg['hidden'] == true ? '隐藏' : '参战即公开'),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    selected: cfg['important'] == true,
                    onSelected: (v) => setState(() => cfg['important'] = v),
                    label: const Text('死亡豁免'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = ready.toList();
    final prior = encounter
        ? asList(widget.item['actorIds']).toSet()
        : {widget.item['id']};
    final other = widget.units.where((u) => !prior.contains(u['id'])).toList();
    final refs = asList(widget.item['sceneIds']).toSet();
    final related = other
        .where((u) => asList(u['sceneIds']).any(refs.contains))
        .toList();
    final others = other
        .where((u) => !asList(u['sceneIds']).any(refs.contains))
        .toList();
    final total = count + existing.length;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(roomText(widget.item['name']))),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Text(
                      fighting
                          ? '增援将加入当前先攻队列，不重置回合。'
                          : active
                          ? '候场只添加新单位。启动遭遇时加入下方勾选的房间角色。'
                          : table['phase'] == 'lobby'
                          ? '集结阶段可以先部署到候场，开始探索后发起先攻。'
                          : '请先回到房间继续探索。',
                      style: const TextStyle(color: _soft),
                    ),
                    const SizedBox(height: 10),
                    for (final u in widget.units.where(
                      (u) => prior.contains(u['id']),
                    ))
                      unitTile(u),
                    if (related.isNotEmpty) ...[
                      const Text('同地点单位 · 可选'),
                      for (final u in related) unitTile(u),
                    ],
                    if (others.isNotEmpty)
                      ExpansionTile(
                        title: Text(
                          '其他候选 · ${others.where((u) => selected.containsKey(u['id'])).length}/${others.length}',
                        ),
                        children: others.map(unitTile).toList(),
                      ),
                    if (active && !fighting) ...[
                      const SizedBox(height: 12),
                      const Text(
                        '房间角色和候场单位',
                        style: TextStyle(
                          color: _gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (current.isEmpty) const Text('没有已准备的角色或候场单位'),
                      for (final a in current)
                        CheckboxListTile(
                          secondary: a['npc'] == true
                              ? const Icon(Icons.shield_outlined)
                              : _portrait(a, 34),
                          title: Text(roomText(a['name'])),
                          subtitle: Text(
                            a['npc'] == true
                                ? (a['hidden'] == true
                                      ? '候场 · 隐藏'
                                      : '候场 · 参战即公开')
                                : '已准备 · HP ${a["hp"]}/${a["maxHp"]}',
                          ),
                          value: existing.contains(a['id']),
                          onChanged: a['lifeState'] == 'dead'
                              ? null
                              : (v) => setState(() {
                                  if (v == true) {
                                    existing.add(roomText(a['id']));
                                  } else {
                                    existing.remove(a['id']);
                                  }
                                }),
                        ),
                    ],
                    if (active)
                      SwitchListTile(
                        value: shared,
                        onChanged: (v) => setState(() => shared = v),
                        title: Text(fighting ? '本批同类增援共用先攻' : '同模板单位共用先攻'),
                      ),
                  ],
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      key: const Key('prep.reserve'),
                      onPressed:
                          !busy &&
                              count > 0 &&
                              (active || table['phase'] == 'lobby')
                          ? () => submit('reserve')
                          : null,
                      child: Text('加入候场 · $count'),
                    ),
                    if (active)
                      FilledButton(
                        key: const Key('prep.battle'),
                        onPressed: busy || (fighting ? count == 0 : total < 2)
                            ? null
                            : () => submit(fighting ? 'join' : 'start'),
                        child: Text(
                          fighting ? '作为增援 · $count' : '启动遭遇 · $total',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
