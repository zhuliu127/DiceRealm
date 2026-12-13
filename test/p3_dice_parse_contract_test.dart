// ============================================================
// test/p3_dice_parse_contract_test.dart — P3-2 骰式解析契约护栏
//
// 背景（审计 _audit2/core.md P3-2）：
//   `dice.parse` 的 `_trailingUnit` 把 `A-Za-z` 当单位，从 `D` 起截断，
//   于是 `parse('3D6') == 3`。这是旧 core/dice.js 的既有行为，已被
//   test/fixtures/dice.json 的 oracle 用例钉死（"3D6": 3 等），不能改。
//
// 本测试钉两件事：
//   ① `dice.parse` 的旧语义保持不变（防止有人"顺手修好"打破 oracle）；
//   ② 生产真正使用的骰式解析 `CocRules.parseExpr` 能正确解析 `3D6`，
//      确保修的是"文档/使用面"，而不是破坏兼容层。
// ============================================================

import 'package:dice_realm/domain/dice.dart' as legacy;
import 'package:dice_realm/domain/room_rules.dart' show CocRules;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('P3-2 dice.parse 旧语义护栏（勿改）', () {
    test('3D6 按旧 JS 行为返回常数 3', () {
      expect(legacy.parse('3D6'), 3);
    });

    test('1D10+1D4+2 按旧 JS 行为返回常数 1', () {
      expect(legacy.parse('1D10+1D4+2'), 1);
    });

    test('4D6/3码 按旧 JS 行为返回常数 4', () {
      expect(legacy.parse('4D6/3码'), 4);
    });
  });

  group('P3-2 生产解析器 CocRules.parseExpr 正确解析骰式', () {
    const CocRules rules = CocRules();

    test('3D6 → 3 颗 d6', () {
      final r = rules.parseExpr('3D6');
      expect(r['ok'], true, reason: '解析失败：$r');
      final terms = r['terms'] as List;
      expect(terms.length, 1);
      expect((terms[0] as Map)['sides'], 6);
      expect((terms[0] as Map)['count'], 3);
    });

    test('d6+d10 → 两个骰项', () {
      final r = rules.parseExpr('d6+d10');
      expect(r['ok'], true, reason: '解析失败：$r');
      expect((r['terms'] as List).length, 2);
    });
  });
}
