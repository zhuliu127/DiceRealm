// ============================================================
// 桌面只使用本席已经获准的数据。展开面板共用房间状态，返回不退出房间。
part of 'table.dart';

typedef _Shortcut = ({
  String label,
  IconData icon,
  VoidCallback? tap,
  String key,
  bool main,
});
_Shortcut _cmd(
  String key,
  String label,
  IconData icon,
  VoidCallback? tap, {
  bool main = false,
}) => (label: label, icon: icon, tap: tap, key: key, main: main);

extension _RoomLayout on _TableState {
  bool get _online => current.link == RoomLinkState.connected;
  bool get _playing => phase == 'exploration';
  bool get _allowed =>
      _online &&
      _playing &&
      !watch &&
      (dm || _binding(data, seat)['ready'] == true);

  Widget _tile(_Shortcut item, {bool horizontal = false}) {
    final hot = item.main && item.tap != null;
    final fg = item.tap == null
        ? Colors.white38
        : hot
        ? _ink
        : Colors.white;
    final glyph = Icon(
      item.icon,
      size: horizontal ? 19 : 23,
      color: hot
          ? _ink
          : item.tap == null
          ? Colors.white38
          : _gold,
    );
    final label = Text(
      item.label,
      style: TextStyle(fontSize: 14, color: fg, fontWeight: FontWeight.w600),
      maxLines: 1,
    );
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: hot ? _gold : RoomFinish.adventure.raised,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          decoration: RoomFinish.adventure.button(
            hot: hot,
            enabled: item.tap != null,
            radius: 12,
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: RoomFinish.adventure.buttonEdge(
              hot: hot,
              enabled: item.tap != null,
              radius: 12,
            ),
            child: InkWell(
              key: Key(item.key),
              borderRadius: BorderRadius.circular(12),
              onTap: item.tap,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: horizontal
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [glyph, const SizedBox(width: 6), label],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [glyph, const SizedBox(height: 5), label],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(List<_Shortcut> list, {bool horizontal = false}) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final t in list) Expanded(child: _tile(t, horizontal: horizontal)),
    ],
  );
  Widget _section(String text, int dest, {String? key}) => SizedBox(
    height: 40,
    child: InkWell(
      key: key == null ? null : Key(key),
      onTap: () => showPage(dest),
      child: Row(
        children: [
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: _gold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Icon(Icons.open_in_full, size: 16, color: _soft),
          const SizedBox(width: 10),
        ],
      ),
    ),
  );
  Widget _surface(Widget child) => Material(
    color: _panel,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: CustomPaint(
      painter: const RoomEtching(RoomFinish.adventure),
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
  Widget _mapTile(BuildContext ctx) {
    final sc = asMap(current.state['scene']);
    final photo = roomText(sc['image'] ?? '');
    final hasMap = photo.isNotEmpty;
    final title = roomText(sc['name'] ?? '');
    Widget preview = const SizedBox.shrink();
    if (hasMap) {
      try {
        preview = Image.memory(
          base64Decode(photo.split(',').last),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const Center(child: Text('地图无法解码')),
        );
      } on FormatException {
        preview = const Center(child: Text('地图数据不完整'));
      }
    }
    return _surface(
      InkWell(
        key: const Key('dnd.scene'),
        onTap: () => hasMap || dm ? map() : showPage(2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasMap)
              preview
            else
              IgnorePointer(child: RoomFinish.adventure.emptyScene),
            if (!hasMap)
              Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 30, 12, 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.map_outlined, color: _gold, size: 42),
                        const SizedBox(height: 8),
                        Text(
                          dm ? '选择地图与绘制遮罩' : '等待 DM 公开地图',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                color: const Color(0xa61a0e15),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title.isEmpty ? '探索地图' : title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      dm ? Icons.edit_outlined : Icons.fullscreen,
                      size: 19,
                      color: _gold,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_Shortcut> _rolls(_BattlePanel p) => [
    if (!p.fighting || dm)
      _cmd(
        'dnd.check',
        dm ? '发检定' : '技能与豁免',
        Icons.casino_outlined,
        () => check(),
        main: true,
      ),
    _cmd(
      'dnd.roll20',
      'D20',
      Icons.hexagon_outlined,
      () => send('dnd.dice', {'dice': '1d20'}),
    ),
    _cmd('dnd.free', '自由骰', Icons.casino, dice),
  ];
  Widget streamView(
    BuildContext ctx,
    BoxConstraints box,
    _BattlePanel p,
    List<Data> tasks,
    List<Widget> team,
    List<Widget> admin,
    String status,
  ) {
    final lobby = phase == 'lobby', paused = phase == 'paused';
    final urgent = p.busy || p.pending.isNotEmpty;
    final latest = _records(current.state).firstOrNull;
    final mine = _binding(data, seat);
    final compact = _BattlePanel(
      data,
      dm,
      seat,
      watch,
      send,
      tip,
      compact: true,
    );
    final cards = [
      if (_playing || paused)
        _cmd(
          'dnd.tile.battle',
          p.fighting ? '战斗详情' : '单位与行动',
          Icons.shield_outlined,
          () => showPage(3),
        ),
      _cmd(
        'dnd.tile.team',
        '队伍 ${players.length}',
        Icons.groups_outlined,
        () => showPage(4),
      ),
      _cmd('dnd.tile.log', '记录与发言', Icons.forum_outlined, () => showPage(1)),
      if (dm) _cmd('dnd.tile.admin', '房间管理', Icons.tune, () => showPage(5)),
      if (!dm && !watch && mine.isNotEmpty)
        _cmd('dnd.tile.self', '我的角色', Icons.badge_outlined, () => showPage(6)),
    ];
    final short = box.maxHeight < 360;
    return SingleChildScrollView(
      key: ValueKey(
        'dnd.stream.$seat.$phase.${urgent
            ? 'pending'
            : p.fighting
            ? 'fight'
            : 'free'}.${tasks.isNotEmpty}',
      ),
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lobby && box.maxHeight > 250) _hero(status),
          if (paused || lobby || phase == 'closed') ...admin,
          if (urgent && _online && _playing) compact,
          if (tasks.isNotEmpty) _tasks(tasks),
          if (!dm && !watch && (!(_playing || paused) || mine['ready'] != true))
            _mine(mine),
          if (lobby || phase == 'closed') ...team,
          if ((_playing || paused) &&
              !urgent &&
              players.any(
                (m) => _actor(data, roomText(m['seat']))['avatar'] != null,
              ))
            SizedBox(
              height: 50,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final m in players)
                    if (_actor(data, roomText(m['seat'])).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: _portrait(
                            _actor(data, roomText(m['seat'])),
                            30,
                          ),
                          label: Text(_name(data, roomText(m['seat']))),
                          onPressed: () => showPage(4),
                        ),
                      ),
                ],
              ),
            ),
          if (_playing || paused) ...[
            if (!urgent && p.fighting && _online) compact,
            if (_allowed && !urgent)
              SizedBox(height: 52, child: _line(_rolls(p), horizontal: true)),
            if (!urgent && !p.fighting && _online && !watch) compact,
            if (dm && _playing && !urgent)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.fighting ? '遭遇进行中' : '探索进行中',
                      style: const TextStyle(color: _soft),
                    ),
                  ),
                  TextButton(
                    onPressed: () => send('dnd.pause'),
                    child: const Text('暂停'),
                  ),
                  TextButton(
                    onPressed: () => clue('*'),
                    child: const Text('公开线索'),
                  ),
                ],
              ),
            if (latest != null)
              InkWell(onTap: () => showPage(1), child: _record(latest)),
            if (short && box.maxWidth > 520)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: SizedBox(height: 174, child: _mapTile(ctx))),
                  Expanded(
                    child: Column(
                      children: [
                        for (int i = 0; i < cards.length; i += 2)
                          SizedBox(
                            height: 86,
                            child: _line(cards.skip(i).take(2).toList()),
                          ),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              SizedBox(
                height: (box.maxWidth * .52).clamp(138, 350).toDouble(),
                child: _mapTile(ctx),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: (box.maxWidth / cards.length).clamp(78, 115).toDouble(),
                child: _line(cards),
              ),
            ],

            if (watch) const Text('旁观模式 · 仅查看公开桌面'),
          ],
        ],
      ),
    );
  }

  Widget _party() {
    final members = players;
    return _surface(
      Column(
        children: [
          _section(
            '冒险队伍 · ${ready.length}/${members.length}',
            4,
            key: 'dnd.tile.team',
          ),
          if (members.isEmpty)
            const Expanded(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('分享房间号，等待玩家加入', textAlign: TextAlign.center),
                ),
              ),
            )
          else
            for (final m in members.take(6))
              Expanded(
                child: Builder(
                  builder: (ctx) {
                    final s = roomText(m['seat']);
                    final a = _actor(data, s), b = _binding(data, s);
                    final hp = jsNum(a['hp']), max = jsNum(a['maxHp']);
                    final mine = s == seat, full = (mine || dm) && a.isNotEmpty;
                    final detail = full
                        ? 'HP $hp/$max  ·  AC ${asMap(a['stats'])['ac']}${a['focus'] == null ? '' : '  ·  专注'}'
                        : roomText(a['injury'] ?? a['className'] ?? '未提交角色');
                    return InkWell(
                      key: Key(full && dm ? 'review.$s' : 'dnd.member.$s'),
                      onTap: () => full ? review(s) : showPage(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xff50272b) : null,
                          border: const Border(
                            top: BorderSide(color: Colors.white10),
                          ),
                        ),
                        child: LayoutBuilder(
                          builder: (_, area) => Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Row(
                                  children: [
                                    if (a.isNotEmpty)
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: _portrait(a, 26),
                                      )
                                    else
                                      Icon(
                                        m['online'] == true
                                            ? Icons.circle
                                            : Icons.circle_outlined,
                                        size: 8,
                                        color: m['online'] == true
                                            ? const Color(0xff84d7b9)
                                            : _soft,
                                      ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        roomText(a['name'] ?? m['nickname']),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      b['review'] == 'pending'
                                          ? '审卡'
                                          : b['ready'] == true
                                          ? '就绪'
                                          : m['online'] == true
                                          ? '待命'
                                          : '离线',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: _gold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (area.maxHeight >= 35)
                                Flexible(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    heightFactor: 1,
                                    child: Text(
                                      detail,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: _soft,
                                      ),
                                    ),
                                  ),
                                ),
                              if (max > 0 && area.maxHeight >= 47)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: LinearProgressIndicator(
                                    value: (hp / max).clamp(0, 1),
                                    minHeight: 3,
                                    color: hp * 2 <= max
                                        ? const Color(0xfff39781)
                                        : const Color(0xff84d7b9),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          if (!watch)
            SizedBox(
              height: 50,
              child: _line([
                _cmd(
                  'dnd.tile.admin',
                  dm ? '房间管理' : '角色与同步',
                  dm ? Icons.tune : Icons.assignment_ind_outlined,
                  () => showPage(dm ? 5 : 4),
                ),
              ], horizontal: true),
            ),
        ],
      ),
    );
  }

  Widget _recent() {
    final items = _records(current.state);
    return _surface(
      Column(
        children: [
          _section('游戏记录', 1, key: 'dnd.tile.log'),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) {
                final rows = (box.maxHeight / 67).floor().clamp(1, 14);
                if (items.isEmpty) {
                  return const Center(
                    child: Text('等待第一条记录', style: TextStyle(color: _soft)),
                  );
                }
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (final e in items.take(rows).toList().reversed)
                      SizedBox(
                        height: box.maxHeight / rows,
                        child: InkWell(
                          onTap: () => showPage(1),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: Colors.white10),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    [
                                      if (e['visibility'] == 'dm') '仅 DM',
                                      if (e['visibility'] == 'personal') '私密',
                                      e['actor'] ?? e['nickname'],
                                      e['label'] ?? '发言',
                                    ].whereType<String>().join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: _gold,
                                    ),
                                  ),
                                ),
                                Flexible(
                                  flex: 2,
                                  child: Text(
                                    e['total'] == null
                                        ? roomText(e['text'] ?? e['detail'])
                                        : '${asList(e['rolls']).join('/')} ${signed(e['bonus'])} → ${e['total']}${e['success'] == null
                                              ? ''
                                              : e['success'] == true
                                              ? '  成功'
                                              : '  失败'}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          if (!watch)
            SizedBox(
              height: 50,
              child: _line([
                _cmd(
                  'dnd.chat',
                  '向全桌发言',
                  Icons.chat_bubble_outline,
                  () => showPage(1),
                ),
              ], horizontal: true),
            ),
        ],
      ),
    );
  }

  List<_Shortcut> _actions(BuildContext ctx, _BattlePanel p, List<Data> tasks) {
    final mine = _binding(data, seat), a = p.actor(p.active);
    final canAct = dm || p.active == p.mine && p.mine.isNotEmpty;
    final urgent = p.busy || p.pending.isNotEmpty;
    final canMove =
        canAct &&
        p.fighting &&
        conscious(a) &&
        a['surprised'] != true &&
        p.enc['deathDue'] != true;
    return [
      if (phase == 'lobby' && dm)
        _cmd(
          'dnd.start',
          '开始探索',
          Icons.play_arrow,
          ready.isEmpty || !_online ? null : start,
          main: true,
        ),
      if (!dm && !watch && phase != 'closed' && mine['ready'] != true)
        if (mine['review'] == 'approved')
          _cmd(
            'dnd.ready',
            '准备',
            Icons.check,
            () => send('dnd.ready', {
              'submission': mine['submission'],
              'ready': true,
            }),
            main: true,
          )
        else if (mine.isEmpty || mine['review'] == 'returned')
          _cmd('dnd.bind', '选择角色', Icons.person_add_alt, choose, main: true)
        else
          _cmd(
            'dnd.reviewing',
            '等待审卡',
            Icons.hourglass_empty,
            () => showPage(4),
          ),
      if (phase == 'paused' && dm)
        _cmd(
          'dnd.resume',
          '继续${p.fighting ? '战斗' : '探索'}',
          Icons.play_arrow,
          () => send('dnd.resume'),
          main: true,
        ),
      if (_playing && (tasks.isNotEmpty || urgent))
        _cmd(
          'dnd.prompt',
          urgent ? '处理待办' : '检定 ${tasks.length}',
          Icons.notification_important_outlined,
          () => showPage(3),
          main: true,
        ),
      if (_allowed && !urgent) ...[
        if (canMove) ...[
          if (p.enc['action'] == true || jsNum(p.enc['strikes']) > 0)
            _cmd(
              'battle.attack',
              '攻击',
              Icons.gps_fixed,
              () => p.attack(ctx, p.active),
              main: true,
            ),
          if (jsNum(p.enc['feet']) > 0)
            _cmd(
              'battle.walk',
              '移动',
              Icons.directions_walk,
              () => p.form(ctx, 'walk', '申报移动', {'actor': p.active, 'feet': 5}),
            ),
          _cmd(
            'battle.action',
            '其他动作',
            Icons.bolt,
            () => p.form(ctx, 'action', '选择行动', {
              'actor': p.active,
              'action': '疾走',
            }),
          ),
        ],
        if (canAct && p.fighting)
          if (p.enc['deathDue'] == true)
            _cmd(
              'battle.death.${p.active}',
              '死亡豁免',
              Icons.healing,
              () => p.go('death', {'actor': p.active}),
              main: true,
            )
          else
            _cmd(
              'battle.next',
              dm ? '下一位' : '结束回合',
              Icons.skip_next,
              () => p.go('next', {'actor': p.active}),
            ),
        if (!p.fighting || !canMove) ..._rolls(p),
        _cmd(
          'battle.magic',
          '法术与资源',
          Icons.auto_awesome,
          () => p.menu(ctx, 'main'),
        ),
        if (dm && !p.fighting) ...[
          _cmd(
            'battle.rest',
            '休息',
            Icons.bedtime_outlined,
            () => p.menu(ctx, 'rest'),
          ),
          _cmd('battle.npc', '加单位', Icons.person_add_alt, () => p.addNpc(ctx)),
          _cmd(
            'battle.start',
            '发起先攻',
            Icons.shield_outlined,
            () => p.form(ctx, 'start', '选择参战单位', {
              'selected': p.roster
                  .where(
                    (id) => !['out', 'dead'].contains(p.actor(id)['lifeState']),
                  )
                  .toList(),
              'shared': true,
            }, confirm: '开始战斗'),
          ),
        ],
      ],
      if (_playing || phase == 'paused')
        _cmd(
          'dnd.tile.battle',
          p.fighting ? '先攻与单位' : '单位与行动',
          Icons.view_list,
          () => showPage(3),
        ),
      if (!_playing || watch)
        _cmd('dnd.tab.2', '地图', Icons.map_outlined, () => showPage(2)),
      if (!_playing || watch)
        _cmd('dnd.tab.1', '记录', Icons.forum_outlined, () => showPage(1)),
    ];
  }

  Widget board(
    BuildContext ctx,
    BoxConstraints box,
    _BattlePanel panel,
    List<Data> tasks,
    String status,
  ) {
    final list = _actions(ctx, panel, tasks);
    final half = list.length > 4 ? (list.length + 1) ~/ 2 : list.length;
    final short = box.maxHeight < 450;
    final fighting = panel.fighting;
    final whose = panel.active.isEmpty ? 'DM 处理中' : panel.name(panel.active);
    final prompt = panel.spell.isNotEmpty
        ? '法术应答'
        : panel.rest.isNotEmpty
        ? '休息中'
        : panel.checks.isNotEmpty
        ? '专注豁免'
        : panel.pending.isNotEmpty
        ? '战斗待办'
        : tasks.isNotEmpty
        ? '${tasks.length} 项检定待答'
        : status;
    final center = Column(
      children: [
        _surface(
          InkWell(
            onTap: () => showPage(_playing ? 3 : 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              height: fighting ? 60 : 42,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.explore_outlined,
                          color: _gold,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            fighting
                                ? '第 ${panel.enc['round']} 轮 · $whose'
                                : phase == 'lobby'
                                ? '等待队伍集结'
                                : 'D&D 5E',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          prompt,
                          style: const TextStyle(fontSize: 13, color: _gold),
                        ),
                      ],
                    ),
                  ),
                  if (fighting)
                    Flexible(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          panel.order.map((id) => panel.name(id)).join(' → '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _soft),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Expanded(child: _mapTile(ctx)),
        const SizedBox(height: 4),
        for (int i = 0; i < list.length; i += half)
          SizedBox(
            height: short ? 52 : 76,
            child: _line(
              list.skip(i).take(half).toList(),
              horizontal: short && box.maxWidth > 950,
            ),
          ),
      ],
    );
    return Padding(
      key: const Key('dnd.board'),
      padding: const EdgeInsets.all(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 23, child: _party()),
          const SizedBox(width: 8),
          Expanded(flex: 49, child: center),
          const SizedBox(width: 8),
          Expanded(flex: 28, child: _recent()),
        ],
      ),
    );
  }
}
