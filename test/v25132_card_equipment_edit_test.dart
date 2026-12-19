// ============================================================
// v25132_card_equipment_edit_test.dart — 已保存角色卡可编辑「战斗装备 / 随身物品」
//
// 背景：用户反馈「修改已保存的角色卡，没有战斗装备的选项，不能修改武器、护甲等装备」。
// 修复：在卡详情页
//   · 只读态新增「战斗装备」（武器/防具/载具）与「随身物品」分区；
//   · 编辑态内嵌车卡用的 StepCombat / StepGear（embedded: true，Column 形式，
//     与外层 ListView 不嵌套滚动），可直接增删武器、防具、载具、物品。
// ============================================================

import 'package:dice_realm/domain/character.dart'
    show Character, uidDeterministic;
import 'package:dice_realm/domain/js_compat.dart'
    show JsClock, JsRng, nowClock, nowRng, setClock, setRng;
import 'package:dice_realm/domain/preset_gen.dart' as preset;
import 'package:dice_realm/ui/card_detail_page.dart' show CardDetailPage;
import 'package:dice_realm/ui/create/steps/step_combat.dart' show StepCombat;
import 'package:dice_realm/ui/create/steps/step_gear.dart' show StepGear;
import 'package:dice_realm/ui/widgets.dart' show SectionCard;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart' show newMemoryRepo, pumpApp, tapKey;
import 'support/oracle.dart' show Lcg, oracleNowMs;

Character _makeCard() {
  final JsRng savedRng = nowRng;
  final JsClock savedClock = nowClock;
  final bool savedUid = uidDeterministic;
  setRng(Lcg(77132).call);
  setClock(() => oracleNowMs);
  uidDeterministic = true;
  final Character c = preset.generateOne()!;
  c.raw['characterName'] = '装备编辑测试卡';
  setRng(savedRng);
  setClock(savedClock);
  uidDeterministic = savedUid;
  return c;
}

void _seed(Character c) {
  c.raw['weapons'] = <Object?>[
    <String, Object?>{
      'name': '测试长刀',
      'skill': '刀剑',
      'category': '自定义',
      'damage': '1D8',
      'range': '',
      'pierce': '√',
      'perRound': '',
      'ammo': '',
      'malfunction': '',
      'note': '',
      'qty': 1,
    },
  ];
  c.raw['armors'] = <Object?>[
    <String, Object?>{
      'name': '皮夹克',
      'armor': 1,
      'cover': '身体',
      'movPenalty': '—',
    },
  ];
  c.raw['vehicles'] = <Object?>[];
  c.raw['items'] = <Object?>[
    <String, Object?>{'name': '手电筒', 'quantity': 1, 'description': ''},
  ];
}

void main() {
  testWidgets('只读详情页显示「战斗装备」与「随身物品」分区及已装备内容', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = _makeCard();
    _seed(c);
    final repo = await newMemoryRepo();
    await repo.save(c);
    await pumpApp(
      tester,
      repo: repo,
      home: CardDetailPage(cardId: c.id),
    );

    expect(find.widgetWithText(SectionCard, '战斗装备'), findsOneWidget);
    expect(find.widgetWithText(SectionCard, '随身物品'), findsOneWidget);
    expect(find.text('测试长刀'), findsOneWidget);
    expect(find.text('皮夹克'), findsOneWidget);
    expect(find.text('手电筒'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('编辑态内嵌武器 / 防具 / 载具 / 物品编辑器', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = _makeCard();
    _seed(c);
    final repo = await newMemoryRepo();
    await repo.save(c);
    await pumpApp(
      tester,
      repo: repo,
      home: CardDetailPage(cardId: c.id),
    );

    await tapKey(tester, 'btn_edit');
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('防具 / 护甲'),
      600,
      scrollable: scrollable,
    );
    expect(find.byType(StepCombat), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('物品清单'),
      600,
      scrollable: scrollable,
    );
    expect(find.byType(StepGear), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('内嵌 StepGear：点「添加物品」真的往卡里加一条', (WidgetTester tester) async {
    final c = _makeCard();
    _seed(c);
    final before = (c.raw['items'] as List).length;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: <Widget>[
              StepGear(draft: c, onChanged: () {}, embedded: true),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('物品清单'), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_add_item')));
    await tester.pumpAndSettle();
    expect((c.raw['items'] as List).length, before + 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('内嵌 StepCombat：点防具删除按钮真的从卡里移除', (WidgetTester tester) async {
    final c = _makeCard();
    _seed(c);
    expect((c.raw['armors'] as List).length, 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: <Widget>[
              StepCombat(draft: c, onChanged: () {}, embedded: true),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('防具 / 护甲'), findsOneWidget);
    await tester.tap(find.byKey(const Key('armor_remove_0')));
    await tester.pumpAndSettle();
    expect((c.raw['armors'] as List).length, 0);
    expect(tester.takeException(), isNull);
  });
}
