import 'package:dice_realm/domain/ai_caps.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_rules.dart';
import 'package:dice_realm/domain/rule_registry.dart';
import 'package:dice_realm/net/ai_create.dart';
import 'package:dice_realm/repo/settings_repo.dart';
import 'package:dice_realm/ui/ai_create_page.dart';
import 'package:dice_realm/ui/card_detail_page.dart';
import 'package:dice_realm/ui/create/create_flow_page.dart';
import 'package:dice_realm/ui/create/dnd5e/step_dnd5e_basics.dart';
import 'package:dice_realm/ui/create/rule_pick_page.dart';
import 'package:dice_realm/ui/home_page.dart';
import 'package:dice_realm/ui/random_create_page.dart';
import 'package:dice_realm/ui/roster_page.dart';
import 'package:dice_realm/ui/widgets.dart' show SectionCard;
import 'package:flutter/material.dart';
import 'package:dice_realm/domain/room_rule_module.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

Future<SettingsRepo> _configuredSettings() async {
  final s = await newMemorySettings();
  s
    ..aiBase = 'https://api.example.com/v1'
    ..aiModel = 'm'
    ..aiKey = 'sk-abcdefghijklmnop';
  await s.save();
  return s;
}

void main() {
  group('D&D 5e 入口解锁校验', () {
    testWidgets('AI车卡 / 一键出卡 / 按流程车卡 已解锁 DND5E；房间遵循独立测试开关', (tester) async {
      await pumpApp(tester, settings: await _configuredSettings());

      // 1) 房间入口与车卡入口分别控制
      await tapKey(tester, 'fab_room');
      expect(find.byType(RulePickPage), findsOneWidget);
      final InkWell roomDnd = tester.widget<InkWell>(
        find.descendant(
          of: find.byKey(const Key('rule_pick_dnd5e')),
          matching: find.byType(InkWell),
        ),
      );
      expect(roomDnd.onTap, RoomModule.enabled ? isNotNull : isNull);

      // 回首页 → 一键出卡
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapKey(tester, 'entry_random');
      await tapKey(tester, 'rule_pick_dnd5e');
      expect(find.byType(RandomCreatePage), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('random_rule_current'))).data,
        contains('DND 5E'),
      );

      // 回首页 → AI车卡
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapKey(tester, 'fab_ai_create');
      await tapKey(tester, 'rule_pick_dnd5e');
      expect(find.byType(AiCreatePage), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('ai_rule_current'))).data,
        contains('DND 5E'),
      );

      // 回首页 → 按流程车卡
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapKey(tester, 'fab_new_card');
      await tapKey(tester, 'rule_pick_dnd5e');
      expect(find.byType(CreateFlowPage), findsOneWidget);
      expect(find.byType(StepDnd5eBasics), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('step_progress'))).data,
        '1 / 8',
      );
    });
  });

  group('D&D 5e 一键出卡与 AI 车卡端到端', () {
    testWidgets('一键出卡（DND5E）：出 5 张 DND 卡、支持重掷、「就用这张」落库并显示在名册与详情', (
      tester,
    ) async {
      final repo = await pumpApp(tester);
      await tapKey(tester, 'entry_random');
      await tapKey(tester, 'rule_pick_dnd5e');

      expect(find.byType(RandomCreatePage), findsOneWidget);
      expect(find.byKey(const Key('summary_rule_badge')), findsNWidgets(5));
      expect(find.text('DND 5E'), findsNWidgets(5));

      await tapKey(tester, 'random_reroll');
      expect(
        tester.widget<Text>(find.byKey(const Key('random_batch_label'))).data,
        contains('第 2 批'),
      );

      await scrollTo(tester, 'result_use_this_0');
      await tapKey(tester, 'result_use_this_0');

      expect(repo.alive.length, 1);
      final saved = repo.alive.single;
      expect(saved.ruleSystemId, 'dnd5e');
      expect(find.byType(HomePage), findsOneWidget);

      // 打开名册与详情页
      await tapKey(tester, 'home_roster_entry');
      expect(find.byType(RosterPage), findsOneWidget);
      expect(find.byKey(Key('card_rule_badge_${saved.id}')), findsOneWidget);
      await tapKey(tester, 'roster_card_${saved.id}');
      expect(find.byType(CardDetailPage), findsOneWidget);
      expect(find.widgetWithText(SectionCard, '六维属性与豁免'), findsOneWidget);

      // 进入编辑态并保存：不应触发 CoC 的 SAN=0 撕卡弹窗或年龄 15-90 拦阻
      await tapKey(tester, 'btn_edit');
      await tapKey(tester, 'btn_save');
      expect(find.text('确认撕卡'), findsNothing);
      expect(repo.alive.length, 1);
    });

    testWidgets('AI 车卡（DND5E）：传参 ruleSystemId=dnd5e 并落库', (tester) async {
      final repo = await pumpApp(tester, settings: await _configuredSettings());
      String? capturedRule;
      final dndCard = generateOneDnd5e()..raw['characterName'] = '艾琳·微风';

      final ctx = tester.element(find.byType(HomePage));
      Navigator.of(ctx).push(
        MaterialPageRoute<void>(
          builder: (_) => AiCreatePage(
            initialRuleId: RuleRegistry.dnd5e.id,
            generate: (req, onStage) async {
              capturedRule = req.ruleSystemId;
              return AiCreateResult(
                character: dndCard,
                profile: const <String, Object?>{},
                raw: const <String, Object?>{},
                caps: const AiCaps(),
                attrScaled: false,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('ai_desc')), '一个热爱冒险的高等精灵法师');
      await tapKey(tester, 'ai_generate');
      expect(capturedRule, 'dnd5e');
      expect(find.byKey(const Key('ai_result_card')), findsOneWidget);

      await scrollTo(tester, 'result_use_this');
      await tapKey(tester, 'result_use_this');
      expect(repo.alive.length, 1);
      expect(repo.alive.single.ruleSystemId, 'dnd5e');
      expect(repo.alive.single.characterName, '艾琳·微风');
    });
  });

  group('D&D 5e 按流程车卡 8 步向导完整走通', () {
    testWidgets('从基础资料一路选种族/职业/属性/背景/装备并保存到仓库', (tester) async {
      final repo = await pumpApp(tester);
      await tapKey(tester, 'fab_new_card');
      await tapKey(tester, 'rule_pick_dnd5e');

      // 第 1 步：基本资料
      await tester.enterText(find.byKey(const Key('dnd_field_name')), '索林·铁锤');
      await tester.enterText(find.byKey(const Key('dnd_field_player')), '测试玩家');
      await tapKey(tester, 'btn_next');

      // 第 2 步：选择种族（矮人 -> 山丘矮人）
      await scrollTo(tester, 'dnd_race_dwarf');
      await tapKey(tester, 'dnd_race_dwarf');
      await tapKey(tester, 'btn_next');

      // 第 3 步：选择职业（战士 + 选 2 项技能）
      await scrollTo(tester, 'dnd_class_fighter');
      await tapKey(tester, 'dnd_class_fighter');
      await scrollTo(tester, 'dnd_cls_skill_athletics');
      await tapKey(tester, 'dnd_cls_skill_athletics');
      await scrollTo(tester, 'dnd_cls_skill_perception');
      await tapKey(tester, 'dnd_cls_skill_perception');
      await tapKey(tester, 'btn_next');

      // 第 4 步：属性分配（默认标准数列，直接推荐分配并下一步）
      await tapKey(tester, 'dnd_attr_recommend');
      await tapKey(tester, 'btn_next');

      // 第 5 步：背景与技能（士兵）
      await tapKey(tester, 'dnd_bg_soldier');
      await scrollTo(tester, 'bg_replace_arcana');
      await tapKey(tester,'bg_replace_arcana');
      await scrollTo(tester, 'dnd_fill_personality');
      await tapKey(tester, 'dnd_fill_personality');
      await tapKey(tester, 'btn_next');

      // 第 6 步：战斗与法术（一键领取初始装备）
      await tapKey(tester, 'dnd_starter_kit_btn');
      await tapKey(tester, 'btn_next');

      // 第 7 步：物品与币制
      await tapKey(tester, 'btn_next');

      // 第 8 步：概要与保存
      expect(find.text('保存角色卡'), findsOneWidget);
      await tapKey(tester, 'btn_next');

      expect(repo.alive.length, 1);
      final saved = repo.alive.single;
      expect(saved.ruleSystemId, 'dnd5e');
      expect(saved.characterName, '索林·铁锤');
      expect(dnd5eData(saved)['raceId'], 'dwarf');
      expect(dnd5eData(saved)['classId'], 'fighter');
      expect(dnd5eData(saved)['backgroundId'], 'soldier');
      for (final k in <String>[
        'description',
        'traits',
        'ideology',
        'significantPeople',
        'flaws',
        'backstory',
      ]) {
        expect((saved.background[k] as String).trim(), isNotEmpty, reason: k);
      }
      expect(find.byType(HomePage), findsOneWidget);
    });
  });
}
