// ============================================================
// v25113_ui_test.dart — 2.51.13 三项需求的 UI 回归
//   需求 1：工具栏可收起为窄条、再点展开（GpToolbar.collapsible）
//   需求 3：玩家带奖励 / 惩罚骰投骰前弹确认；可取消；可清空
//   需求 3：玩家场景检定栏不再有奖惩骰步进器
// ============================================================

import 'package:dice_realm/ui/room/widgets/gp_dice_bar.dart'
    show GpDiceBar, GpDiceBarKeys;
import 'package:dice_realm/ui/room/widgets/gp_scene_check_pl.dart'
    show GpSceneCheckPl, GpSceneCheckPlKeys;
import 'package:dice_realm/ui/room/widgets/gp_toolbar.dart'
    show GpToolbar, GpToolbarKeys;
import 'package:dice_realm/ui/room/widgets/ra_mod_confirm.dart'
    show RaModConfirmKeys;
import 'package:dice_realm/domain/js_compat.dart' show asMap, jsStr;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart';

Future<RoomUiFixture> _boot(WidgetTester tester) async {
  final RoomUiFixture f = RoomUiFixture();
  await f.boot(inGame: true);
  useRoomScreen(tester, 900, 900);
  return f;
}

/// 滚动宿主（骰子条 / 场景检定用）。
Widget _scrollHost(RoomUiFixture f, String seat, Widget body) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    builder: (BuildContext _, Widget? child) =>
        f.scoped(seat, child: child ?? const SizedBox.shrink()),
    home: Scaffold(body: SingleChildScrollView(child: body)),
  );
}

/// 定高宿主（工具栏用：Column + Flexible 需要有限高度）。
Widget _boundedHost(RoomUiFixture f, String seat, Widget body) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    builder: (BuildContext _, Widget? child) =>
        f.scoped(seat, child: child ?? const SizedBox.shrink()),
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(height: 200, child: body),
      ),
    ),
  );
}

/// 取最后一条「骰点事件」的**载荷**（sentLog 里 EVT dice 的 p）。
/// 注意：reduce 后的 state.dice 不保留 detail，故这里改读事件载荷本身。
Map<String, Object?> _lastDice(RoomUiFixture f) {
  for (var i = f.kpSession.sentLog.length - 1; i >= 0; i--) {
    final Map<String, Object?> env = asMap(f.kpSession.sentLog[i]);
    final Map<String, Object?> msg = asMap(env['msg']);
    if (jsStr(msg['k']) == 'evt' && jsStr(msg['t']) == 'dice') {
      return asMap(msg['p']);
    }
  }
  fail('sentLog 里没有找到 EVT dice');
}

void main() {
  group('需求 1 · 工具栏收起 / 展开', () {
    testWidgets('收起隐藏 quickRow，再点手柄展开', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(
        _boundedHost(f, 'p1', const GpToolbar(collapsible: true)),
      );
      await tester.pump();

      // 展开态：手柄在、内容在
      expect(find.byKey(GpToolbarKeys.toggle), findsOneWidget);
      expect(find.byKey(GpToolbarKeys.quickRow), findsOneWidget);

      // 点手柄 → 收起：quickRow 消失，手柄仍在（窄条）
      await tester.tap(find.byKey(GpToolbarKeys.toggle));
      await tester.pump();
      expect(
        find.byKey(GpToolbarKeys.quickRow),
        findsNothing,
        reason: '收起后应只剩窄工具条',
      );
      expect(find.byKey(GpToolbarKeys.toggle), findsOneWidget);

      // 再点 → 展开
      await tester.tap(find.byKey(GpToolbarKeys.toggle));
      await tester.pump();
      expect(find.byKey(GpToolbarKeys.quickRow), findsOneWidget);
    });

    testWidgets('不可收起档（平板横屏）不渲染手柄，且 quickRow 始终在', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(_boundedHost(f, 'p1', const GpToolbar()));
      await tester.pump();
      expect(find.byKey(GpToolbarKeys.toggle), findsNothing);
      expect(find.byKey(GpToolbarKeys.quickRow), findsOneWidget);
    });
  });

  group('需求 3 · 玩家带奖惩骰投骰前确认', () {
    testWidgets('有奖励骰 → 弹确认；取消则不发送、奖惩骰保留', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(_scrollHost(f, 'p1', const GpDiceBar()));
      await tester.pump();

      await tester.tap(find.byKey(GpDiceBarKeys.bonus));
      await tester.pump();
      await tester.tap(find.byKey(GpDiceBarKeys.bonus));
      await tester.pump();
      expect(f.localOf('p1').bonus, 2);

      f.clearSent();
      await tester.tap(find.byKey(GpDiceBarKeys.expr('1D100')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.byKey(RaModConfirmKeys.cancel),
        findsOneWidget,
        reason: '带奖励骰投骰应弹确认',
      );

      await tester.tap(find.byKey(RaModConfirmKeys.cancel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(f.lastSent(op: 'dice'), isNull, reason: '取消后不应发出 dice');
      expect(f.localOf('p1').bonus, 2, reason: '取消保留已选奖励骰');
    });

    testWidgets('「清空奖惩骰并取消」→ 归零且不发送', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(_scrollHost(f, 'p1', const GpDiceBar()));
      await tester.pump();

      await tester.tap(find.byKey(GpDiceBarKeys.penalty));
      await tester.pump();
      expect(f.localOf('p1').penalty, 1);

      f.clearSent();
      await tester.tap(find.byKey(GpDiceBarKeys.expr('1D100')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byKey(RaModConfirmKeys.clear));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(f.lastSent(op: 'dice'), isNull);
      expect(f.localOf('p1').penalty, 0, reason: '清空后惩罚骰应归零');
      expect(f.localOf('p1').bonus, 0);
    });

    testWidgets('无奖惩骰 → 直接投骰不弹确认', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(_scrollHost(f, 'p1', const GpDiceBar()));
      await tester.pump();

      f.clearSent();
      await tester.tap(find.byKey(GpDiceBarKeys.expr('1D100')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byKey(RaModConfirmKeys.cancel), findsNothing);
      expect(f.lastSent(op: 'dice'), isNotNull);
    });

    testWidgets('弹窗标题横排（窄屏竖屏不再被挤成竖排单字）', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      // 模拟手机竖屏窄宽（真机曾在此复现「标题竖排」）
      useRoomScreen(tester, 360, 640);
      await tester.pumpWidget(_scrollHost(f, 'p1', const GpDiceBar()));
      await tester.pump();

      await tester.tap(find.byKey(GpDiceBarKeys.bonus));
      await tester.pump();
      await tester.tap(find.byKey(GpDiceBarKeys.expr('1D100')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final Finder titleFinder = find.text('奖励 / 惩罚骰确认');
      expect(titleFinder, findsOneWidget);
      final Size titleSize = tester.getSize(titleFinder);
      expect(
        titleSize.width,
        greaterThan(titleSize.height * 3),
        reason: '标题应为横向一行；竖排时高度会远大于宽度',
      );

      // 三个动作按钮改到正文列式铺满：宽度接近整屏，而非挤在头部一行
      final Size contSize = tester.getSize(find.byKey(RaModConfirmKeys.cont));
      expect(contSize.width, greaterThan(200), reason: '按钮应在正文铺满整行');
    });
  });

  group('需求 3 · 场景检定栏移除奖惩骰', () {
    testWidgets('不再渲染 bonus / penalty 步进器', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(_scrollHost(f, 'p1', const GpSceneCheckPl()));
      await tester.pump();

      expect(find.byKey(GpSceneCheckPlKeys.root), findsOneWidget);
      expect(
        find.byKey(GpSceneCheckPlKeys.bonus),
        findsNothing,
        reason: '场景检定栏不应再有奖励骰步进器',
      );
      expect(
        find.byKey(GpSceneCheckPlKeys.penalty),
        findsNothing,
        reason: '场景检定栏不应再有惩罚骰步进器',
      );
    });
  });

  group('需求 3 补充 · 非 D100 奖惩骰取优 / 劣（v2.51.13 规则澄清）', () {
    testWidgets('奖励骰掷 1D6 → (1+N) 次取最高，明细标奖励', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(_scrollHost(f, 'p1', const GpDiceBar()));
      await tester.pump();

      // 设 1 个奖励骰（点 = +1）
      await tester.tap(find.byKey(GpDiceBarKeys.bonus));
      await tester.pump();
      expect(f.localOf('p1').bonus, 1);

      // 自定义骰式 1D6
      await tester.enterText(find.byKey(GpDiceBarKeys.customExpr), '1D6');
      await tester.pump();
      f.clearSent();
      await tester.tap(find.byKey(GpDiceBarKeys.rollCustom));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // 带奖惩骰 → 先弹确认，点「继续投骰」
      expect(find.byKey(RaModConfirmKeys.cont), findsOneWidget);
      await tester.tap(find.byKey(RaModConfirmKeys.cont));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final Map<String, Object?> entry = _lastDice(f);
      expect(
        jsStr(entry['detail']).startsWith('奖励骰 2 次取最高'),
        isTrue,
        reason: '$entry',
      );
      final int total = entry['total']! as int;
      expect(total >= 1 && total <= 6, isTrue, reason: '1D6 结果越界：$total');
    });

    testWidgets('惩罚骰掷 1D6 → (1+N) 次取最低，明细标惩罚', (WidgetTester tester) async {
      final RoomUiFixture f = await _boot(tester);
      await tester.pumpWidget(_scrollHost(f, 'p1', const GpDiceBar()));
      await tester.pump();

      await tester.tap(find.byKey(GpDiceBarKeys.penalty));
      await tester.pump();
      expect(f.localOf('p1').penalty, 1);

      await tester.enterText(find.byKey(GpDiceBarKeys.customExpr), '1D6');
      await tester.pump();
      f.clearSent();
      await tester.tap(find.byKey(GpDiceBarKeys.rollCustom));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byKey(RaModConfirmKeys.cont), findsOneWidget);
      await tester.tap(find.byKey(RaModConfirmKeys.cont));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final Map<String, Object?> entry = _lastDice(f);
      expect(
        jsStr(entry['detail']).startsWith('惩罚骰 2 次取最低'),
        isTrue,
        reason: 'detail=${entry['detail']}',
      );
      final int total = entry['total']! as int;
      expect(total >= 1 && total <= 6, isTrue, reason: '1D6 结果越界：$total');
    });
  });
}
