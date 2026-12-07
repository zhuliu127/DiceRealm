// v2.51.27 G-7 护甲 MOV 惩罚回归测试
// 规则书：穿戴护甲按其「MOV 惩罚」扣减移动力（多件叠加），MOV 最低 1。
import 'package:dice_realm/domain/engine.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/rules_coc7.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/oracle.dart';

Map<String, Object?> _attrs({
  num str = 60,
  num con = 65,
  num siz = 70,
  num dex = 55,
  num app = 50,
  num int = 80,
  num pow = 60,
  num edu = 70,
  num age = 30,
}) =>
    <String, Object?>{
      'str': str,
      'con': con,
      'siz': siz,
      'dex': dex,
      'app': app,
      'int': int,
      'pow': pow,
      'edu': edu,
      'age': age,
    };

void main() {
  test('无护甲：MOV 保持基础值（STR/DEX 均 < SIZ → 7）', () {
    expect(jsNum(derived(_attrs())['mov']), 7);
    expect(jsNum(derived(_attrs(), armors: <Object?>[])['mov']), 7);
  });

  test('护甲 MOV 惩罚叠加扣减', () {
    expect(jsNum(derived(_attrs(), armors: <Object?>[
      <String, Object?>{'movPenalty': '1'},
    ])['mov']), 6);
    expect(jsNum(derived(_attrs(), armors: <Object?>[
      <String, Object?>{'movPenalty': '2'},
      <String, Object?>{'movPenalty': '1'},
    ])['mov']), 4);
    // 非数字（'——'/'？'）视为 0
    expect(jsNum(derived(_attrs(), armors: <Object?>[
      <String, Object?>{'movPenalty': '——'},
      <String, Object?>{'movPenalty': '？'},
    ])['mov']), 7);
  });

  test('MOV 下限为 1', () {
    expect(jsNum(derived(_attrs(), armors: <Object?>[
      <String, Object?>{'movPenalty': '9'},
    ])['mov']), 1);
  });

  test('引擎重算把护甲 MOV 惩罚写进 derivedStats', () {
    final c = cardOf(<String, Object?>{
      'card': <String, Object?>{
        'basicInfo': <String, Object?>{'age': 30},
        'age': 30,
        'attributes': <String, Object?>{
          'str': 60,
          'con': 65,
          'siz': 70,
          'dex': 55,
          'app': 50,
          'int': 80,
          'pow': 60,
          'edu': 70,
          'luck': 45,
        },
        'status': <String, Object?>{},
        'armors': <Object?>[
          <String, Object?>{'movPenalty': '2'},
        ],
      },
    });
    recalc(c);
    expect(jsNum(c.derivedStats['mov']), 5); // 基础 7 − 护甲 2
  });
}
