// C-18 回归：射速「1/2」「1/3」「1/4」类武器每 N 回合只能射击一次。
import 'package:flutter_test/flutter_test.dart';

import 'package:dice_realm/domain/room_rules.dart';

void main() {
  group('C-18 · roundsPerShot 解析', () {
    final rules = CocRules();

    test('「1/2」→ 两回合一轮，冷却 2', () {
      expect(rules.roundsPerShot('1/2'), 2);
    });

    test('「1/3」「1/4」→ 3 / 4', () {
      expect(rules.roundsPerShot('1/3'), 3);
      expect(rules.roundsPerShot('1/4'), 4);
    });

    test('普通射速（1 / 3 / 2(3) / 空 / N/A）→ 无冷却 1', () {
      expect(rules.roundsPerShot('1'), 1);
      expect(rules.roundsPerShot('3'), 1);
      expect(rules.roundsPerShot('2(3)'), 1);
      expect(rules.roundsPerShot(''), 1);
      expect(rules.roundsPerShot(null), 1);
      expect(rules.roundsPerShot('N/A'), 1);
    });

    test('畸形写法不误判为冷却', () {
      expect(rules.roundsPerShot('1/1'), 1);
      expect(rules.roundsPerShot('0/2'), 1);
      expect(rules.roundsPerShot('1/'), 1);
    });
  });
}
