// ============================================================
// test/v25129_weapon_pierce_perround_test.dart — 武器库 pierce / perRound 校对
//
// 依据 https://ttrpg.shinkan42.art/rule/coc/guide/weapons_table.html
//   · 贯穿 = 网站「贯穿」列的 ✓ / —
//   · 每轮 = 网站「每轮」列的 1 / 1(3) / 1/2 / 1(2) 或全自动 …
// 这里锁定若干代表武器的 pierce / perRound，并验证解析层
// （burstMaxOf / roundsPerShot）能正确解读这些写法。
// ============================================================

import 'package:dice_realm/domain/data/weapons.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/room_rules.dart' show CocRules;
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _w(String name) {
  for (final w in cocWeapons) {
    if (jsStr(w['name']) == name) return w;
  }
  throw StateError('找不到武器「$name」');
}

void main() {
  const rules = CocRules();

  group('每条武器都有合法的 贯穿 / 每轮 标记', () {
    test('pierce ∈ {√, ×}，perRound 非空', () {
      for (final w in cocWeapons) {
        final p = jsStr(w['pierce']);
        expect(p == '√' || p == '×', isTrue,
            reason: '「${jsStr(w['name'])}」pierce 非法：$p');
        expect(jsStr(w['perRound']).isNotEmpty, isTrue,
            reason: '「${jsStr(w['name'])}」perRound 为空');
      }
    });
  });

  group('代表性武器 pierce/perRound 与网站一致', () {
    test('近战', () {
      expect(jsStr(_w('小型刀具(弹簧折叠刀等)')['pierce']), '√');
      expect(jsStr(_w('小型刀具(弹簧折叠刀等)')['perRound']), '1');
      expect(jsStr(_w('长鞭')['pierce']), '×');
      expect(jsStr(_w('长鞭')['perRound']), '1');
      expect(jsStr(_w('双节棍')['pierce']), '×');
    });

    test('弓弩与投掷', () {
      expect(jsStr(_w('弓箭')['pierce']), '×');
      expect(jsStr(_w('弩')['pierce']), '√');
      expect(jsStr(_w('弩')['perRound']), '1/2');
      expect(jsStr(_w('手里剑')['perRound']), '2');
    });

    test('手枪全部贯穿，1(3)', () {
      expect(jsStr(_w('.45 自动手枪')['pierce']), '√');
      expect(jsStr(_w('.45 自动手枪')['perRound']), '1(3)');
      expect(jsStr(_w('.32 or 7.65mm 左轮手枪')['perRound']), '1(3)');
    });

    test('霰弹枪不贯穿', () {
      expect(jsStr(_w('12号泵动霰弹枪')['pierce']), '×');
      expect(jsStr(_w('12号泵动霰弹枪')['perRound']), '1');
      expect(jsStr(_w('12号半自动霰弹枪')['perRound']), '1(2)');
    });

    test('突击步枪多模式（修正：加利尔应为全自动）', () {
      expect(jsStr(_w('Galil Assault Rifle')['pierce']), '√');
      expect(jsStr(_w('Galil Assault Rifle')['perRound']), '1(2)or全自动');
      expect(rules.burstMaxOf(_w('Galil Assault Rifle')['perRound']), 3);
    });

    test('爆炸物每轮（修正：81mm 迫击炮=1；C4/地雷用一次性/布设）', () {
      expect(jsStr(_w('81mm迫击炮')['perRound']), '1');
      expect(jsStr(_w('塑胶炸弹(C4) 100克')['perRound']), '一次性');
      expect(jsStr(_w('阔剑地雷')['perRound']), '布设');
    });
  });

  group('贯穿（pierce）按网站“武器类型标题”校正', () {
    test('霰弹枪全不贯穿；步枪/突击步枪/冲锋枪/机枪全贯穿', () {
      expect(jsStr(_w('12号泵动霰弹枪')['pierce']), '×');
      expect(jsStr(_w('.30 卡宾枪')['pierce']), '√');
      expect(jsStr(_w('Galil Assault Rifle')['pierce']), '√');
      expect(jsStr(_w('乌兹微型冲锋枪')['pierce']), '√');
      expect(jsStr(_w('M1882加特林机枪')['pierce']), '√');
    });

    test('爆炸物/炮术/重武器/火焰喷射器 一律不贯穿', () {
      for (final n in <String>[
        '手榴弹', '炸药棒', '塑胶炸弹(C4) 100克', '管状炸弹', '阔剑地雷',
        '反步兵地雷', '雷管', '81mm迫击炮', '火焰喷射器',
        'M79 40mm 榴弹发射器', '轻型反坦克武器', '燃烧瓶', '信号枪',
      ]) {
        expect(jsStr(_w(n)['pierce']), '×', reason: '「$n」应不贯穿');
      }
    });

    test('手枪类贯穿，但电击枪/泰瑟枪为例外（不贯穿）', () {
      // 电击枪(远程) 按规则书/用户要求不贯穿（电击为眩晕，非穿透伤害）。
      expect(jsStr(_w('电击枪(远程)')['pierce']), '×');
      expect(jsStr(_w('电棍、电击枪(接触)')['pierce']), '×');
      expect(jsStr(_w('.45 自动手枪')['pierce']), '√');
    });
  });

  group('解析层能正确解读连发 / 射速写法', () {
    test('burstMaxOf', () {
      expect(rules.burstMaxOf('1'), 1);
      expect(rules.burstMaxOf('1(3)'), 3);
      expect(rules.burstMaxOf('1(2)'), 2);
      expect(rules.burstMaxOf('1(2)or全自动'), 3);
      expect(rules.burstMaxOf('1(2)or3连射'), 3);
      expect(rules.burstMaxOf('1or3连射'), 3);
      expect(rules.burstMaxOf('全自动'), 3);
      expect(rules.burstMaxOf('1 or 2'), 2);
      expect(rules.burstMaxOf('一次性'), 1);
    });

    test('roundsPerShot', () {
      expect(rules.roundsPerShot('1'), 1);
      expect(rules.roundsPerShot('1/2'), 2);
      expect(rules.roundsPerShot('1/3'), 3);
      expect(rules.roundsPerShot('1/4'), 4);
      expect(rules.roundsPerShot('1(3)'), 1);
    });
  });
}
