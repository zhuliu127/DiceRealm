// ============================================================
// test/support/baseline_paths.dart — 用例里引用「工作区基线快照」的可移植路径
//
// 为什么需要：旧用例把基线文件写成绝对路径
// `C:/Users/<本机用户名>/WorkBuddy/.../_p20_progress/...`，
// 换一台机器、换一个盘符（本工作区实际在 D:）就必然读不到 →
// 「前置」断言直接失败，而失败原因跟产品代码毫无关系。
//
// 定位策略（从当前工作目录向上找，不做任何硬编码用户名）：
//   1. 从 `Directory.current`（`flutter test` 时就是包根 `_gh_backup`）向上逐级；
//   2. 每一级都试 `<级>/<rel>` 与 `<级>/../<rel>`（后者覆盖「包根就在工作区里」
//      这一常见布局）；
//   3. 找到就返回；全都没有返回 null，由调用方明确报错（不静默跳过）。
// ============================================================

import 'dart:io';

/// 在工作区里找一个相对路径文件（例如 `_p20_progress/room_entry_page.baseline.dart`）。
File? findWorkspaceFile(String rel) {
  final String norm = rel.replaceAll('\\', '/');
  Directory dir = Directory.current.absolute;
  for (var i = 0; i < 6; i++) {
    for (final Directory base in <Directory>[dir, dir.parent]) {
      final f = File(
        '${base.path.replaceAll('\\', '/')}/$norm',
      );
      if (f.existsSync()) return f;
    }
    final Directory parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  return null;
}

/// 找一份基线快照；找不到返回 null。
File? findBaselineFile(String name) =>
    findWorkspaceFile('_p20_progress/$name');
