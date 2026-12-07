// ============================================================
// test/v25122_g10_skill_range_test.dart — 2.51.22 审计 G-10 回归
//
// 契约：车卡/存档校验必须拦下单技能 >99 与负值（CoC7 单技能最高 99）。
// ============================================================

import 'package:dice_realm/domain/character.dart';
import 'package:dice_realm/ui/create/wizard_steps.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('G-10 技能值 >99 被拦下并提示上限', () {
    final c = Character();
    c.raw['skills'] = <Object?>[
      <String, Object?>{'name': '格斗（斗殴）', 'total': 120},
    ];
    final msg = validateSkills(c);
    expect(msg, isNotNull, reason: '技能 120 应被拦下');
    expect(msg, contains('上限 99'));
  });

  test('G-10 技能值为负被拦下', () {
    final c = Character();
    c.raw['skills'] = <Object?>[
      <String, Object?>{'name': '侦查', 'total': -5},
    ];
    final msg = validateSkills(c);
    expect(msg, isNotNull);
    expect(msg, contains('负数'));
  });

  test('G-10 正常技能值不报「上限 99」', () {
    final c = Character();
    c.raw['skills'] = <Object?>[
      <String, Object?>{'name': '格斗（斗殴）', 'total': 45},
    ];
    final msg = validateSkills(c) ?? '';
    expect(msg, isNot(contains('上限 99')));
    expect(msg, isNot(contains('负数')));
  });
}
