// ============================================================
// D&D 5E 探索桌面。正式联机只使用当前连接的视角，本机演练可换席。
import 'dart:convert';

import '../room_text.dart';
import '../room_finish.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/js_compat.dart';
import '../../../domain/room_model.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/room/commands.dart';
import '../../../domain/dnd5e/room/sheet_codec.dart';
import '../../../repo/repo_scope.dart';
import '../../create/create_flow_page.dart';
import '../room_invite.dart';
import '../room_scope.dart';
import '../room_session.dart';
import '../room_session_local.dart';
import '../room_controller.dart';
import 'map_editor.dart';
import '../../../repo/avatar_thumb.dart' show avatarValueOf, avatarThumbEncoder;
import '../../widgets/avatar_picker.dart' show AvatarThumb;
import '../sheets/sheet_prep_import.dart';

import '../../../domain/dnd5e/room/combat.dart';
import '../../../domain/dnd5e/room/hit_points.dart';
import '../../../domain/dnd5e/room/magic.dart';
import '../../../domain/dnd5e/room/roster_sync.dart';
part 'adventure.dart';
part 'layout.dart';
part 'dialogs.dart';
part 'battle_panel.dart';
part 'battle_form.dart';
part 'prep.dart';
part 'prep_form.dart';

typedef Data = Map<String, Object?>;
const _ink = Color(0xff160f17),
    _panel = Color(0xff2b1d24),
    _gold = Color(0xffffcf81),
    _soft = Color(0xffd7baac);
String signed(Object? n) => jsNum(n) >= 0 ? '+$n' : '$n';
Data _binding(Data data, String seat) => asMap(asMap(data['bindings'])[seat]);
Data _actor(Data data, String seat) =>
    asMap(asMap(data['actors'])[_binding(data, seat)['actorId']]);
String _name(Data data, String seat) =>
    roomText(_actor(data, seat)['name'] ?? seat);

Widget _portrait(Data a, double size) => AvatarThumb(
  key: ValueKey('dnd.avatar.${a['id']}'),
  relPath: roomAvatarDataUriSafe(a),
  name: roomText(a['name']),
  size: size,
);
String? roomAvatarDataUriSafe(Data actor) {
  final thumb = dndThumbnail(actor['avatar']);
  return thumb.isEmpty ? null : thumb;
}

void preparePractice(LocalLoopbackSession session) {
  if (session.role != RoomRole.kp ||
      session.runtimeType != LocalLoopbackSession ||
      asMap(session.state['dnd'])['practice'] != true) {
    return;
  }
  for (final seat in ['a', 'b']) {
    if (session.clients.containsKey(seat)) continue;
    session.attach(seat, RoomClient(seat: seat, role: RoomRole.player));
    final join = session.host.attachPeer({
      'seat': seat,
      'role': RoomRole.player,
      'cid': 'local-$seat',
      'nickname': seat == 'a' ? '玩家一' : '玩家二',
    });
    session.pumpPlans(join.out);
  }
}

class DndTable extends StatefulWidget {
  const DndTable({super.key});
  @override
  State<DndTable> createState() => _TableState();
}

class _TableState extends State<DndTable> {
  String practiceSeat = kHostSeat;
  int page = 0;
  void showPage(int value) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => page = value);
  }

  final message = TextEditingController();
  final views = <String, LocalLoopbackSession>{};
  final waiting = <String, String>{};
  bool get practice =>
      session.runtimeType == LocalLoopbackSession &&
      asMap(session.state['dnd'])['practice'] == true;
  RoomSession get session => RoomScope.read(context).session;
  RoomController get controller => RoomScope.read(context).controller;
  RoomSession get current {
    if (!practice || practiceSeat == kHostSeat) return session;
    return views.putIfAbsent(
      practiceSeat,
      () => (session as LocalLoopbackSession).viewFor(
        practiceSeat,
        RoomRole.player,
      ),
    );
  }

  String get seat => current.seat;
  bool get dm => current.role == RoomRole.kp;
  bool get watch => current.role == RoomRole.spectator;
  Data get data => asMap(current.state['dnd']);
  String get phase => roomText(data['phase']);
  List<Data> get players =>
      asList(current.state['members'])
          .map(asMap)
          .where((m) => m['role'] == 'player')
          .toList();
  List<String> get ready => players
      .map((m) => roomText(m['seat']))
      .where((s) => _binding(data, s)['ready'] == true)
      .toList();
  @override
  void dispose() {
    for (final view in views.values) {
      view.dispose();
    }
    message.dispose();
    super.dispose();
  }

  void tip(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
      );
  }

  Future<void> send(String op, [Data args = const {}]) async {
    if (!mounted) return;
    final client = current;
    final key = client.seat;
    if (client.link != RoomLinkState.connected) {
      tip('正在重连，操作未发送');
      return;
    }
    if (waiting.containsKey(key)) {
      tip('正在等待房主确认');
      return;
    }
    final p = dndCommand(client.state, key, op, args);
    final before = client.lastNotice;
    final original = client.lastSeq;
    setState(() => waiting[key] = op);
    try {
      await client.sendIntent(RoomIntent.act, p);
      for (var i = 0; i < 80 && mounted; i++) {
        final view = asMap(client.state['dnd']);
        final ack = key == kHostSeat
            ? asMap(asMap(view['receipts'])[key])
            : asMap(view['receipt']);
        if (ack['commandId'] == p['commandId']) return;
        if (client.lastNotice != null &&
            (client.lastNotice != before ||
                client.lastSeq > original && client is LocalLoopbackSession)) {
          tip(client.lastNotice!);
          return;
        }
        if (op == 'dnd.bind' &&
            _binding(view, key)['charId'] == asMap(p['card'])['id'] &&
            _binding(view, key)['version'] == asMap(p['card'])['updatedAt']) {
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      if (mounted) {
        await client.pullSync();
        tip('尚未确认，已请求同步，请核对最新状态');
      }
    } catch (e) {
      tip('发送失败，请检查连接');
    } finally {
      if (mounted) setState(() => waiting.remove(key));
    }
  }

  Future<void> save() async {
    final ok = await controller.saveNow();
    if (!mounted) return;
    if (ok) {
      await controller.hostAction('dnd.share', {
        'sessionId': data['sessionId'],
      });
    }
    tip(ok ? '已保存主持档，并向在线玩家发送个人进度' : '保存失败，请检查可用空间');
  }

  Future<void> review(String s) async {
    final b = _binding(data, s);
    final a = _actor(data, s);
    final pending = dm && b['review'] == 'pending';
    final result = await _sheet<String>(
      context,
      _CardDetails(a, pending: pending),
    );
    if (!mounted || result == null) return;
    final reason = result == 'return'
        ? await _ask(context, '退回原因', '例如，请确认护甲和盾牌的熟练项')
        : null;
    if (!mounted || result == 'return' && reason == null) return;
    await send('dnd.review', {
      'seat': s,
      'submission': b['submission'],
      'approve': result == 'accept',
      'ackIssues': true,
      'reason': reason ?? '',
    });
  }

  Future<void> choose() async {
    final cards = RepoScope.read(context).alive
        .where((c) => c.ruleSystemId == 'dnd5e')
        .toList();
    final result = await _sheet<String>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '选择冒险者',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const Text('提交本团副本。DM 审卡后才能准备，房内进度不会自动改写名册。'),
          for (final c in cards)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AvatarThumb(
                relPath: avatarValueOf(c.raw['avatar']),
                name: c.characterName,
                size: 42,
              ),
              title: Text(c.characterName),
              subtitle: Text(
                '${c.basicInfo['raceName']} · ${c.basicInfo['className']}  Lv.${c.basicInfo['level']}  ·  HP ${c.status['currentHP']}/${c.status['maxHP']}',
              ),
              onTap: () => Navigator.pop(context, c.id),
            ),
          if (cards.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('名册中还没有可用的 D&D 5E 角色。'),
            ),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, '@create'),
            icon: const Icon(Icons.add),
            label: const Text('按流程新建角色'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    if (result == '@create') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const CreateFlowPage(
            initialRuleId: 'dnd5e',
            skipRules: true,
            returnToRoom: true,
          ),
        ),
      );
      if (mounted) await choose();
    } else {
      final c = cards.firstWhere((c) => c.id == result);
      final bindingSeat = seat;
      String? thumb;
      if (avatarValueOf(c.raw['avatar']) != null ||
          c.raw['avatar']?.toString().startsWith('data:image/') == true) {
        try {
          thumb = await avatarThumbEncoder(c.raw['avatar']);
        } on Exception {
          thumb = null;
        }
      }
      if (!mounted || seat != bindingSeat) return;
      await send('dnd.bind', {'card': dndCardPayload(c, thumbnail: thumb)});
    }
  }

  Future<void> check([String? s]) async {
    if (ready.isEmpty) {
      tip('请先让玩家完成准备');
      return;
    }
    final result = await _sheet<Data>(
      context,
      _CheckForm(
        dm: dm,
        data: data,
        targets: dm ? ready : [seat],
        initial: s ?? (dm ? ready.first : seat),
      ),
    );
    if (!mounted || result == null) return;
    final direct = result.remove('direct') == true;
    await send(dm && !direct ? 'dnd.check.request' : 'dnd.check', result);
  }

  Future<void> clue(String s) async {
    final text = await _ask(
      context,
      s == '*' ? '公开线索' : '仅发给 ${_name(data, s)}',
      '输入线索，确认后发送',
    );
    if (text != null &&
        text.isNotEmpty &&
        mounted &&
        await _confirm(
          context,
          s == '*' ? '公开给全桌？' : '只发送给 ${_name(data, s)}？',
          text,
        )) {
      await send('dnd.clue', {'seat': s, 'text': text});
    }
  }

  Future<void> dice() async {
    final p = await _sheet<Data>(context, _FreeDice(dm: dm));
    if (p != null) await send('dnd.dice', p);
  }

  Future<void> map() async {
    final s = current;
    final ctl = controller;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MapEditor(session: s, controller: ctl),
      ),
    );
  }

  Future<void> start() async {
    final absent = players
        .where((m) => !ready.contains(m['seat']) || m['online'] != true)
        .map((m) => m['nickname'])
        .join('、');
    if (absent.isNotEmpty &&
        !await _confirm(context, '还有成员未就绪', '$absent 将暂时缺席，仍要开团吗？')) {
      return;
    }
    await send('dnd.start');
  }

  @override
  Widget build(BuildContext context) {
    RoomScope.of(context);
    final typing = page == 1 && MediaQuery.viewInsetsOf(context).bottom > 0;
    final meta = asMap(current.state['meta']);
    final name = roomText(meta['name']);
    final status = phase == 'exploration' && data['encounter'] != null
        ? '遭遇战'
        : const {
                'lobby': '集结',
                'exploration': '探索',
                'paused': '暂停',
                'closed': '结团',
              }[phase] ??
              '同步中';
    final mine = _binding(data, seat);
    final size = MediaQuery.sizeOf(context);
    final tablet =
        size.width > size.height &&
        size.shortestSide >= 560 &&
        size.width >= 720;
    final title = const {
      1: '记录与发言',
      2: '探索地图',
      3: '行动与待办',
      4: '冒险队伍',
      5: '房间管理',
      6: '我的角色',
    }[page];
    final active = phase == 'exploration';
    final fighting = data['encounter'] != null;
    final locked =
        fighting ||
        data['combatPending'] != null ||
        data['spell'] != null ||
        data['rest'] != null ||
        asMap(data['focusChecks']).isNotEmpty;
    final tasks = asMap(data['requests']).values.map(asMap).toList();
    final connected = current.link == RoomLinkState.connected;
    final theme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _gold,
        brightness: Brightness.dark,
        surface: _panel,
        primary: _gold,
      ),
      scaffoldBackgroundColor: _ink,
      dividerColor: Colors.white12,
      inputDecorationTheme: const InputDecorationTheme(
        isDense: true,
        border: OutlineInputBorder(),
      ),
    );
    return Theme(
      data: RoomFinish.adventure.theme(theme),
      child: Builder(
        builder: (ctx) => PopScope<Object?>(
          canPop: page == 0,
          onPopInvokedWithResult: (popped, _) {
            if (!popped && page != 0) showPage(0);
          },
          child: Scaffold(
            resizeToAvoidBottomInset: page == 1,
            backgroundColor: _ink,
            body: RoomFinish.adventure.backdrop(
              Column(
                children: [
                  if (!typing)
                    Container(
                      padding: const EdgeInsets.fromLTRB(2, 3, 6, 3),
                      decoration: RoomFinish.adventure.bar,
                      child: Row(
                        children: [
                          if (page == 0)
                            const BackButton()
                          else
                            BackButton(onPressed: () => showPage(0)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title ?? name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'D&D 5E  ·  $status  ·  ${dm
                                      ? 'DM'
                                      : watch
                                      ? '旁观'
                                      : _name(data, seat)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _gold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (page != 0 &&
                              page != 3 &&
                              (tasks.isNotEmpty ||
                                  data['combatPending'] != null ||
                                  data['spell'] != null ||
                                  data['rest'] != null ||
                                  asMap(data['focusChecks']).isNotEmpty))
                            IconButton(
                              tooltip: '查看待办',
                              icon: const Icon(
                                Icons.notifications_active,
                                color: _gold,
                              ),
                              onPressed: () => showPage(3),
                            ),
                          TextButton(
                            onPressed: () async {
                              final full = dm && !practice;
                              final invite = await RoomInvite.forHost(current);
                              if (!mounted) return;
                              if (full && invite.base.isEmpty) {
                                tip('没有可用的服务地址，请检查房间连接');
                                return;
                              }
                              await Clipboard.setData(
                                ClipboardData(
                                  text: full ? invite.text : invite.code,
                                ),
                              );
                              tip(full ? '已复制加入信息' : '已复制房间号');
                            },
                            child: Text(current.code),
                          ),
                          if (dm && controller.canImportPrep)
                            TextButton(
                              key: const Key('dnd.prep'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(44, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                              ),
                              onPressed: () => openPrep(ctx),
                              child: const Text('备团'),
                            ),
                          if (dm)
                            IconButton(
                              tooltip: '保存进度',
                              onPressed: save,
                              icon: const Icon(Icons.save_outlined),
                            ),
                        ],
                      ),
                    ),
                  if (practice && !typing)
                    SizedBox(
                      height: 44,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            const Text(
                              '演练  ',
                              style: TextStyle(color: _soft, fontSize: 12),
                            ),
                            for (final pair in const {
                              'host': 'DM',
                              'a': '玩家一',
                              'b': '玩家二',
                            }.entries)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: ChoiceChip(
                                  key: Key('view.${pair.key}'),
                                  selected: seat == pair.key,
                                  label: Text(pair.value),
                                  onSelected: (_) => setState(() {
                                    practiceSeat = pair.key;
                                    message.clear();
                                    page = 0;
                                  }),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (!connected)
                    const Text('正在重连 · 暂停提交操作', style: TextStyle(color: _gold)),
                  if (waiting.containsKey(seat))
                    const LinearProgressIndicator(minHeight: 2),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (inner, box) {
                        final panel = _BattlePanel(
                          data,
                          dm,
                          seat,
                          watch,
                          send,
                          tip,
                        );
                        final admin = <Widget>[
                          if (dm)
                            _panelBox([
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (phase == 'lobby')
                                    FilledButton.icon(
                                      key: const Key('dnd.start'),
                                      onPressed: ready.isEmpty ? null : start,
                                      icon: const Icon(Icons.play_arrow),
                                      label: Text('开始探索 · ${ready.length} 人'),
                                    ),
                                  if (active)
                                    FilledButton.icon(
                                      onPressed: () => send('dnd.pause'),
                                      icon: const Icon(Icons.pause),
                                      label: const Text('暂停'),
                                    ),
                                  if (phase == 'paused')
                                    FilledButton(
                                      onPressed: () => send('dnd.resume'),
                                      child: Text(fighting ? '继续战斗' : '继续探索'),
                                    ),
                                  if (!locked &&
                                      phase != 'lobby' &&
                                      phase != 'closed')
                                    TextButton(
                                      onPressed: () async {
                                        if (await _confirm(
                                          ctx,
                                          '结束本团',
                                          '将保存本团最终进度。结团后不再接受新操作。',
                                        )) {
                                          await send('dnd.end');
                                        }
                                      },
                                      child: const Text('结团'),
                                    ),
                                  if (active)
                                    OutlinedButton(
                                      onPressed: () => clue('*'),
                                      child: const Text('公开线索'),
                                    ),
                                ],
                              ),
                            ]),
                        ];
                        final team = <Widget>[
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  '冒险队伍',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${ready.length} / ${players.length} 已准备',
                                style: const TextStyle(color: _soft),
                              ),
                            ],
                          ),
                          if (players.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 22),
                              child: Text('点击顶栏房间号复制加入信息。玩家提交角色后，在这里审卡。'),
                            ),
                          for (final m in players) _member(m),
                          if (watch) const Text('旁观模式 · 仅查看公开桌面'),
                        ];
                        if (typing || page == 1) return _feed();
                        if (page == 2) return _mapPreview();
                        if (page != 0) {
                          return ListView(
                            key: ValueKey('expanded-$seat-$page'),
                            padding: const EdgeInsets.all(12),
                            children: [
                              if (page == 3) ...[
                                if (_allowed &&
                                    !panel.busy &&
                                    panel.pending.isEmpty)
                                  SizedBox(
                                    height: 52,
                                    child: _line(
                                      _rolls(panel),
                                      horizontal: true,
                                    ),
                                  ),
                                if (tasks.isNotEmpty) _tasks(tasks),
                                if (connected && (active || phase == 'paused'))
                                  panel,
                                if (tasks.isEmpty &&
                                    !active &&
                                    phase != 'paused')
                                  const Text('当前没有待办'),
                              ],
                              if (page == 4) ...[
                                if (!watch && !dm) _mine(mine),
                                ...team,
                              ],
                              if (page == 6 && !dm && !watch) ...[
                                _mine(mine),
                                if (mine.isNotEmpty)
                                  _CardDetails(
                                    _actor(data, seat),
                                    pending: false,
                                  ),
                              ],
                              if (page == 5) ...[
                                ...admin,
                                if (!watch && !dm) _mine(mine),
                                if (dm)
                                  OutlinedButton.icon(
                                    onPressed: save,
                                    icon: const Icon(Icons.save_outlined),
                                    label: const Text('保存进度'),
                                  ),
                              ],
                            ],
                          );
                        }
                        if (tablet && box.maxHeight >= 260) {
                          return board(inner, box, panel, tasks, status);
                        }
                        return streamView(
                          inner,
                          box,
                          panel,
                          tasks,
                          team,
                          admin,
                          status,
                        );
                      },
                    ),
                  ),
                  if (!typing && !tablet && page < 3)
                    Material(
                      color: RoomFinish.adventure.well,
                      child: Row(
                        children: [
                          for (final item in [
                            (
                              Icons.groups_outlined,
                              '${phase == 'lobby' ? '队伍' : '桌面'}${tasks.isEmpty ? '' : ' (${tasks.length})'}',
                            ),
                            (Icons.forum_outlined, '记录'),
                            (Icons.map_outlined, '地图'),
                          ].indexed)
                            Expanded(
                              child: TextButton(
                                key: Key('dnd.tab.${item.$1}'),
                                onPressed: () => showPage(item.$1),
                                style: TextButton.styleFrom(
                                  backgroundColor: page == item.$1
                                      ? RoomFinish.adventure.selected
                                      : Colors.transparent,
                                  foregroundColor: page == item.$1
                                      ? _gold
                                      : _soft,
                                ),
                                child: Wrap(
                                  spacing: 5,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Icon(item.$2.$1, size: 19),
                                    Text(item.$2.$2),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero(String status) => Container(
    height: 92,
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(15),
      image: const DecorationImage(
        image: AssetImage('assets/images/dnd/dnd_lobby_header_16x9.webp'),
        fit: BoxFit.cover,
      ),
    ),
    child: Container(
      alignment: Alignment.bottomLeft,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        gradient: const LinearGradient(
          colors: [Color(0xea220d10), Color(0x18220d10)],
        ),
      ),
      child: Text(
        phase == 'lobby' ? '队伍集结中' : '冒险已$status',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );
  Future<void> syncRoster(Data binding) async {
    final repo = RepoScope.read(context);
    final id = roomText(binding['charId']);
    final card = repo.get(id);
    if (card == null || card.ruleSystemId != 'dnd5e') {
      tip('本机找不到绑定的 D&D 角色，未写入');
      return;
    }
    final ver = data['revision'], session = roomText(data['sessionId']);
    final diff = RosterDiff(card, _actor(data, seat), session);
    const labels = {
      'hp': 'HP、生命状态及死亡豁免',
      'tempHp': '临时 HP',
      'inspiration': '灵感',
      'xp': '经验',
      'gp': '金币',
      'cp': '铜币',
      'sp': '银币',
      'ep': '银金币',
      'pp': '铂金币',
    };
    final changed = labels.keys
        .where((k) => diff.display(diff.local, k) != diff.display(diff.room, k))
        .toList();
    if (changed.isEmpty && diff.items.isEmpty) {
      tip('与本机名册一致，没有待写入差异');
      return;
    }
    final selected = <String>{};
    final yes = await _sheet<bool>(
      context,
      StatefulBuilder(
        builder: (c, update) {
          Widget choice(String k, String label, String desc) =>
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                subtitle: Text(desc),
                value: selected.contains(k),
                onChanged: (b) => update(() {
                  if (b == true) {
                    selected.add(k);
                  } else {
                    selected.remove(k);
                  }
                }),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '同步到角色卡 · ${card.characterName}',
                style: Theme.of(c).textTheme.titleLarge,
              ),
              const Text('入房 → 房内 → 当前本机。只把勾选项的房内值写入名册。'),
              for (final k in changed)
                choice(
                  k,
                  labels[k]!,
                  [
                    if (diff.display(diff.entry, k) !=
                        diff.display(diff.local, k))
                      '本机已变更，请核对',
                    [
                      diff.entry,
                      diff.room,
                      diff.local,
                    ].map((m) => diff.display(m, k)).join(' → '),
                  ].join(' · '),
                ),
              for (final e in diff.items.entries)
                choice('loot.${e.key}', e.key, '追加 ${e.value} 件，保留现有装备'),
              FilledButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(c, true),
                child: Text('确认写入 ${selected.length} 项'),
              ),
            ],
          );
        },
      ),
    );
    if (yes != true || !mounted) return;
    if (data['revision'] != ver ||
        data['sessionId'] != session ||
        _binding(data, seat)['charId'] != id) {
      tip('房内数据已更新，请重新核对');
      return;
    }
    try {
      final ok = await repo.saveIfUnchanged(
        diff.merge(selected),
        diff.snapshot,
      );
      tip(ok ? '名册已保存' : '本机卡片已变更、已删除或保存失败，请重新核对后重试');
    } on FormatException catch (e) {
      tip(e.message);
    }
  }

  Widget _mine(Data b) {
    final state = b['review'];
    return _panelBox([
      Text(switch (state) {
        'pending' => '已提交 · 等待 DM 审卡',
        'approved' => b['ready'] == true ? '已准备' : '审卡通过 · 请准备',
        'returned' => '已退回 · ${b['reason']}',
        _ => '选择名册里的 D&D 角色',
      }),
      Wrap(
        spacing: 8,
        children: [
          if (phase != 'closed' &&
              (b.isEmpty || phase == 'lobby' || state == 'returned'))
            OutlinedButton(
              key: const Key('dnd.bind'),
              onPressed: choose,
              child: Text(b.isEmpty ? '选择角色' : '更换角色'),
            ),
          if (phase != 'closed' &&
              state == 'approved' &&
              (phase == 'lobby' || b['ready'] != true))
            FilledButton(
              key: const Key('dnd.ready'),
              onPressed: () => send('dnd.ready', {
                'submission': b['submission'],
                'ready': b['ready'] != true,
              }),
              child: Text(b['ready'] == true ? '取消准备' : '准备'),
            ),
          if (state == 'approved' &&
              phase != 'lobby' &&
              data['encounter'] == null &&
              data['spell'] == null &&
              data['rest'] == null &&
              data['combatPending'] == null &&
              asMap(data['focusChecks']).isEmpty)
            TextButton(
              onPressed: () => syncRoster(b),
              child: const Text('同步到角色卡'),
            ),
          if (b.isNotEmpty)
            TextButton(
              onPressed: () => review(seat),
              child: const Text('我的角色'),
            ),
        ],
      ),
    ]);
  }

  Widget _member(Data member) {
    final s = roomText(member['seat']);
    final b = _binding(data, s);
    final a = _actor(data, s);
    final full = a['stats'] is Map;
    final stats = asMap(a['stats']);
    final state = b['review'];
    return _panelBox([
      Row(
        children: [
          if (a.isNotEmpty)
            _portrait(a, 38)
          else
            CircleAvatar(
              radius: 17,
              backgroundColor: RoomFinish.adventure.selected,
              foregroundColor: _gold,
              child: Icon(
                b['ready'] == true ? Icons.check : Icons.person_outline,
                color: _gold,
                size: 19,
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  roomText(a['name'] ?? member['nickname']),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${a.isEmpty ? '尚未绑卡' : '${member['nickname']} · ${a['className']}'}${member['online'] == true ? '' : ' · 离线'}',
                  style: const TextStyle(color: _soft, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            b['ready'] == true
                ? '已准备'
                : state == 'approved'
                ? '待准备'
                : state == 'pending'
                ? '待审'
                : state == 'returned'
                ? '已退回'
                : '',
            style: const TextStyle(color: _gold),
          ),
        ],
      ),
      if (full)
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Text(
            'HP ${a['hp']}/${a['maxHp']}  ·  临时 ${a['tempHp']}  ·  AC ${stats['ac']}  ·  被动察觉 ${stats['passivePerception']}${a['inspiration'] == true ? '  ·  灵感' : ''}',
          ),
        ),
      if (a['injury'] != null) Text(roomText(a['injury'])),
      if (dm && full)
        Wrap(
          spacing: 4,
          children: [
            TextButton(
              key: Key('review.$s'),
              onPressed: () => review(s),
              child: Text(state == 'pending' ? '审卡' : '查看卡片'),
            ),
            if (data['encounter'] == null &&
                data['combatPending'] == null &&
                phase == 'exploration' &&
                b['ready'] == true) ...[
              TextButton(onPressed: () => check(s), child: const Text('检定')),
              TextButton(onPressed: () => clue(s), child: const Text('私密线索')),
              TextButton(
                onPressed: () => send('dnd.inspiration', {
                  'seat': s,
                  'grant': a['inspiration'] != true,
                }),
                child: Text(a['inspiration'] == true ? '收回灵感' : '授予灵感'),
              ),
            ],
            if (phase == 'paused' &&
                data['encounter'] == null &&
                data['combatPending'] == null)
              TextButton(
                onPressed: () async {
                  if (await _confirm(context, '解除绑定', '保留原角色在本团的消耗，允许玩家换卡。')) {
                    await send('dnd.unbind', {
                      'seat': s,
                      'submission': b['submission'],
                    });
                  }
                },
                child: const Text('解绑'),
              ),
          ],
        ),
    ]);
  }

  Widget _tasks(List<Data> list) => _panelBox([
    const Text(
      '待答检定',
      style: TextStyle(color: _gold, fontWeight: FontWeight.bold),
    ),
    for (final t in list) ...[
      const Divider(),
      Text(
        '${dm ? '${_name(data, roomText(t['seat']))} · ' : ''}${t['label']} · ${switch (t['mode']) {
          'advantage' => '优势',
          'disadvantage' => '劣势',
          _ => '普通',
        }}${dm && t['dc'] != null ? ' · DC ${t['dc']}' : ''}',
      ),
      if (t['helpedBy'] != null) Text('${t['helpedBy']} 协助'),
      if (t['visibility'] == 'personal') const Text('仅 DM 和本人可见'),
      if (phase == 'exploration')
        Wrap(
          spacing: 6,
          children: [
            FilledButton.tonal(
              onPressed: () => send('dnd.check.answer', {'requestId': t['id']}),
              child: Text(dm ? '代掷' : '掷 D20'),
            ),
            if (!dm && _actor(data, seat)['inspiration'] == true)
              TextButton(
                onPressed: () => send('dnd.check.answer', {
                  'requestId': t['id'],
                  'inspiration': true,
                }),
                child: const Text('用灵感掷骰'),
              ),
            if (dm)
              TextButton(
                onPressed: () async {
                  final value = await _ask(
                    context,
                    '录入桌面骰',
                    '最终采用的 D20 骰面（1–20）',
                  );
                  if (value == null) return;
                  if ((int.tryParse(value) ?? 0) < 1 ||
                      (int.tryParse(value) ?? 0) > 20) {
                    tip('请输入 1–20 的整数');
                    return;
                  }
                  await send('dnd.check.answer', {
                    'requestId': t['id'],
                    'manual': int.parse(value),
                  });
                },
                child: const Text('手录'),
              ),
          ],
        ),
      if (dm)
        TextButton(
          onPressed: () async {
            if (await _confirm(context, '取消检定', '多人联动检定会一起取消，已掷出的结果仍然保留。')) {
              await send('dnd.cancel', {'requestId': t['id']});
            }
          },
          child: const Text('取消请求'),
        ),
    ],
  ]);
  Widget _mapPreview() {
    final sc = asMap(current.state['scene']);
    final photo = roomText(sc['image'] ?? '');
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          roomText(sc['name'] ?? '探索地图'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (photo.isNotEmpty)
          InkWell(
            onTap: map,
            child: Image.memory(
              base64Decode(photo.split(',').last),
              gaplessPlayback: true,
            ),
          )
        else
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('DM 尚未公开地图。'),
          ),
        if (dm || photo.isNotEmpty)
          FilledButton.icon(
            onPressed: map,
            icon: const Icon(Icons.fullscreen),
            label: Text(dm ? '管理地图与遮罩' : '全屏查看'),
          ),
      ],
    );
  }

  Widget _feed() {
    final items = _records(current.state);
    return Column(
      children: [
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('发言和检定结果将显示在这里'))
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  itemCount: items.length,
                  itemBuilder: (_, i) => _record(items[i]),
                ),
        ),
        if (!watch)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: message,
                    decoration: const InputDecoration(hintText: '向全桌发言'),
                    onSubmitted: (_) => _chat(),
                  ),
                ),
                IconButton(
                  onPressed: _chat,
                  tooltip: '发送',
                  icon: const Icon(Icons.send_outlined),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _chat() async {
    final text = message.text.trim();
    if (text.isEmpty || current.link != RoomLinkState.connected) return;
    await current.sendIntent(RoomIntent.chat, {'text': text});
    message.clear();
  }
}

Widget _panelBox(List<Widget> children) => Container(
  width: double.infinity,
  margin: const EdgeInsets.symmetric(vertical: 6),
  padding: const EdgeInsets.all(12),
  decoration: const AdventurePanel(),
  child: Material(
    type: MaterialType.transparency,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  ),
);
List<Data> _records(Data state) {
  final all = [
    ...asList(asMap(state['dnd'])['history']),
    ...asList(state['chats']),
  ].map(asMap).toList();
  return all.reversed.toList()
    ..sort((a, b) => jsNum(b['seq']).compareTo(jsNum(a['seq'])));
}

Widget _record(Data e) {
  final log = e['total'] != null;
  final title = [
    if (e['visibility'] == 'dm') '仅 DM',
    if (e['visibility'] == 'personal') '私密',
    e['actor'] ?? e['nickname'],
    e['label'],
    if (e['dc'] != null) 'DC ${e['dc']}',
  ].where((v) => v != null && v != '').join(' · ');
  return _panelBox([
    if (title.isNotEmpty)
      Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.bold, color: _gold),
      ),
    if (e['text'] != null)
      Text(roomText(e['text']), style: const TextStyle(color: Colors.white)),
    if (log)
      Text(
        '${asList(e['rolls']).isEmpty ? '${e['base'] ?? 10}（被动）' : asList(e['rolls']).join(' / ')}  ${signed(e['bonus'])}  →  ${e['total']}${e['success'] == null
            ? ''
            : e['success'] == true
            ? '   成功'
            : '   失败'}',
        style: const TextStyle(color: Colors.white, fontSize: 17),
      ),
    if (jsTruthy(e['detail']))
      Text(
        roomText(e['detail']),
        style: const TextStyle(color: _soft, fontSize: 12),
      ),
  ]);
}

Future<bool> showPersonalView(BuildContext context, Data save) async {
  final data = asMap(save['dnd']);
  final me = _actor(data, roomText(save['forSeat']));
  final img = asMap(save['scene'])['image'];
  return await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (ctx) => Scaffold(
            appBar: AppBar(title: Text('${save['code']} · 个人进度')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('离线只读 · 重连后同步房主的最新进度'),
                if (me.isNotEmpty) _CardDetails(me, pending: false),
                if (img is String && img.isNotEmpty)
                  Image.memory(base64Decode(img.split(',').last)),
                for (final e in _records(save)) _record(e),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('重新加入房间'),
              ),
            ),
          ),
        ),
      ) ??
      false;
}
