// ============================================================
// battle_form.dart — 先攻和作战表单，提交前校验输入。
// ============================================================
part of 'table.dart';

class _BattleForm extends StatefulWidget {
  const _BattleForm({
    required this.panel,
    required this.title,
    required this.move,
    required this.values,
    required this.ids,
    required this.confirm,
  });
  final _BattlePanel panel;
  final String move, title, confirm;
  final List<String> ids;
  final Data values;
  @override
  State<_BattleForm> createState() => _BattleFormState();
}

class _BattleFormState extends State<_BattleForm> {
  late final v = widget.values;
  late final panel = widget.panel;
  late final ids = widget.ids;
  late final lines = asList(panel.pending['lines']).map(asMap).toList();
  String error = '';
  Widget field(
    String key,
    String label, {
    bool number = false,
    String hint = '',
    Object? initial,
    int limit = 80,
  }) {
    if (initial != null) v.putIfAbsent(key, () => initial);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        key: Key('field.$key'),
        initialValue: roomText(v[key]),
        maxLength: limit,
        keyboardType: number
            ? const TextInputType.numberWithOptions(signed: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          counterText: '',
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (s) {
          v[key] = number ? (int.tryParse(s.trim()) ?? s.trim()) : s.trim();
        },
      ),
    );
  }

  Widget flag(String k, String title, {bool initial = false}) {
    v.putIfAbsent(k, () => initial);
    return CheckboxListTile(
      key: Key('flag.$k'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      value: v[k] == true,
      title: Text(title),
      onChanged: (on) => setState(() => v[k] = on),
    );
  }

  Widget pick(String k, String label, Map<Object, String> choices) {
    if (choices.isEmpty) return const Text('没有可选目标');
    if (!choices.containsKey(v[k])) v[k] = choices.keys.first;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DropdownButtonFormField<Object>(
        key: ValueKey('pick.$k.${v[k]}'),
        initialValue: v[k],
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          for (final e in choices.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) => setState(() => v[k] = value),
      ),
    );
  }

  void submit() {
    try {
      final move = widget.move;
      final out = <String, Object?>{...v};
      if (move == 'start' || move == 'join') {
        final selected = move == 'start'
            ? asList(v['selected']).cast<String>()
            : ids;
        if (move == 'start' && selected.length < 2) {
          throw const FormatException('请至少选择两名参战者');
        }
        out['ids'] = selected;
        out['surprise'] = [
          for (final id in selected)
            if (v['surprise.$id'] == true) id,
        ];
        out['initiative'] = {
          for (final id in selected)
            if (jsTruthy(v['init.$id']) || v['init.$id'] == 0)
              id: bounded(v['init.$id'], -99, 199),
        };
      }
      if (move == 'npc') {
        for (final k in ['name', 'weapon', 'damageType', 'dice']) {
          if (roomText(v[k]).isEmpty) throw const FormatException('请补全名字和攻击资料');
        }
        damageRoll(() => 0, roomText(v['dice']));
        bounded(v['maxHp'], 1, 99999);
        bounded(v['ac'], 0, 99);
        bounded(v['speed'], 0, 999);
        bounded(v['initiative'], -99, 99);
        bounded(v['hit'], -99, 99);
      }
      if (move == 'adjust' || move == 'revise') {
        if (roomText(v['reason']).isEmpty) throw const FormatException('请说明原因');
        if (v['change'] == '伤害') out['_op'] = 'harm';
        if (move == 'revise') {
          out['lines'] = [
            for (int i = 0; i < lines.length; i++)
              {
                'value': bounded(v['value.$i'], 0, 99999),
                for (final k in ['half', 'resist', 'immune', 'vulnerable'])
                  k: v['$k.$i'] == true,
              },
          ];
        }
      }
      if (move == 'walk') bounded(v['feet'], 1, 9999);
      if (move == 'death') bounded(v['manual'], 1, 20);
      if (move == 'attack' || move == 'respond') {
        bounded(v['adjust'], -99, 99);
        if (v['cover'] == 99) throw const FormatException('全掩护不能直接选作目标');
        if (jsTruthy(v['extra'])) damageRoll(() => 0, roomText(v['extra']));
      }
      Navigator.pop(context, out);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final move = widget.move;
    final id = roomText(v['actor']);
    final weapons = attackOptions(panel.actor(id));
    final selected = asList(v['selected']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        if (move == 'npc') ...[
          field('name', '公开名', limit: 30),
          Row(
            children: [
              Expanded(child: field('ac', 'AC', number: true)),
              const SizedBox(width: 8),
              Expanded(child: field('maxHp', '生命上限', number: true)),
            ],
          ),
          Row(
            children: [
              Expanded(child: field('initiative', '先攻修正', number: true)),
              const SizedBox(width: 8),
              Expanded(child: field('speed', '速度（尺）', number: true)),
            ],
          ),
          flag('hidden', '隐藏参战 · 仅 DM 可见'),
          flag('important', '重要 NPC · 启用死亡豁免'),
          const Text('默认配备矛，请按单位资料核对攻击。'),
          field('weapon', '武器名称', limit: 32),
          field('hit', '命中加值', number: true),
          field('dice', '伤害骰与固定值', hint: '1d6+1', limit: 40),
          field('damageType', '伤害类型', limit: 18),
          flag('ranged', '远程攻击'),
          ExpansionTile(
            title: const Text('资料、抗性与私密备注'),
            maintainState: true,
            children: [
              field('avatar', '头像字标', limit: 1),
              field('privateName', '私密名'),
              field('type', '类型'),
              field('size', '体型'),
              field('saves', '豁免修正'),
              field('skillsText', '技能修正', hint: '运动 +3，察觉 +2'),
              for (final k in {
                'resist': '抗性',
                'immune': '免疫',
                'vulnerable': '易伤',
              }.entries)
                field(k.key, k.value, hint: '穿刺、挥砍，条件由 DM 核对'),
              field('features', '特性', limit: 240),
              field('note', '主持备注', limit: 240),
            ],
          ),
        ],
        if (move == 'start' || move == 'join') ...[
          const Text('先攻留空时由主机掷 D20 并加修正。填写时直接采用总值。同值顺序可在战斗中上移或下移。'),
          if (move == 'start') flag('shared', '同模板怪物共用先攻'),
          for (final s in ids)
            if (!['dead', 'out'].contains(panel.actor(s)['lifeState'])) ...[
              const Divider(),
              if (move == 'start')
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: selected.contains(s),
                  title: Text(
                    '${panel.name(s)}${panel.actor(s)['hidden'] == true ? " · 隐藏" : ""}',
                  ),
                  onChanged: (on) => setState(() {
                    if (on == true) {
                      selected.add(s);
                    } else {
                      selected.remove(s);
                    }
                  }),
                ),
              if (move == 'join' || selected.contains(s)) ...[
                field('init.$s', '先攻总值（可选）', number: true),
                flag('surprise.$s', '受突袭 · 首回合无法行动'),
              ],
            ],
        ],
        if (move == 'attack' || move == 'respond') ...[
          if (move == 'attack')
            pick('target', '攻击目标', {for (final s in ids) s: panel.name(s)})
          else
            Text('目标 · ${panel.name(roomText(v['target']))}'),
          pick('weapon', '武器', {
            for (int i = 0; i < weapons.length; i++)
              if (move == 'attack' || weapons[i]['ranged'] != true)
                i: '${weapons[i]['name']}  ${signed(weapons[i]['hit'])} · ${weapons[i]['dice']} ${weapons[i]['type']}',
          }),
          if (weapons.isNotEmpty && weapons[jsNum(v['weapon'])]['ammo'] != null)
            Text(
              '弹药 · ${asMap(panel.actor(id)['ammo'])[weapons[jsNum(v['weapon'])]['ammo']] ?? "未设置数量，由 DM 登记"}',
            ),
          pick('cover', '掩护', {
            0: '无遮掩',
            2: '半掩护 +2',
            5: '四分之三掩护 +5',
            99: '全掩护 · 不可直击',
          }),
          field('adjust', '本次命中修正', number: true),
          if (panel.actor(id)['inspiration'] == true)
            flag('inspiration', '使用灵感获得优势'),
          flag('adv', '优势'),
          flag('dis', '劣势'),
          flag('close', '距离不超过 5 尺 · 命中昏迷者重击'),
          if (panel.dm) ...[
            field('extra', '附加伤害骰（可选）', hint: '2d6'),
            field('extraType', '附加类型（留空同武器）'),
          ],
        ],
        if (move == 'walk') ...[
          field('feet', '本段移动尺数', number: true),
          flag('difficult', '困难地形 · 双倍消耗'),
          const Text('离开威胁范围前请先由 DM 触发借机攻击。'),
        ],
        if (move == 'death') field('manual', '最终 D20 骰面', number: true),
        if (move == 'action') ...[
          pick('action', '行动类型', {
            for (final k in [
              '疾走',
              '撤离',
              '闪避',
              '医药',
              '协助',
              '搜索',
              '躲藏',
              '推撞',
              '擒抱',
              '使用物品',
              '预备',
              '附赠动作',
              '自定义',
            ])
              k: k,
          }),
          if (['医药', '推撞', '擒抱', '协助'].contains(v['action']))
            pick('target', '目标', {
              for (final s in panel.order)
                if (s != id) s: panel.name(s),
            }),
          field(
            'detail',
            v['action'] == '预备'
                ? '触发条件与预备内容'
                : v['action'] == '附赠动作'
                ? '来源与内容'
                : '具体行动、协助对象或物品',
          ),
          const Text(
            '预备在下次自己回合开始时过期。协助由 DM 核对适用目标，持续到协助者下回合开始。物品与位置变化由 DM 裁定。',
          ),
        ],
        if (move == 'adjust') ...[
          pick('change', '调整项目', {
            for (final s in [
              '伤害',
              '治疗',
              '临时 HP',
              '更正 HP',
              '稳定',
              '自然苏醒',
              '失能',
              '解除失能',
              '弹药',
              if (panel.fighting) ...['移动额度', '动作', '附赠动作', '反应'],
            ])
              s: s,
          }),
          if (!['稳定', '自然苏醒', '失能', '解除失能'].contains(v['change']))
            field(
              'amount',
              const {
                    '临时 HP': '新临时 HP，按选择替换',
                    '更正 HP': '当前 HP 的新值',
                    '移动额度': '剩余移动尺数',
                    '弹药': '剩余数量',
                  }[v['change']] ??
                  (['动作', '附赠动作', '反应'].contains(v['change'])
                      ? '填 1 恢复，0 用掉'
                      : '数值'),
              number: true,
            ),
          if (v['change'] == '弹药') field('weapon', '对应武器名称', hint: '短弓'),
          if (v['change'] == '自然苏醒') const Text('由 DM 确认已过 1d4 小时，恢复 1 HP。'),
          if (v['change'] == '伤害') ...[
            field('damageType', '伤害类型'),
            flag('critical', '重击造成的伤害'),
            flag('half', '先减半，再处理抗性'),
          ],
          field('reason', '原因（必填）'),
        ],
        if (move == 'revise') ...[
          for (int i = 0; i < lines.length; i++) ...[
            field(
              'value.$i',
              '${lines[i]['type']} · 减免前数值',
              number: true,
              initial: lines[i]['value'],
            ),
            for (final e in {
              'half': '先减半',
              'immune': '免疫',
              'resist': '抗性',
              'vulnerable': '易伤',
            }.entries)
              flag('${e.key}.$i', e.value, initial: lines[i][e.key] == true),
          ],
          field('reason', '调整原因（必填）'),
        ],
        if (error.isNotEmpty)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        FilledButton(
          key: const Key('battle.submit'),
          onPressed: submit,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}
