// ============================================================
// v306_no_checkmark_test.dart — 3.0.6 文字选项去掉 “✔”
//
// 需求：文字选项选中时只用背景色区分，不显示勾选图标。
//   · 全局 ChipThemeData.showCheckmark = false
//   · 每个 ChoiceChip / FilterChip 构造点显式 showCheckmark: false
// ============================================================

import 'package:dice_realm/theme.dart';
import 'package:dice_realm/ui/roster_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

void main() {
  test('3.0.6 · ChipTheme 在亮暗两套皮肤都关闭 showCheckmark', () {
    expect(buildTheme(Brightness.dark).chipTheme.showCheckmark, isFalse);
    expect(buildTheme(Brightness.light).chipTheme.showCheckmark, isFalse);
  });

  testWidgets('3.0.6 · 角色档案规则筛选的 ChoiceChip 不显示勾选图标', (tester) async {
    final repo = await newMemoryRepo();
    await pumpApp(
      tester,
      repo: repo,
      home: const RosterPage(scope: RosterScope.saved),
    );
    final chip = tester.widget<ChoiceChip>(
      find.byKey(const Key('roster_rule_filter_all')),
    );
    expect(chip.showCheckmark, isFalse);
  });
}
