import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/room_rules.dart';

/// v2.51.17：武器数据里的技能名（剑/鞭子/链枷/绞具/电锯/喷射器/机枪…）
/// 需经别名解析到规整的格斗/射击子技能（角色卡上的全角括号名）。
void main() {
  final rules = CocRules();
  Map<String, Object?> sheet(List<Map<String, Object?>> skills) =>
      <String, Object?>{'skills': skills};

  test('近战武器名经别名解析到格斗子技能（含全角括号）', () {
    final sh = sheet(<Map<String, Object?>>[
      <String, Object?>{'name': '格斗（刀剑）', 'total': 55},
      <String, Object?>{'name': '格斗（鞭）', 'total': 30},
      <String, Object?>{'name': '格斗（链锯/连枷）', 'total': 40},
      <String, Object?>{'name': '格斗（绞索）', 'total': 25},
      <String, Object?>{'name': '格斗（斧）', 'total': 45},
    ]);
    expect(rules.skillValue(sh, '剑'), 55);
    expect(rules.skillValue(sh, '鞭子'), 30);
    expect(rules.skillValue(sh, '链枷'), 40);
    expect(rules.skillValue(sh, '电锯'), 40);
    expect(rules.skillValue(sh, '绞具'), 25);
    expect(rules.skillValue(sh, '斧'), 45);
  });

  test('射击武器名经别名解析（机枪/重武器/火焰喷射器合并子技能）', () {
    final sh = sheet(<Map<String, Object?>>[
      <String, Object?>{'name': '射击（机枪/重武器/火焰喷射器）', 'total': 35},
    ]);
    expect(rules.skillValue(sh, '机枪'), 35);
    expect(rules.skillValue(sh, '喷射器'), 35);
    expect(rules.skillValue(sh, '重武器'), 35);
  });
}
