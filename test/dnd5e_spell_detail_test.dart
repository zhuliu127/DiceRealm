import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/ui/create/dnd5e/step_dnd5e_combat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('D&D 5e 法术选项说明按钮', () {
    testWidgets('点 ? 才显示法术说明；点法术选项本身只切换选择', (tester) async {
      final c = generateOneDnd5e(
        level: 1,
        forcedClassId: 'wizard',
        attrMethod: 'standard_array',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StepDnd5eCombat(draft: c, onChanged: () {}, embedded: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final before = List<String>.from(
        (c.raw['dnd5e'] as Map<String, Object?>)['spells'] as List<Object?>,
      );
      final info = find.byKey(const Key('dnd_spell_info_magic_missile'));
      await tester.ensureVisible(info);
      await tester.tap(info);
      await tester.pumpAndSettle();

      expect(find.textContaining('魔法飞弹（1环法术·塑能）'), findsOneWidget);
      expect(find.text('射出3枚必中力场飞弹，每枚造成 1d4+1 点伤害。'), findsOneWidget);
      expect(
        ((c.raw['dnd5e'] as Map<String, Object?>)['spells'] as List<Object?>).toList(),
        before,
      );

      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('关闭'), findsNothing);

      final chip = find.widgetWithText(FilterChip, '1环·魔法飞弹');
      final wasSelected = tester.widget<FilterChip>(chip).selected;
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(find.text('关闭'), findsNothing);
      expect(find.textContaining('魔法飞弹（1环法术·塑能）'), findsNothing);
      final after = List<String>.from(
        (c.raw['dnd5e'] as Map<String, Object?>)['spells'] as List<Object?>,
      );
      expect(after.contains('magic_missile'), isNot(wasSelected));
    });

    testWidgets('戏法选项同样有独立的 ? 按钮', (tester) async {
      final c = generateOneDnd5e(
        level: 1,
        forcedClassId: 'wizard',
        attrMethod: 'standard_array',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StepDnd5eCombat(draft: c, onChanged: () {}, embedded: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final info = find.byKey(const Key('dnd_spell_info_fire_bolt'));
      await tester.ensureVisible(info);
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.textContaining('火焰箭（戏法·塑能）'), findsOneWidget);
      expect(find.text('120尺远程法术攻击，造成 1d10 火焰伤害。'), findsOneWidget);
    });
  });
}
