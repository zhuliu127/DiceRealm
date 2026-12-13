// ============================================================
// test/v25137_save_runtime_test.dart
//   回归：存档往返要保留「本轮累计量」（sanLostThisRound / roundStartSan /
//   fireUsed / fadedArm）。这些量不进快照，旧实现读档清日志后即丢失。
//   同时验证：空房存档仍恰好 20 个顶层键（不破旧版冻结契约）。
// ============================================================

import 'package:dice_realm/domain/room_model_host_core.dart' show RoomHost;
import 'package:dice_realm/domain/room_model_save.dart' show RoomHostSave;
import 'package:flutter_test/flutter_test.dart';

import 'support/room_fakes.dart';

void main() {
  test('空房存档仍恰好 20 个顶层键（无 runtime）', () {
    final h = RoomHost(roomHostOpts(seed: 3));
    final s = h.save();
    expect(s.length, 20);
    expect(s.containsKey('runtime'), isFalse);
  });

  test('回合中途存档带 runtime，读档后四张累计表原样恢复', () {
    final h = RoomHost(roomHostOpts(seed: 3));
    h.sanLostThisRound['p1'] = 7;
    h.roundStartSan['p1'] = 50;
    h.fireUsed['p1\u0000手枪'] = 2;
    h.fadedArm['p1'] = false;
    final s = h.save();
    expect(s.containsKey('runtime'), isTrue);
    expect(s.length, 21);

    final h2 = RoomHost(roomHostOpts(seed: 3));
    h2.adoptSave(s);
    expect(h2.sanLostThisRound['p1'], 7);
    expect(h2.roundStartSan['p1'], 50);
    expect(h2.fireUsed['p1\u0000手枪'], 2);
    expect(h2.fadedArm['p1'], isFalse);
  });

  test('旧存档无 runtime 键：读档后累计表清空（向后兼容）', () {
    final h = RoomHost(roomHostOpts(seed: 3));
    final s = h.save();
    s.remove('runtime');
    final h2 = RoomHost(roomHostOpts(seed: 3));
    h2.adoptSave(s);
    expect(h2.sanLostThisRound, isEmpty);
    expect(h2.roundStartSan, isEmpty);
    expect(h2.fireUsed, isEmpty);
    expect(h2.fadedArm, isEmpty);
  });
}
