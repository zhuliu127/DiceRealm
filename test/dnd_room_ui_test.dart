import 'package:flutter/material.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/domain/room_rule_module.dart';

import 'package:dice_realm/repo/room_save_store.dart';
import 'package:dice_realm/ui/room/room_entry_page.dart';

import 'support/app_harness.dart';

import 'package:dice_realm/ui/room/room_boot.dart';
import 'package:dice_realm/ui/room/room_scope.dart';
import 'package:dice_realm/ui/room/dnd5e/table.dart';

import 'dnd_room_stage_test.dart' show approve, send;

void main() {
  testWidgets('高密度平板六人桌，无滚动，旋转后保留会话', (t) async {
    final boot = await bootLocalRoom(
      code: 'ABCDEF',
      name: '长夜钟楼',
      nickname: 'DM',
      rules: 'dnd5e',
    );
    addTearDown(boot.dispose);
    for (final s in ['a', 'b', 'c', 'd', 'e', 'f']) {
      boot.host.attachPeer({
        'seat': s,
        'nickname': '非常长的玩家昵称$s',
        'cid': 'local-$s',
        'role': 'player',
      });
      approve(boot.host, s);
    }
    send(boot.host, 'host', 'dnd.start');
    for (int i = 0; i < 12; i++) {
      send(boot.host, 'host', 'dnd.clue', {
        'seat': '*',
        'text': '长线索内容测试' * 30,
      });
    }
    await pumpApp(
      t,
      home: Scaffold(
        body: RoomScope(
          session: boot.session,
          local: boot.local,
          controller: boot.controller,
          child: const DndTable(),
        ),
      ),
    );
    t.view.devicePixelRatio = 2.5;
    t.view.physicalSize = const Size(2560, 1600);
    await t.pumpAndSettle();
    final table = find.byKey(const Key('dnd.board'));
    expect(table, findsOneWidget);
    expect(
      find.descendant(of: table, matching: find.byType(Scrollable)),
      findsNothing,
    );
    for (final s in ['a', 'b', 'c', 'd', 'e', 'f']) {
      expect(find.byKey(Key('review.$s')).hitTestable(), findsOneWidget);
    }
    expect(t.takeException(), isNull);
    t.view.physicalSize = const Size(1600, 2560);
    await t.pumpAndSettle();
    expect(table, findsNothing);
    expect(find.byKey(const Key('dnd.tile.team')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('M1 同号多团，删除某个个人档不会删除主持档、其他团次或 CoC 档', (t) async {
    final store = InMemoryRoomSaveStore();
    const slot = 'dnd/view/s1/a';
    const base = {
      'meta': {'code': 'FOO888', 'name': '塔'},
      'rules': 'dnd5e',
      'sessionId': 's1',
      'dnd': {'phase': 'paused'},
    };
    store.put('FOO888', base);
    store.put('auto/FOO888/dnd-1', base);
    store.put('auto/FOO888/dnd-2', {...base, 'sessionId': 's2'});
    store.put(slot, {...base, 'kind': 'playerView', 'forSeat': 'a'});
    store.put('legacy', {
      'meta': {'code': 'FOO888', 'name': '旧案'},
    });
    await pumpApp(
      t,
      home: RoomEntryPage(saveStore: store, initialRule: 'dnd5e'),
    );
    if (!RoomModule.enabled) {
      expect(find.text('查看'), findsNothing);
      return;
    }
    expect(find.text('续玩'), findsNWidgets(2));
    expect(find.text('查看'), findsOneWidget);
    Future<void> remove(String slot) async {
      final row = find.byKey(RoomEntryKeys.resumeRemove(slot));
      await t.ensureVisible(row);
      await t.tap(row);
      await t.pump();
      await t.tap(row);
      await t.pumpAndSettle();
    }

    await remove(slot);
    expect(store.get(slot), isNull);
    expect(store.list(), hasLength(4));
    await remove('FOO888');
    expect(store.list(), unorderedEquals(['auto/FOO888/dnd-2', 'legacy']));
  });
  testWidgets('M1–M2 手机演练 双人入团、续玩、先攻、移动、攻击与结束遭遇', (t) async {
    final repo = await newMemoryRepo();
    for (final name in ['凯恩', '威廉']) {
      final c = generateOneDnd5e(
        forcedRaceId: 'human',
        forcedClassId: 'rogue',
        level: 5,
        rng: () => 0.4,
      );
      c.raw['id'] = 'pc-$name';
      c.raw['characterName'] = name;
      expect(await repo.save(c), true);
    }
    await pumpApp(t, repo: repo);
    Future<void> click(String key, {bool label = false}) async {
      final f = label ? find.text(key) : find.byKey(Key(key));
      expect(f, findsOneWidget, reason: key);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await click('fab_room');
    if (!RoomModule.enabled) {
      expect(find.byKey(const Key('rule_pick_dnd5e')), findsOneWidget);
      expect(find.byKey(const Key('dnd.practice')), findsNothing);
      return;
    }
    await click('rule_pick_dnd5e');
    await click('dnd.practice');
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(380, 780);
    await t.pumpAndSettle();
    for (final id in ['a', 'b']) {
      await click('view.$id');
      await click('dnd.bind');
      await click(id == 'a' ? '凯恩' : '威廉', label: true);
    }
    await click('view.host');
    for (final id in ['a', 'b']) {
      await click('review.$id');
      await click('dnd.approve');
    }
    for (final id in ['a', 'b']) {
      await click('view.$id');
      await click('dnd.ready');
    }
    await click('view.host');
    await click('dnd.start');
    for (final size in [
      const Size(720, 560),
      const Size(1024, 600),
      const Size(1280, 800),
      const Size(1524, 1080),
    ]) {
      t.view.physicalSize = size;
      await t.pumpAndSettle();
      final grid = find.byKey(const Key('dnd.board'));
      expect(grid, findsOneWidget);
      expect(
        find.descendant(of: grid, matching: find.byType(Scrollable)),
        findsNothing,
      );
      expect(find.byKey(const Key('dnd.scene')).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('dnd.check')).hitTestable(), findsOneWidget);
      expect(
        find.byKey(const Key('battle.start')).hitTestable(),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    }
    await click('dnd.tile.team');
    expect(find.byKey(const Key('dnd.board')), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await click('dnd.tile.log');
    expect(find.byType(TextField), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    for (final size in [
      const Size(800, 1280),
      const Size(844, 390),
      const Size(380, 780),
    ]) {
      t.view.physicalSize = size;
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dnd.board')), findsNothing);
      await click('dnd.tile.battle');
      expect(find.text('行动与待办'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    await click('dnd.check');
    await t.enterText(find.byKey(const Key('dnd.dc')), '15');
    await click('dnd.roll');
    await click('view.a');
    await click('掷 D20', label: true);
    await click('view.host');
    await click('暂停', label: true);
    await click('继续探索', label: true);
    await click('dnd.tab.2');
    t.view.physicalSize = const Size(780, 360);
    await t.pumpAndSettle();
    await click('dnd.tab.1');
    t.view.viewInsets = const FakeViewPadding(bottom: 230);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    t.view.resetViewInsets();
    t.view.physicalSize = const Size(380, 780);
    await t.pumpAndSettle();
    await click('dnd.tab.0');
    await click('dnd.check');
    await click('dnd.roll');
    await t.pageBack();
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(520, 2000);
    await t.pumpAndSettle();
    await click('续玩', label: true);
    await click('view.a');
    await click('掷 D20', label: true);
    expect(find.text('待答检定'), findsNothing);
    await click('view.host');
    t.view.physicalSize = const Size(380, 780);
    await t.pumpAndSettle();
    await click('battle.npc');
    await click('battle.submit');
    await click('battle.start');
    final initiatives = find.byWidgetPredicate(
      (w) => w is TextFormField && w.key.toString().contains('field.init.'),
    );
    expect(initiatives, findsNWidgets(3));
    for (int i = 0; i < 3; i++) {
      await t.enterText(initiatives.at(i), '${18 - i}');
    }
    await click('battle.submit');
    expect(find.text('先攻顺序'), findsOneWidget);
    await click('view.b');
    expect(find.byKey(const Key('battle.attack')), findsNothing);
    await click('view.a');
    t.view.physicalSize = const Size(1024, 600);
    await t.pumpAndSettle();
    expect(
      find.byKey(const Key('battle.attack')).hitTestable(),
      findsOneWidget,
    );
    expect(find.byKey(const Key('battle.next')).hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('battle.walk')).hitTestable(), findsOneWidget);
    t.view.physicalSize = const Size(380, 780);
    await t.pumpAndSettle();
    await click('battle.walk');
    await click('battle.submit');
    await click('battle.attack');
    await click('battle.submit');
    await click('view.host');
    if (find.byKey(const Key('battle.apply')).evaluate().isNotEmpty) {
      await click('battle.apply');
    }
    await click('battle.next');
    await click('view.b');
    expect(find.byKey(const Key('battle.attack')), findsOneWidget);
    await click('view.host');
    await click('battle.finish');
    await click('确认', label: true);
    expect(find.byKey(const Key('battle.start')), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });
  testWidgets('M3 本机双席从法术书施法、目标豁免、主持人预览并结算', (t) async {
    final repo = await newMemoryRepo();
    for (final name in ['凯恩', '威廉']) {
      final c = generateOneDnd5e(
        forcedRaceId: 'human',
        forcedClassId: name == '凯恩' ? 'sorcerer' : 'fighter',
        level: 5,
        rng: () => 0.4,
      );
      if (name == '凯恩') {
        asMap(c.raw['dnd5e'])['spells'] = [
          'fireball',
          'shield',
          'magic_missile',
          'sleep',
          'invisibility',
          'misty_step',
        ];
      }
      c.raw['id'] = 'pc-$name';
      c.raw['characterName'] = name;
      expect(await repo.save(c), true);
    }
    await pumpApp(t, repo: repo);
    Future<void> click(String key, {bool label = false}) async {
      final f = label ? find.text(key) : find.byKey(Key(key));
      expect(f, findsOneWidget, reason: key);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await click('fab_room');
    if (!RoomModule.enabled) {
      expect(find.byKey(const Key('rule_pick_dnd5e')), findsOneWidget);
      expect(find.byKey(const Key('dnd.practice')), findsNothing);
      return;
    }
    await click('rule_pick_dnd5e');
    await click('dnd.practice');
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(380, 780);
    await t.pumpAndSettle();
    for (final id in ['a', 'b']) {
      await click('view.$id');
      await click('dnd.bind');
      await click(id == 'a' ? '凯恩' : '威廉', label: true);
    }
    await click('view.host');
    for (final id in ['a', 'b']) {
      await click('review.$id');
      await click('dnd.approve');
    }
    for (final id in ['a', 'b']) {
      await click('view.$id');
      await click('dnd.ready');
    }
    await click('view.host');
    await click('dnd.start');
    await click('view.a');
    await click('battle.magic');
    await click('法术书', label: true);
    await click('3环 · 火球术', label: true);
    await click('法术位 3 环 · 余 2', label: true);
    final target = find.widgetWithText(FilterChip, '威廉');
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
    await click('battle.cast');
    await click('view.b');
    await click('威廉 · 敏捷豁免', label: true);
    await click('view.host');
    await click('逐人预览', label: true);
    await click('确认应用全部伤害', label: true);
    expect(find.byKey(const Key('battle.rest')), findsOneWidget);
    await click('battle.rest');
    await click('短休', label: true);
    final hero = find.widgetWithText(FilterChip, '凯恩');
    await t.ensureVisible(hero);
    await t.pumpAndSettle();
    await t.tap(hero);
    await t.pumpAndSettle();
    await click('已核对至少 1 小时且未被打断', label: true);
    await click('开始休息', label: true);
    await click('完成休息并结算', label: true);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });
}
