// ============================================================
// checks.dart — 按 2014 版计算检定，随机源由主机传入。
// ============================================================
import '../../js_compat.dart';

int checkBonus(Map actor, String kind, String key) {
  final stats = asMap(actor['stats']);
  final bonus = switch (kind) {
    'ability' => asMap(stats['modifiers'])[key],
    'save' => asMap(stats['savingThrows'])[key],
    'skill' => asList(
      actor['skills'],
    ).map(asMap).firstWhere((s) => s['key'] == key, orElse: () => {})['total'],
    _ => null,
  };
  if (bonus is! int) throw const FormatException('无效的检定类型或项目');
  return bonus;
}

Map<String, Object?> rollCheck(
  JsRng rng,
  int bonus, {
  int? dc,
  bool advantage = false,
  bool disadvantage = false,
  bool passive = false,
}) {
  final mode = advantage == disadvantage
      ? 0
      : advantage
      ? 1
      : -1;
  int die() => 1 + (rng() * 20).floor().clamp(0, 19);
  final rolls = passive ? <int>[] : [die(), if (mode != 0) die()];
  final value = passive
      ? 10 + mode * 5
      : rolls.reduce((a, b) => mode == 1 ? (a > b ? a : b) : (a < b ? a : b));
  final total = value + bonus;
  return {
    'rolls': rolls,
    'bonus': bonus,
    'total': total,
    if (dc != null) 'success': total >= dc,
  };
}

bool groupPassed(List<bool> outcomes) =>
    outcomes.isNotEmpty &&
    outcomes.where((v) => v).length * 2 >= outcomes.length;
String contest(int left, int right) => left == right
    ? 'unchanged'
    : left > right
    ? 'left'
    : 'right';
