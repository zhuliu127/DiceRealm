import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// P3 回归门禁：
//   ① lib 下不允许再出现 `catch (_) {}` 这种完全静默的空捕获
//      （应改为 `catch (e) { ignoreError(e); }`，见 lib/domain/safe.dart）。
//   ② pubspec.lock 与 pubspec.lock.t7bak 必须逐字节一致，否则
//      tool/build_apk.sh 的“依赖漂移即拒绝出包”门禁形同虚设。
void main() {
  test('P3：lib 下不存在空 catch 块', () {
    final emptyCatch = RegExp(r'catch\s*\(\s*_\s*\)\s*\{\s*\}');
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (emptyCatch.hasMatch(entity.readAsStringSync())) {
        hits.add(entity.path);
      }
    }
    expect(hits, isEmpty, reason: '发现空 catch：$hits');
  });

  test('P3：pubspec.lock 与 t7bak 基准逐字节一致', () {
    final lock = File('pubspec.lock').readAsBytesSync();
    final bak = File('pubspec.lock.t7bak').readAsBytesSync();
    expect(bak.length, lock.length, reason: '基准与锁长度不同，需同步更新 t7bak');
    var same = true;
    for (var i = 0; i < lock.length; i++) {
      if (lock[i] != bak[i]) {
        same = false;
        break;
      }
    }
    expect(same, isTrue, reason: 'pubspec.lock 与 t7bak 内容不同，依赖已漂移');
  });
}
