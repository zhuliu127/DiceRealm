// v2.51.28 S-12 技能值 >99 硬顶 99% 回归测试
// CoC7：任何技能的最终值不得超过 99%。
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/skillmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/oracle.dart';

void main() {
  test('recompute 把超过 99 的合计压回 99', () {
    final s = <String, Object?>{
      'base': 90,
      'growth': 0,
      'occ': 0,
      'int': 0,
    };
    expect(recompute(s), 90);
    s['int'] = 20; // 90 + 20 = 110 → 硬顶 99
    expect(recompute(s), 99);
    expect(jsNum(s['total']), 99);
  });

  test('skillCapOf 把 >99 的设定上限压回 99', () {
    final c = cardOf(<String, Object?>{
      'card': <String, Object?>{
        'attributes': <String, Object?>{
          'str': 50,
          'con': 50,
          'siz': 50,
          'dex': 50,
          'app': 50,
          'int': 50,
          'pow': 50,
          'edu': 50,
          'luck': 50,
        },
        'skills': <Object?>[
          <String, Object?>{
            'key': 'spot_hidden',
            'id': 'spot_hidden',
            'name': '侦查',
            'base': 25,
            'growth': 0,
            'occ': 0,
            'int': 0,
            'total': 99,
            'custom': false,
          },
        ],
        'skillCapOcc': 120, // 非法上限：应被 99 硬顶压回
        'skillCapInterest': 150,
      },
    });
    final skill = asMap(asList(c.raw['skills'])[0]);
    expect(capOf(c, skill), 99);
    // total 已 99，再加点被上限拦下
    final chk = canAdd(c, skill, 'int', 1);
    expect(jsTruthy(chk['ok']), isFalse);
    expect(jsStr(chk['reason']), contains('最多到 99'));
  });
}
