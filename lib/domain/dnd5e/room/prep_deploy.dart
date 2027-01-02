// ============================================================
// prep_deploy.dart — 从 DM 私有备团库生成候场单位、遭遇或增援。
part of 'combat.dart';

/// 命令只带模板编号与本次调整。私有候选表从主持档读取，
/// 先在当前命令的副本里完成全组校验，任一错误都不写回房间。
extension _PrepDeployment on EncounterCommand {
  void deployPrep(List<Unit> templates) {
    authority();
    final mode = p['mode'];
    if (!const {'reserve', 'start', 'join'}.contains(mode) ||
        (mode == 'start' && battle.isNotEmpty) ||
        (mode == 'join' && battle.isEmpty)) {
      rejectBattle('遭遇状态已变化，请重新选择');
    }
    if (asMap(table['requests']).isNotEmpty) rejectBattle('请先处理当前检定');
    final choices = asList(p['units']);
    final ids = <String>{};
    if (mode == 'start') {
      for (final id in asList(p['ids'])) {
        if (id is! String || !ids.add(id)) rejectBattle('参战者重复或不可用');
        actor(id);
      }
    }
    final catalog = {
      for (final u in templates)
        if (u['fromPrepPack'] == true) u['id']: u,
    };
    final selected = <Object?>{};
    final names = actors.values.map(asMap).map((a) => a['name']).toSet();
    final count = actors.values
        .map(asMap)
        .where((a) => a['npc'] == true)
        .length;
    var created = 0;
    for (final choice in choices.map(asMap)) {
      final unit = catalog[choice['id']];
      if (unit == null || !selected.add(choice['id'])) {
        rejectBattle('备团单位已变化或重复，请重新选择');
      }
      final copies = bounded(choice['count'], 1, 30);
      if (count + created + copies > 30) {
        rejectBattle('场上和候场的 NPC、怪物合计最多 30 个，请先移除闲置单位');
      }
      final base = asMap(unit['stats']);
      final maxHp = bounded(choice['maxHp'] ?? unit['maxHp'], 1, 99999);
      final hp = bounded(choice['hp'] ?? unit['hp'], 0, maxHp);
      if (mode != 'reserve' && hp == 0) rejectBattle('0 HP 的单位请先调整生命或仅加入候场');
      final name = cleanText(unit['name'], 30);
      final stats = <String, Object?>{
        'ac': bounded(choice['ac'] ?? base['ac'], 0, 99),
        'speed': bounded(choice['speed'] ?? base['speed'], 0, 999),
        'initiative': bounded(
          choice['initiative'] ?? base['initiative'],
          -99,
          99,
        ),
        'modifiers': roomClone(asMap(base['modifiers'])),
      };
      var suffix = 1;
      for (var i = 0; i < copies; i++) {
        String label;
        do {
          label = suffix == 1 ? name : '$name $suffix';
          suffix++;
        } while (!names.add(label));
        final id = 'npc-$seq-${++created}';
        if (actors.containsKey(id)) rejectBattle('单位编号冲突');
        final important = choice['important'] == true;
        actors[id] = <String, Object?>{
          'id': id,
          'name': label,
          'rootName': name,
          'npc': true,
          'template': unit['id'],
          'hidden': choice['hidden'] != false,
          'important': important,
          'hp': hp,
          'maxHp': maxHp,
          'tempHp': bounded(unit['tempHp'] ?? 0, 0, 99999),
          'stats': roomClone(stats),
          'lifeState': hp > 0 ? 'active' : (important ? 'down' : 'out'),
          'avatar': unit['kind'] == 'monster' ? '怪' : '友',
          'weapons': roomClone(asList(unit['weapons'])),
          for (final k in const [
            'resist',
            'immune',
            'vulnerable',
            'saves',
            'skillsText',
            'features',
          ])
            k: cleanText(unit[k] ?? '', 1000),
          'note': cleanText(
            [unit['note'], unit['manualAttacks']].whereType<String>().join(' '),
            1200,
          ),
        };
        ids.add(id);
      }
    }
    if (created == 0 && mode != 'start') rejectBattle('请先选择单位');
    if (mode == 'start') {
      EncounterCommand(
        table,
        {'ids': ids.toList(), 'shared': p['shared'] == true},
        seat,
        seq,
        rng,
      ).start();
    } else if (mode == 'join') {
      if (order.length + created > 36) rejectBattle('本场最多可有 36 名参战者');
      final shared = <Object?, int>{};
      for (final id in ids) {
        final a = actor(id);
        final cmd = EncounterCommand(
          table,
          {
            'move': 'join',
            'actor': id,
            'revision': table['revision'],
            if (p['shared'] == true && shared.containsKey(a['template']))
              'initiative': {id: shared[a['template']]},
          },
          seat,
          seq,
          rng,
        );
        cmd.execute();
        shared[a['template']] = jsNum(a['initiative']);
      }
    }
    if (created > 0) log('已从备团部署 $created 个单位', secret: true);
  }
}
