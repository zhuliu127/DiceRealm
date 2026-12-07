// ============================================================
// test/v25121_dice_plain_meta_test.dart — 2.51.21 审计 S-9 回归
//
// 契约：**裸 1D100**（无 kind、无 base、技能也没命中角色卡）不应被当成技能
// 检定，因此公共骰记录不得带 `target`（→ 不出现「花幸运」「推动检定」按钮）。
// 反之，玩家显式带 `base`、或 label 命中角色卡技能时，仍应带 `target`（真检定）。
// ============================================================

import 'package:dice_realm/domain/room_model_host_core.dart';
import 'package:dice_realm/domain/room_model_host_intent.dart';
import 'package:dice_realm/domain/room_types.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/room_fakes.dart';

Map<String, Object?> _sheet() => <String, Object?>{
      'name': '张三',
      'status': <String, Object?>{
        'currentHP': 10,
        'maxHP': 12,
        'currentSAN': 50,
        'maxSAN': 99,
        'currentLuck': 20,
      },
      'mental': <Object?>[],
    };

RoomHost _host() {
  final h = RoomHost(roomHostOpts(seed: 1));
  h.attachPeer(<String, Object?>{'seat': 'p1', 'nickname': '甲', 'at': 1});
  h.roster.get('p1')!['sheet'] = _sheet();
  return h;
}

Map<String, Object?> _lastDice(RoomHost h) =>
    (h.state['dice'] as List).last as Map<String, Object?>;

void main() {
  test('S-9 裸 1D100 不生成 target / kind（不可花幸运、不可推动）', () {
    final h = _host();
    h.intent('p1', <String, Object?>{
      'op': RoomIntent.dice,
      'p': <String, Object?>{'direct': true, 'expr': '1D100'},
    });
    final rec = _lastDice(h);
    expect(rec.containsKey('target'), isFalse, reason: '裸骰不应带 target');
    expect(rec.containsKey('kind'), isFalse);
  });

  test('S-9 显式带 base 的 1D100 仍按真检定（带 target/kind）', () {
    final h = _host();
    h.intent('p1', <String, Object?>{
      'op': RoomIntent.dice,
      'p': <String, Object?>{'direct': true, 'expr': '1D100', 'base': 20},
    });
    final rec = _lastDice(h);
    expect(rec['target'], 20);
    expect(rec['kind'], 'skill');
  });
}
