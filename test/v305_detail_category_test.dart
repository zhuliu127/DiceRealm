// ============================================================
// v305_detail_category_test.dart — 3.0.5 分类筛选
//
// 需求：① 角色档案页可按规则（COC 7th / DND 5E）筛选角色卡；
//       ② 角色卡详情与修改角色卡按分类标签只显示对应内容。
// ============================================================

import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/ui/roster_page.dart';
import 'package:dice_realm/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

void main() {
  group('3.0.5 · 角色档案规则筛选', () {
    testWidgets('可选 COC 7th / DND 5E，筛掉另一规则并可切回全部', (tester) async {
      final repo = await newMemoryRepo();
      final coc = validCard(id: 'coc1', name: 'CoC 调查员');
      await repo.save(coc);
      final dnd = generateOneDnd5e(level: 1, forcedClassId: 'wizard');
      dnd.raw['characterName'] = 'DND 法师';
      await repo.save(dnd);

      await pumpApp(
        tester,
        repo: repo,
        home: const RosterPage(scope: RosterScope.saved),
      );
      expect(find.text('CoC 调查员'), findsOneWidget);
      expect(find.text('DND 法师'), findsOneWidget);

      await tapKey(tester, 'roster_rule_filter_dnd5e');
      expect(find.text('DND 法师'), findsOneWidget);
      expect(find.text('CoC 调查员'), findsNothing);

      await tapKey(tester, 'roster_rule_filter_coc7');
      expect(find.text('CoC 调查员'), findsOneWidget);
      expect(find.text('DND 法师'), findsNothing);

      await tapKey(tester, 'roster_rule_filter_all');
      expect(find.text('CoC 调查员'), findsOneWidget);
      expect(find.text('DND 法师'), findsOneWidget);
    });
  });

  group('3.0.5 · 角色卡详情分类标签', () {
    testWidgets('只读详情：默认全部；点分类只显示该类的段落', (tester) async {
      await pumpCardDetail(tester);
      expect(find.text('状态'), findsOneWidget);
      expect(find.text('属性'), findsOneWidget);
      expect(find.text('派生'), findsOneWidget);

      await tapKey(tester, 'detail_cat_overview');
      expect(find.text('概要'), findsOneWidget);
      expect(find.text('状态'), findsNothing);
      expect(find.text('属性'), findsNothing);

      await tapKey(tester, 'detail_cat_stats');
      expect(find.text('状态'), findsOneWidget);
      expect(find.text('属性'), findsOneWidget);
      expect(find.text('派生'), findsOneWidget);
      expect(find.text('概要'), findsNothing);

      await tapKey(tester, 'detail_cat_all');
      expect(find.text('概要'), findsOneWidget);
      expect(find.text('状态'), findsOneWidget);
    });

    testWidgets('编辑态：点分类标签只保留对应编辑区（不必滚到页底找背景）', (tester) async {
      await pumpCardDetail(tester);
      await tapKey(tester, 'btn_edit');
      expect(find.byKey(const Key('edit_field_name')), findsOneWidget);
      expect(find.byKey(const Key('bg_field_ideology')), findsOneWidget);

      await tapKey(tester, 'detail_cat_background');
      expect(find.byKey(const Key('bg_field_ideology')), findsOneWidget);
      expect(find.byKey(const Key('edit_field_name')), findsNothing);

      await tapKey(tester, 'detail_cat_basic');
      expect(find.byKey(const Key('edit_field_name')), findsOneWidget);
      expect(find.byKey(const Key('bg_field_ideology')), findsNothing);
      await tapKey(tester, 'btn_cancel_edit');
    });

    testWidgets('DND 5e 只读详情：分类标出六维属性/施法/特性等 DND 专属段', (tester) async {
      final dnd = generateOneDnd5e(level: 1, forcedClassId: 'wizard');
      dnd.raw['characterName'] = 'DND 分类测试';
      await pumpCardDetail(tester, card: dnd);
      expect(find.widgetWithText(SectionCard, '六维属性与豁免'), findsOneWidget);
      expect(find.widgetWithText(SectionCard, '18 项技能'), findsOneWidget);

      await tapKey(tester, 'detail_cat_attrs');
      expect(find.widgetWithText(SectionCard, '六维属性与豁免'), findsOneWidget);
      expect(find.widgetWithText(SectionCard, '18 项技能'), findsNothing);
      expect(find.widgetWithText(SectionCard, '战斗与状态'), findsNothing);

      await tapKey(tester, 'detail_cat_features');
      expect(find.widgetWithText(SectionCard, '种族、职业与背景特性'), findsOneWidget);
    });
  });
}
