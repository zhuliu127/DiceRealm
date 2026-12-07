// ============================================================
// test/p28_audit_p1_cardsave_test.dart — v2.51.8 审计 P1-25
// 房间角色卡写回：数值未同步时不得用 0 覆盖真实卡。
// ============================================================

import 'package:flutter_test/flutter_test.dart';

import 'package:dice_realm/ui/room/room_card_saver.dart';

Map<String, Object?> _state(Map<String, Object?> sheet) => <String, Object?>{
      'members': <Object?>[
        <String, Object?>{'seat': 'p1', 'sheet': sheet},
      ],
    };

void main() {
  test('角色卡数值尚未同步（无任何 HP 字段）→ 不产生写回 patch', () {
    final patch = roomCardPatchOf(
      _state(<String, Object?>{'charId': 'c1'}),
      'p1',
    );
    expect(patch, isNull, reason: '没有数值就不能写回，否则会把真卡清成 0');
  });

  test('有 HP 数值但缺 MP/SAN → 只写存在的字段，不写 0', () {
    final patch = roomCardPatchOf(
      _state(<String, Object?>{
        'charId': 'c1',
        'status': <String, Object?>{'currentHP': 8, 'maxHP': 10},
      }),
      'p1',
    );
    expect(patch, isNotNull);
    final status = patch!.patch['status'] as Map<String, Object?>;
    expect(status['currentHP'], 8);
    expect(status.containsKey('currentMP'), isFalse,
        reason: '缺失的 MP 不得用默认 0 覆盖');
    expect(status.containsKey('currentSAN'), isFalse);
    expect(patch.patch.containsKey('items'), isFalse,
        reason: '非 List 的数组字段不得写成空数组');
  });
}
