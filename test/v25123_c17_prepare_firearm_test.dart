// ============================================================
// test/v25123_c17_prepare_firearm_test.dart
// C-17：PC 无「准备枪械（先攻 DEX+50）」动作。
//
// 规则依据（CoC7）：「若角色在本轮已准备好枪械（瞄准/待发），
//   计算先攻时 DEX +50」。
//
// 覆盖：
//   ① domain：initiativeOrder 对 readyFirearm=true 的单位按 DEX+50 排先攻；
//   ② UI→载荷：战斗准备弹层勾选「准备枪械」的玩家，combat.start 的
//      actors 里该 PC 带 preparedFirearm=true（domain 据此 +50）。
// ============================================================

import 'package:dice_realm/domain/js_compat.dart' show asList, asMap, jsStr;
import 'package:dice_realm/domain/room_rules.dart' show CocRules;
import 'package:dice_realm/domain/room_types.dart' show kHostSeat;
import 'package:dice_realm/ui/room/room_keys.dart' show RoomKeys;
import 'package:dice_realm/ui/room/sheets/sheet_combat.dart'
    show CombatSheet, CombatSheetKeys;
import 'package:dice_realm/ui/room/widgets/room_panel_kit.dart' show RoomTap;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart' show RoomUiFixture, useRoomScreen;

Future<RoomUiFixture> _boot(WidgetTester tester,
    {double w = 900, double h = 1600}) async {
  final f = RoomUiFixture();
  await f.boot(inGame: true);
  useRoomScreen(tester, w, h);
  return f;
}

Widget _hostApp(RoomUiFixture f, Widget body, {String seat = kHostSeat}) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    builder: (BuildContext _, Widget? child) =>
        f.scoped(seat, child: child ?? const SizedBox.shrink()),
    home: Scaffold(body: SingleChildScrollView(child: body)),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

void _addMonster(RoomUiFixture f, {String id = 'la1', String name = '哥布林'}) {
  f.localOf(kHostSeat).pendingActors.add(<String, Object?>{
    'id': id,
    'name': name,
    'kind': 'monster',
    'hp': 10,
    'hpMax': 10,
    'dex': 50,
    'actionsPerRound': 1,
  });
}

void main() {
  group('C-17 ① domain：readyFirearm → DEX+50 先攻', () {
    test('readyFirearm=true 的 DEX50 排到 DEX80 之前', () {
      const r = CocRules();
      final out = r.initiativeOrder(<Object?>[
        <String, Object?>{
          'id': 'a',
          'name': 'A',
          'dex': 50,
          'readyFirearm': true,
          'actionsPerRound': 1,
        },
        <String, Object?>{
          'id': 'b',
          'name': 'B',
          'dex': 80,
          'readyFirearm': false,
          'actionsPerRound': 1,
        },
      ]);
      final order = asList(out['order']);
      expect(order.length, 2);
      expect(jsStr(asMap(order.first)['id']), 'a',
          reason: 'A 准备枪械：effDex=100 > B 的 80，应先行动');
      expect(asMap(order.first)['effDex'], 100);
    });

    test('useReadyFirearm=false 时不加 50', () {
      const r = CocRules();
      final out = r.initiativeOrder(
        <Object?>[
          <String, Object?>{
            'id': 'a',
            'name': 'A',
            'dex': 50,
            'readyFirearm': true,
            'actionsPerRound': 1,
          },
          <String, Object?>{
            'id': 'b',
            'name': 'B',
            'dex': 80,
            'readyFirearm': false,
            'actionsPerRound': 1,
          },
        ],
        <String, Object?>{'useReadyFirearm': false},
      );
      final order = asList(out['order']);
      expect(jsStr(asMap(order.first)['id']), 'b',
          reason: '关闭加成后按原始 DEX，B(80) 先于 A(50)');
    });
  });

  group('C-17 ② UI：准备枪械开关随 combat.start 载荷下发', () {
    testWidgets('勾选「准备枪械」的 PC，actors 里 preparedFirearm=true',
        (WidgetTester tester) async {
      final f = await _boot(tester);
      _addMonster(f);
      await tester.pumpWidget(_hostApp(f, const CombatSheet()));
      await tester.pump();

      final seat = f.playerSeats.first;
      final prepared = find.byKey(CombatSheetKeys.pcPrepared(seat));
      expect(prepared, findsOneWidget, reason: '准备枪械开关应渲染');

      // 默认未准备（icon = gps_not_fixed）。
      expect(tester.widget<RoomTap>(prepared).icon, Icons.gps_not_fixed);

      await _tap(tester, prepared);
      expect(tester.widget<RoomTap>(prepared).icon, Icons.gps_fixed,
          reason: '点按后应变为「已准备」');

      // 勾选一只怪以满足门禁，再部署。
      await _tap(tester, find.byKey(CombatSheetKeys.monsterToggle('la1')));
      await _tap(tester, find.byKey(RoomKeys.action('combat.start')));

      final sent = f.lastSent(action: 'combat.start');
      expect(sent, isNotNull, reason: '必须发出 combat.start');
      final actors = asList(asMap(sent!['p'])['actors']);
      Map<String, Object?>? pc;
      for (final a in actors) {
        final m = asMap(a);
        if (jsStr(m['kind']) == 'pc' && jsStr(m['seat']) == seat) pc = m;
      }
      expect(pc, isNotNull, reason: '载荷里应有该 PC 记录');
      expect(pc!['preparedFirearm'], true,
          reason: '准备枪械应随 PC 记录下发（domain 据此 +50）');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
