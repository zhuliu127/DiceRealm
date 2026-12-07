// v25126 — G-9 职业重名：时代徽标区分（数据层不改名）
//
//  CoC7 基准职业里有 6 个名字与《克苏鲁煤气灯》1890s 扩展职业重名。
//  为避免破坏 oracle 逐字基线（prompt 内嵌全部职业名），数据层不改名，
//  改在职业选择器里对「1890s」职业追加时代徽标区分。
//  本测试锁住该方案依赖的数据事实：6 组同名各出现 2 条、且恰有 1 条带时代标记。
import 'package:dice_realm/domain/data/occupations.dart' show cocOccupations;
import 'package:dice_realm/domain/js_compat.dart' show jsStr;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('G-9 六组同名职业各 2 条、且各含 1 条 1890s 时代标记', () {
    const dupNames = <String>['艺术家', '工匠', '艺人', '律师', '私家侦探', '科学家'];
    final eraRe = RegExp(r'(\d{3,4})s');
    for (final n in dupNames) {
      final entries =
          cocOccupations.where((o) => jsStr(o['name']) == n).toList();
      expect(entries.length, 2, reason: '$n 应恰有 2 条记录');
      final eraCount = entries
          .where((o) => eraRe.hasMatch(jsStr(o['desc'])))
          .length;
      expect(eraCount, 1, reason: '$n 应恰有 1 条带 1890s 时代标记（用于徽标区分）');
    }
  });
}
