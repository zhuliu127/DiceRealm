part of 'table.dart';

Future<T?> _sheet<T>(BuildContext context, Widget content) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
          child: content,
        ),
      ),
    );
Future<bool> _confirm(BuildContext context, String title, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认'),
          ),
        ],
      ),
    ) ??
    false;
Future<String?> _ask(BuildContext context, String title, String hint) async {
  var value = '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        autofocus: true,
        minLines: 1,
        maxLines: 4,
        maxLength: 500,
        decoration: InputDecoration(hintText: hint),
        onChanged: (s) => value = s,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, value.trim()),
          child: const Text('确认'),
        ),
      ],
    ),
  );
}

class _CardDetails extends StatelessWidget {
  const _CardDetails(this.actor, {required this.pending});
  final Data actor;
  final bool pending;
  @override
  Widget build(BuildContext context) {
    final stats = asMap(actor['stats']),
        build = asMap(actor['build']),
        d = asMap(build['dnd5e']);
    final spells = [...asList(d['cantrips']), ...asList(d['spells'])];
    final issues = asList(actor['issues']);
    String names(Iterable ids) => ids
        .map(
          (id) => dnd5eSpells.where((s) => s.id == id).firstOrNull?.name ?? id,
        )
        .join('、');
    Widget details(String title, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Text('$title  ·  ${text.isEmpty ? '无' : text}'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: _portrait(actor, 60)),
        const SizedBox(height: 8),
        Text(
          '${actor['name']}  ·  ${actor['className']} Lv.${actor['level']}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        details(
          '种族',
          dnd5eRaces.where((r) => r.id == d['raceId']).firstOrNull?.name ?? '',
        ),
        details(
          '生命',
          '${actor['hp']} / ${actor['maxHp']}  ·  临时 HP ${actor['tempHp']}',
        ),
        details(
          '防御',
          'AC ${stats['ac']}  ·  速度 ${walkingSpeed(actor)} 尺  ·  被动察觉 ${jsNum(stats['passivePerception']) - (checkDisadvantage(actor) ? 5 : 0)}',
        ),
        if (issues.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            color: Colors.orange.withValues(alpha: 0.13),
            child: Text('需核对  ·  ${issues.join('、')}'),
          ),
        if (pending)
          Wrap(
            spacing: 10,
            children: [
              FilledButton(
                key: const Key('dnd.approve'),
                onPressed: () => Navigator.pop(context, 'accept'),
                child: Text(issues.isEmpty ? '批准入团' : '已核对并批准'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, 'return'),
                child: const Text('退回并附言'),
              ),
            ],
          ),
        const Divider(),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final a in dnd5eAbilities)
              SizedBox(
                width: 104,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${a.name} ${asMap(actor['attributes'])[a.key]}  ${signed(asMap(stats['modifiers'])[a.key])}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text('豁免 ${signed(asMap(stats['savingThrows'])[a.key])}'),
                  ],
                ),
              ),
          ],
        ),
        const Divider(),
        details(
          '技能',
          asList(actor['skills'])
              .map(asMap)
              .map(
                (s) =>
                    '${s['name']} ${signed(s['total'])}${s['expertise'] == true ? '专精' : ''}',
              )
              .join('   '),
        ),
        details(
          '武器',
          asList(actor['weapons'])
              .map(asMap)
              .map(
                (w) =>
                    '${w['name']}  命中 ${w['attackBonus']}  ${w['damage'] ?? ''}${w['damageBonus'] ?? ''}',
              )
              .join('\n'),
        ),
        details(
          '护甲',
          [
            ...asList(build['armors']).map(asMap).map((a) => a['name']),
            if (d['shieldEquipped'] == true) '持盾',
          ].join('、'),
        ),
        details('可用法术', names(spells)),
        if (asList(d['spellbook']).isNotEmpty)
          details('法术书', names(asList(d['spellbook']))),
        details(
          '资源',
          asMap(actor['pools']).entries
              .map((e) {
                final pool = asMap(e.value);
                final name = _poolLabel(e.key, pool);
                return '$name  ${pool['remaining']}/${pool['max']}';
              })
              .join('  ·  '),
        ),
        details(
          '背包',
          asList(build['items'])
              .map(asMap)
              .map((e) => '${e['name']} ×${e['quantity'] ?? 1}')
              .join('、'),
        ),
        details(
          '钱币',
          asMap(d['currency']).entries
              .map((e) => '${e.value} ${e.key}')
              .join('  '),
        ),
        if (asMap(d['weaponProfOverrides']).isNotEmpty)
          details('武器熟练覆写', roomText(d['weaponProfOverrides'])),
        if (asMap(d['armorProfOverrides']).isNotEmpty)
          details('护甲熟练覆写', roomText(d['armorProfOverrides'])),
        if (pending) const Text('首次入房的未记录资源按全满初始化。'),
      ],
    );
  }
}

class _FreeDice extends StatefulWidget {
  final bool dm;
  const _FreeDice({required this.dm});
  @override
  State<_FreeDice> createState() => _FreeDiceState();
}

class _FreeDiceState extends State<_FreeDice> {
  final input = TextEditingController(text: '1d20');
  bool dark = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      TextField(
        controller: input,
        decoration: const InputDecoration(
          labelText: '自由骰 · 仅记结果',
          hintText: '例如 2d6+3',
        ),
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final n in [4, 6, 8, 10, 12, 20, 100])
            ActionChip(
              onPressed: () => input.text = '1d$n',
              label: Text('D$n'),
            ),
        ],
      ),
      if (widget.dm)
        CheckboxListTile(
          value: dark,
          onChanged: (v) => setState(() => dark = v!),
          title: const Text('仅 DM 可见'),
        ),
      FilledButton(
        onPressed: () =>
            Navigator.pop(context, {'dice': input.text.trim(), 'dark': dark}),
        child: const Text('掷骰'),
      ),
    ],
  );
}

class _CheckForm extends StatefulWidget {
  final bool dm;
  final Data data;
  final List<String> targets;
  final String initial;
  const _CheckForm({
    required this.dm,
    required this.data,
    required this.targets,
    required this.initial,
  });
  @override
  State<_CheckForm> createState() => _CheckState();
}

class _CheckState extends State<_CheckForm> {
  late final selected = <String>{widget.initial};
  String skill = 'skill.perception',
      other = 'skill.stealth',
      mode = 'single',
      visibility = 'public',
      ability = '';
  String dc = '', adjust = '0', method = 'ask';
  bool advantage = false, disadvantage = false, inspiration = false;
  int extra = 0;
  String error = '';
  String helper = '';
  bool get canHelp =>
      widget.dm &&
      mode == 'single' &&
      selected.length == 1 &&
      !skill.startsWith('save.') &&
      widget.targets.length > 1;
  bool get helped => canHelp && helper.isNotEmpty && !selected.contains(helper);
  final options = {
    for (final s in dnd5eSkills) 'skill.${s.id}': s.name,
    for (final a in dnd5eAbilities) 'ability.${a.key}': '${a.name}检定',
    for (final a in dnd5eAbilities) 'save.${a.key}': '${a.name}豁免',
  };
  Widget select(
    String title,
    String current,
    Map<String, String> choices,
    ValueChanged<String> change,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: DropdownButtonFormField<String>(
      key: ValueKey('$title:$current'),
      initialValue: current,
      isExpanded: true,
      decoration: InputDecoration(labelText: title),
      items: [
        for (final entry in choices.entries)
          DropdownMenuItem(
            value: entry.key,
            child: Text(entry.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => change(v!)),
    ),
  );
  void submit() {
    final pair = skill.split('.');
    final opposition = other.split('.');
    if (selected.isEmpty) {
      setState(() => error = '请选择目标');
      return;
    }
    if (mode == 'group' &&
        (selected.length < 2 || dc.isEmpty || pair.first == 'save')) {
      setState(() => error = '团体检定需至少两人、填写 DC，并选择技能或属性。');
      return;
    }
    if (mode == 'contest' && selected.length != 2) {
      setState(() => error = '请依次选择两个对抗目标');
      return;
    }
    if (dc.isNotEmpty &&
        (int.tryParse(dc) == null || int.parse(dc) < 0 || int.parse(dc) > 99)) {
      setState(() => error = 'DC 应为 0–99');
      return;
    }
    if ((int.tryParse(adjust.isEmpty ? '0' : adjust)?.abs() ?? 100) > 99) {
      setState(() => error = '请填写 −99 到 99 之间的整数调整值');
      return;
    }
    Navigator.pop(context, <String, Object?>{
      'seats': selected.toList(),
      'kind': pair.first,
      'key': pair.last,
      if (ability.isNotEmpty && pair.first == 'skill' && mode != 'contest')
        'ability': ability,
      if (mode != 'single') 'groupType': mode,
      if (mode == 'contest') ...{
        'otherKind': opposition.first,
        'otherKey': opposition.last,
      },
      if (dc.isNotEmpty && mode != 'contest') 'dc': int.parse(dc),
      'visibility': visibility,
      'advantage': advantage,
      'disadvantage': disadvantage,
      'direct': method == 'roll' && mode == 'single',
      'passive': method == 'passive',
      'adjustment': int.tryParse(adjust) ?? 0,
      'extra': extra,
      if (helped) 'helper': helper,
      'inspiration': inspiration,
    });
  }

  @override
  Widget build(BuildContext context) {
    final dm = widget.dm;
    final showOther = mode == 'contest';
    final assisted =
        !dm && _actor(widget.data, widget.initial)['inspiration'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          dm ? '发起检定' : '检定与豁免',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (dm) ...[
          Wrap(
            spacing: 6,
            children: [
              for (final seat in widget.targets)
                FilterChip(
                  label: Text('${_name(widget.data, seat)} · $seat'),
                  selected: selected.contains(seat),
                  onSelected: (v) => setState(() {
                    if (v) {
                      selected.add(seat);
                    } else {
                      selected.remove(seat);
                    }
                  }),
                ),
            ],
          ),
          select(
            '结算方式',
            mode,
            {
              'single': '各自判定',
              'group': '团体 · 至少半数成功',
              'contest': '对抗 · 平手保持现状',
            },
            (v) {
              mode = v;
              if (mode != 'single') {
                method = 'ask';
                if (visibility == 'personal') visibility = 'public';
              }
            },
          ),
        ],
        select(showOther ? '先选角色的检定' : '项目', skill, options, (v) => skill = v),
        if (showOther) select('后选角色的检定', other, options, (v) => other = v),
        if (skill.startsWith('skill.') && !showOther)
          select('检定属性', ability, {
            '': '使用技能默认属性',
            for (final a in dnd5eAbilities) a.key: a.name,
          }, (v) => ability = v),
        if (dm) ...[
          if (canHelp)
            select('协助', selected.contains(helper) ? '' : helper, {
              '': '无协助',
              for (final s in widget.targets)
                if (!selected.contains(s))
                  s: '${_name(widget.data, s)} 协助 · 获得优势',
            }, (v) => helper = v),
          select('公开范围', visibility, {
            'public': '全桌可见',
            if (mode == 'single') 'personal': '仅 DM 和本人',
            'dm': '暗骰 · 仅 DM',
          }, (v) => visibility = v),
          if (visibility != 'dm')
            select('掷骰方式', method, {
              'ask': '玩家应答',
              if (mode == 'single') 'roll': 'DM 代掷',
              'passive': '被动值',
            }, (v) => method = v),
          if (!showOther)
            TextField(
              key: const Key('dnd.dc'),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '隐藏 DC · 留空只报总值'),
              onChanged: (v) => dc = v.trim(),
            ),
        ],
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('优势'),
              selected: advantage,
              onSelected: (v) => setState(() => advantage = v),
            ),
            FilterChip(
              label: const Text('劣势'),
              selected: disadvantage,
              onSelected: (v) => setState(() => disadvantage = v),
            ),
            if (assisted)
              FilterChip(
                label: const Text('用灵感'),
                selected: inspiration,
                onSelected: (v) => setState(() => inspiration = v),
              ),
          ],
        ),
        if ((advantage || inspiration || helped) && disadvantage)
          const Text('优劣抵消，按普通检定结算'),
        ExpansionTile(
          title: const Text('临时修正与附加骰'),
          children: [
            TextField(
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(labelText: '本次调整，例如 -2'),
              onChanged: (v) => adjust = v.trim(),
            ),
            select('额外骰', extra.toString(), {
              '0': '无',
              for (final n in [4, 6, 8, 10, 12, 20]) ...{
                '$n': '+1d$n',
                '-$n': '−1d$n',
              },
            }, (v) => extra = int.parse(v)),
          ],
        ),
        if (error.isNotEmpty)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        FilledButton(
          key: const Key('dnd.roll'),
          onPressed: submit,
          child: Text(
            dm && visibility != 'dm' && method == 'ask'
                ? '发送检定'
                : method == 'passive'
                ? '计算被动值'
                : '掷 D20',
          ),
        ),
      ],
    );
  }
}
