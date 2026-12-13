// ============================================================
// dice.dart — 骰子工具
// 逐行对应 `core/dice.js`（62 行，`COCDice`）
// ============================================================

import 'js_compat.dart';

/// 掷 n 个 s 面骰之和（`roll`）
///
/// 注：sides 为 0 时每颗骰子恒为 1 —— 这是原码的行为（`1 + floor(r*0)`），
/// 保留不动。
int roll(int n, int sides, [JsRng? rng]) {
  final r = rng ?? nowRng;
  var sum = 0;
  for (var i = 0; i < n; i++) {
    sum += 1 + (r() * sides).floor();
  }
  return sum;
}

// 只在这里出现一次：JS 正则的字符类原样照抄
final RegExp _parenGroup = RegExp(r'[（(].*?[)）]');
final RegExp _trailingUnit = RegExp(r'[A-Za-z\u4e00-\u9fa5/码米步].*$');
final RegExp _diceToken = RegExp(r'-?\d*[Dd]\d+|\d+');
final RegExp _hasD = RegExp(r'[Dd]');

/// 掷骰表达式：`"3D6"` `"2D6+6"` `"1D10+1D4+2"` `"4D6/3码"`
///
/// 解析规则（原码如此）：先去掉括号内容、再从第一个单位/字母/汉字处截断，
/// 然后逐 token 求和。非骰 token 直接当常数。
///
/// ⚠️ **P3-2 兼容说明（勿删）**：`_trailingUnit` 的字符类包含 `A-Za-z`，
/// 会从骰式里的 `D` 起整段截断，因此 `parse('3D6')` 得到常数 `3`、
/// `parse('1D10+1D4+2')` 得到 `1` —— 这是旧 `core/dice.js` 的既有行为，
/// 已被 `test/fixtures/dice.json` 的 oracle 用例逐条钉死（如 `"3D6": 3`）。
/// 为保持与旧版 byte-for-byte 等价，这里**故意不改**。
/// 真实骰式解析请用 `CocRules.parseExpr`（支持 `3D6`/`d6+d10`/全角符号），
/// 生产代码不得调用本函数做掷骰；本函数仅作旧版兼容保留。
int parse(String? expr, [JsRng? rng]) {
  if (expr == null || expr.isEmpty) return 0;
  final clean = expr.replaceAll(_parenGroup, '').replaceAll(_trailingUnit, '');
  final tokens = _diceToken.allMatches(clean).map((m) => m.group(0)!).toList();
  if (tokens.isEmpty) return 0;
  var total = 0;
  for (final tok in tokens) {
    if (_hasD.hasMatch(tok)) {
      final p = tok.toLowerCase().split('d');
      final n = (p[0].isEmpty || p[0] == '-') ? 1 : (jsParseInt(p[0]) ?? 0);
      // 保留负号：-1D6 是减一颗六面骰，不是加一颗。
      final sign = n < 0 ? -1 : 1;
      total += sign * roll(n.abs(), jsParseInt(p.length > 1 ? p[1] : '') ?? 0, rng);
    } else {
      total += jsParseInt(tok) ?? 0;
    }
  }
  return total;
}

/// 单颗 dN
int d(int sides, [JsRng? rng]) => roll(1, sides, rng);

/// 单颗 d100
int d100([JsRng? rng]) => roll(1, 100, rng);

/// COC 奖励骰/惩罚骰：十位骰多掷 n 次取最优/最劣
///
/// ⚠️ 注意个位骰只掷一次，`0` 结果折算成 100。
/// `bonus == 0` 时走的是 max（与 JS 三元表达式的写法一致），
/// 但因为 tens 只有一项，结果等同于普通 d100。
int d100Bonus(int bonus, [JsRng? rng]) {
  final ones = d(10, rng) - 1; // 0-9 个位
  final tens = <int>[d(10, rng) - 1];
  final n = bonus.abs();
  for (var i = 0; i < n; i++) {
    tens.add(d(10, rng) - 1);
  }
  // ★ 2.51.8 审计 P3-3：先组合成 1–100 的百分骰再比较。
  //   旧实现先挑十位再组合，个位为 0 时会把 00 当 100，奖励骰反而取到最差。
  final combos = <int>[
    for (final t in tens) (t * 10 + ones) == 0 ? 100 : t * 10 + ones,
  ];
  var picked = combos.first;
  for (final c in combos.skip(1)) {
    if (bonus > 0 ? c < picked : c > picked) picked = c;
  }
  return picked;
}

/// 成功等级判定
///
/// 返回 5 大成功 / 4 极难 / 3 困难 / 2 常规 / 0 失败 / -1 大失败。
/// 边界全部按规则书的动态阈值：
///   · 掷出 01 → 大成功
///   · 掷出 100 → 大失败
///   · 技能 < 50 时，96-100 也是大失败（技能 ≥ 50 时只有 100 才是）
///   · 极难 = ⌊技能/5⌋，困难 = ⌊技能/2⌋
int successLevel(int rollVal, num skill) {
  if (rollVal == 1) return 5; // 大成功
  if (rollVal == 100 || (skill < 50 && rollVal >= 96)) return -1; // 大失败
  if (rollVal <= (skill / 5).floor()) return 4; // 极难成功
  if (rollVal <= (skill / 2).floor()) return 3; // 困难成功
  if (rollVal <= skill) return 2; // 常规成功
  return 0; // 失败
}

/// 等级文案。键是**字符串**（原码是 JS 对象的键，'-1' 也在其中）。
const Map<String, String> levelText = <String, String>{
  '5': '大成功',
  '4': '极难成功',
  '3': '困难成功',
  '2': '成功',
  '0': '失败',
  '-1': '大失败',
};

/// 取等级文案；未知等级返回空串
String levelTextOf(int level) => levelText['$level'] ?? '';
