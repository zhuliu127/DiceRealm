# 骰境 TRPG 2.34.0 增量期 · 改动前测试基线固化报告

> 产出人：QA 工程师 严过关（software-qa-engineer-2）
> 性质：**只读基线固化**，在任何源码被修改之前完成；本清单直接作为后续验收对照表。
> 被测工程：`C:/Users/60965/WorkBuddy/2026-10-08-18-34-17/dice-realm`
> 被测版本：`pubspec.yaml:19` = `2.33.0+103`；`lib/app_version.dart:15/18` = `2.33.0` / `103` —— **源码尚未改动**。
> 环境：Flutter 3.47.9 / Dart 3.13.7（Framework c197ca5199）。
> 报告落盘：`C:/Users/60965/WorkBuddy/2026-11-08-13-25-14/docs/p11_qa_baseline.md`

---

## 0. 执行口径与硬约束声明

### 0.1 本次实际执行的命令模板

```bash
source /d/dev/env.sh                     # 必须先 source，否则 flutter/dart command not found
cd <工程根目录>
# 每个文件开跑前轮换（避免 cache.dill.track.dill errno=183）：
for d in test_cache unit_test_assets native_assets; do
  [ -e "build/$d" ] && mv "build/$d" "build/.qa_rot/${d}_<序号>"
done
NO_PROXY=127.0.0.1,localhost,::1 flutter test -j 1 test/<file>.dart
```

- 18 个文件**逐文件 `-j 1` 串行**，无任何并行；每次开跑前轮换 `build` 三个缓存目录名；全程零 `PathExistsException`。
- 命令一律**前台执行 + `dangerouslyDisableSandbox: true`**（后台不继承授权，会 Permission denied）。
- `build` 事先验证为**实目录**：`Attributes=Directory`、`LinkType` 空、`IsReparsePoint=False`、`fsutil reparsepoint query` 报 4390「此文件或目录不是一个重分析点」。
- 用例数取自 `flutter test` compact reporter 末行 `+N: All tests passed!`；失败数取同一行 `-N`、跳过取 `~N`。18 份日志末行全部为 `+N: All tests passed!`，且 `grep -lE "Some tests failed|\[SKIP\]|~[0-9]+" logs/*.log` **无命中**。
- **未估算覆盖率百分比**：本任务为基线固化、未插桩，不编造数字。下表数字均为实测。

### 0.2 报告不得建议违反的硬约束（后续验收同样适用）

| # | 硬约束 |
|---|---|
| H1 | 不许为了变绿放宽断言、删用例、skip、把 `findsOneWidget` 降级成 `findsWidgets`、改恒真 |
| H2 | 产品行为真变时口径允许且应当更新，但必须**更强或等价**：保留核心不变量逐字断言 + 新增正向断言 |
| H3 | `kRoomPolicy.length == 62`、`RoomEvt.values.length == 28`、`RoomIntent.values.length == 13` 不许变（源码注释里的「61」已过时） |
| H4 | `oracle_*` 逐字节比对旧版 JS 的契约，不许动、不许调期望值 |
| H5 | 固定尺寸控件修法**只用** `MediaQuery.withClampedTextScaling(maxScaleFactor: 1.0)` 包该控件子树；禁 `ClipRect` 硬裁、禁抬到页面/Theme 层 |
| H6 | 骰子条 9 项契约（`diceBalancedRowSizes(9,3/4)==[3,3,3]`、无孤行）不许放宽 |
| H7 | 新增/改动的固定尺寸控件在 textScaler 1.3 / 1.5 / 2.0 下零 RenderFlex overflow |

---

## 1. 基线表（逐文件真实数字）

| # | 文件 | 用例数 | 通过 | 失败 | 跳过 | 备注 |
|---:|---|---:|---:|---:|---:|---|
| 1 | `test/app_version_test.dart` | 3 | 3 | 0 | 0 | 版本号真源一致（试验单文件跑，验证三件套有效） |
| 2 | `test/room_coverage_test.dart` | 8 | 8 | 0 | 0 | 含 `108-128` EVT28 / INTENT13 / POLICY62 覆盖矩阵 |
| 3 | `test/room_ui_permission_test.dart` | 19 | 19 | 0 | 0 | 含 `353` `kRoomPolicy.length == 62` 钉子 |
| 4 | `test/room_actions_test.dart` | 74 | 74 | 0 | 0 | 62 个 POLICY action 覆盖矩阵，全库用例最多 |
| 5 | `test/p16_button_unify_test.dart` | 17 | 17 | 0 | 0 | 含 `456-491` 骰子 9 项契约 + `894-960` textScaler 1.3/1.5/2.0 |
| 6 | `test/p10_t6_layout_test.dart` | 11 | 11 | 0 | 0 | 含 `415-447` flex 路径 56:44、`498-562` 实测几何 |
| 7 | `test/p10_t7_layout_test.dart` | 10 | 10 | 0 | 0 | 工具窄栏 / 素材舞台（T5/T8 热区 ≥48×48） |
| 8 | `test/room_ui_kp_test.dart` | 35 | 35 | 0 | 0 | 含 `727-790` 场景检定 6 档载荷逐字段 |
| 9 | `test/qa_p5_priv_probe_test.dart` | 13 | 13 | 0 | 0 | 含 `216-240`「KP 有 6 档」权限探针 |
| 10 | `test/p10_t7_c_feeds_test.dart` | 10 | 10 | 0 | 0 | 含 `146-147`「最新 4 条」硬断言 + `152-157` 首帧贴底 |
| 11 | `test/room_ui_feeds_test.dart` | 14 | 14 | 0 | 0 | 含 `338-355` 私密栏 12 条正序、`rows.last` 最新 |
| 12 | `test/p10_t3_layout_test.dart` | 13 | 13 | 0 | 0 | 含 `198-221` 折叠档点开显示真块 |
| 13 | `test/room_session_test.dart` | 16 | 16 | 0 | 0 | 含 `339-357` 400ms 节流（注入时钟） |
| 14 | `test/room_ui_shell_test.dart` | 17 | 17 | 0 | 0 | 含 `384-396` K14 注入时钟 400ms |
| 15 | `test/room_rules_oracle_test.dart` | 51 | 51 | 0 | 0 | oracle 契约（455 例 fixture、53 个导出成员 100% handler） |
| 16 | `test/room_intent_dice_wiring_test.dart` | 15 | 15 | 0 | 0 | POLICY 62 / `reduceRoomState(` 2 调用 1 声明 |
| 17 | `test/p10_t6_room_fixes_test.dart` | 16 | 16 | 0 | 0 | 推送请求弹窗（同意/拒绝/去重/私密口径） |
| 18 | `test/p10_t3b_rule_diff_test.dart` | 26 | 26 | 0 | 0 | 规则差异 + `T8-2` 视口最小高度判据 |
| | **合计** | **368** | **368** | **0** | **0** | 18 文件全部 `All tests passed!`，rc 全 0 |

- 「未跑」文件：**无**（18 个必跑文件全部实跑成功）。
- 日志与备份留档：`C:/Users/60965/WorkBuddy/2026-11-08-13-25-14/.qa_baseline_tmp/logs/*.log`（18 份）、`pubspec.lock.orig`。

---

## 2. 会红的既有断言清单

> 分两组：**A 组「必须逐字不动」** 与 **B 组「按需求变更，以更强或等价改写」**。
> 每条给出 `文件:行号` + 原断言原文 + 本期为什么会红 + 具体改写写法。
> 改写写法中的 key / 夹具名按实现后实际名称对齐即可，但**断言强度不得低于所列**。

### A 组 · 必须逐字不动（工程师改源码让它们继续绿，不得改测试）

#### A-1 `test/p16_button_unify_test.dart:456-491` — 骰子条 9 项契约

- **原断言原文**（465-468，另含 459-462 / 469-471 / 475-493）：
  ```dart
  expect(diceBalancedRowSizes(9, 3), <int>[3, 3, 3],
      reason: '9 项 per=3 必须均分成 3/3/3（无孤行）');
  expect(diceBalancedRowSizes(9, 4), <int>[3, 3, 3],
      reason: '9 项 per=4 也必须均分成 3/3/3（无孤行）');
  ```
- **本期风险**：三按钮等宽、删 6 档按钮、玩家侧栏位滚动若顺手动了工具栏/骰子条 `diceMaxPerRow` 除数或条目数，这两条立刻红。
- **口径**：**逐字不动**。连同 `diceMaxPerRow(348)==3 / (400)==4 / (546)==4 / (280)==2`、`diceBalancedRowSizes(9,2)==[2,2,2,2,1]`、`diceBalancedRowSizes(0,4) isEmpty`、`kDiceTileW == RoomBtnSize.diceTile.width`（490-491）、`kDiceTileGap == RoomBtnSize.gapTight`（492-493）全部逐字不动（H6）。禁止换成 `findsWidgets`、降期望、改恒真。

#### A-2 `test/room_session_test.dart:339-357` / `test/room_ui_shell_test.dart:384-396` — 400ms 节流

- **原断言原文**（`room_session_test.dart:349-357`）：
  ```dart
  expect(ctl.throttle('round.next'), isTrue);
  expect(ctl.throttle('round.next'), isFalse, reason: '同一 key 窗口内被吞');
  expect(ctl.throttle('combat.next'), isTrue, reason: '不同 key 独立分桶');
  now = 1399; expect(ctl.throttle('round.next'), isFalse);
  now = 1400; expect(ctl.throttle('round.next'), isTrue);
  ctl.resetThrottle(); expect(ctl.throttle('round.next'), isTrue);
  ```
- **原断言原文**（`room_ui_shell_test.dart:384-396`）：
  ```dart
  expect(ctl.throttle('madness.advance'), isTrue);
  expect(ctl.throttle('madness.advance'), isFalse, reason: '400ms 窗口内第二下被吞');
  expect(ctl.throttle('combat.next'), isTrue, reason: '不同 key 独立分桶');
  f.nowMs += 500; expect(ctl.throttle('madness.advance'), isTrue,
      reason: '★ 必须读注入的 now()，不能读系统时钟');
  f.nowMs += 399; expect(ctl.throttle('madness.advance'), isFalse, reason: '差 1ms 仍在窗口内');
  f.nowMs += 1;   expect(ctl.throttle('madness.advance'), isTrue, reason: '正好 400ms 放行');
  ```
- **本期风险**：GL-1「全局推进冷却」若直接把 `throttle` 默认窗口从 400ms 改成 500ms，这 2 个文件共 2 条用例必红。
- **口径**：**逐字不动**。本期只允许**在调用点传 500ms**，不改 `throttle` 的旧窗口语义；GL-1 的新行为用**新增用例**（见 §3 GL-1）覆盖。

#### A-3 `test/room_coverage_test.dart:108-128` / `room_ui_permission_test.dart:353` / `room_actions_test.dart:194`

- **原断言原文**（`room_coverage_test.dart:110-128`）：
  ```dart
  expect(RoomEvt.values.length, 28);
  expect(RoomIntent.values.length, 13);
  expect(kRoomPolicy.length, 62);
  for (final v in RoomEvt.values) { expect(tags, contains('EVT:$v'), reason: '缺 EVT 常量用例 $v'); }
  for (final v in RoomIntent.values) { expect(tags, contains('INTENT:$v'), reason: '缺 INTENT 常量用例 $v'); }
  for (final action in kRoomPolicy.keys) {
    expect(tags, contains('P:$action'), reason: '缺 POLICY 用例 $action');
    for (final role in RoomRole.values) {
      expect(tags, contains('N:$action:$role'), reason: '缺 needs($role, $action) 用例');
    }
  }
  ```
- **原断言原文**（`room_ui_permission_test.dart:353`）：
  ```dart
  expect(kRoomPolicy.length, 62, reason: 'POLICY 条数变化（P19 +save.share）');
  ```
- **原断言原文**（`room_actions_test.dart:194-201`）：
  ```dart
  expect(kRoomPolicy.length, 62);
  for (final role in roles) {
    final n = tags.where((t) => t.startsWith('A:needs:') && t.endsWith(':$role')).length;
    expect(n, 62, ...);
  }
  ```
- **本期风险**：16 条需求新增交互若有人「顺手」加/删 POLICY action 或改枚举，全部红。
- **口径**：**逐字不动**（H3）。⚠️ 源码注释里的「61」已过时，实测位置：`lib/domain/room_model_actions_combat.dart:1065`、`lib/domain/room_model_actions_room.dart:670`、`lib/domain/room_model_host_intent.dart:14/203`、`lib/ui/room/widgets/gp_combat_list.dart:98`，以及 `test/room_actions_test.dart:190`、`test/room_ui_permission_test.dart:351` 的注释/用例标题。**严禁按注释把 62 改回 61**，也不要去「顺手修正」这些注释导致测试标题漂移。

#### A-4 `test/room_ui_feeds_test.dart:338-355` — 私密栏 12 条正序

- **原断言原文**（352-355）：
  ```dart
  expect(rows, hasLength(12), reason: '块 10/9 只显示最近 12 条');
  expect(rows.first.text, '第 4 条私密', reason: '15 条里的后 12 条 → 从第 4 条起');
  expect(rows.last.text, '第 15 条私密', reason: '正序：最新在最后');
  expect(find.text('第 1 条私密'), findsNothing);
  ```
- **本期风险**：推送检定结果显示 / 递线索按钮 / 遮罩广播若把私密栏改成倒序、改 cap 或改渲染顺序，这 4 条红。
- **口径**：**逐字不动**。同文件「私密栏只渲染 text（不还原结构化字段）」用例（+13）也逐字不动 —— 它与 §3 PV-1a 的「redacted 行不还原」同源。

#### A-5 `test/p10_t3_layout_test.dart:198-221` — 折叠档点开显示真块

- **原断言原文**（203-217 / 220-221）：
  ```dart
  expect(find.byType(type), findsNothing, reason: '${slot.name} 收起时不该常驻块体');
  ...
  expect(find.byType(type), findsOneWidget, reason: '${slot.name} 点开必须显示真块');
  ...
  expect(find.byType(type), findsNothing);
  ...
  await openSquare(RoomSlot.gpChat, GpFeeds);
  await openSquare(RoomSlot.gpPriv, GpPrivates);
  ```
- **本期风险**：全屏自动实时 / 栏位滚动 / 折叠档翻档若把「点开→真块」改成「点开→空壳」，必红。
- **口径**：**必须保持**（核心不变量逐字断言，H2）。KP-6a 的新用例在此之上叠加，不得替换。

#### A-6 `test/p12_emoji_a_test.dart:150` — `Icons.refresh`

- **原断言原文**（147-153，分享面板）：
  ```dart
  // 📋 复制 / ↗ 打开 / ↻ 更新 三个按钮各有一颗图标
  expect(find.byIcon(Icons.content_copy), findsOneWidget);
  expect(find.byIcon(Icons.open_in_new), findsOneWidget);
  expect(find.byIcon(Icons.refresh), findsOneWidget);
  expect(find.text('复制链接'), findsOneWidget);
  expect(find.text('分享 / 打开'), findsOneWidget);
  expect(find.text('更新为当前版本'), findsOneWidget);
  ```
- **澄清**：这里的 `Icons.refresh` 是**分享面板「更新为当前版本」**，与本期 `showRoomSheet` 的刷新按钮**完全无关**。不要误判成「新增刷新按钮导致全局 `Icons.refresh` 变成 2 个，得把 `findsOneWidget` 降级成 `findsWidgets`」—— 该用例作用域是分享面板弹层，逐字不动。

#### A-7 `oracle_*` 契约（9 个文件）

`test/oracle_dice_test.dart`、`oracle_engine_test.dart`、`oracle_madness_test.dart`、`oracle_normalize_test.dart`、`oracle_occupation_test.dart`、`oracle_skillmodel_test.dart`、`oracle_rules_test.dart`、`oracle_preset_test.dart`、`test/support/oracle.dart`。
- **口径**：逐字节比对旧版 JS，**不许动、不许调期望值**（H4）。基线中 `room_rules_oracle_test.dart` +51 全绿可作对照。

#### A-8 `test/room_ui_wiring_test.dart:93-95` — 行号偏差澄清

- **实际原文**（并非几何断言）：
  ```dart
  expect(_inSlot(RoomSlot.gpMap, GpMapStage), findsOneWidget);
  expect(_inSlot(RoomSlot.gpScene, GpSceneCheckKp), findsOneWidget);
  expect(_inSlot(RoomSlot.gpPlayers, GpKpPlayers), findsOneWidget);
  ```
- **澄清**：任务把此处列为「KP 几何断言」，实测它是**槽位存在性**断言。场景检定栏与玩家信息栏叠放后两个槽位仍都存在，因此这 3 行**逐字不动**（保持 `findsOneWidget`，不许降级）。
- **全库几何断言精确定位**（Grep `players.top|greaterThan(scene.bottom)|56 / 44|closeTo(56|moreOrLessEquals(map.bottom)` 仅 3 处命中）：`test/p10_t6_layout_test.dart:528 / 530 / 533`。**没有遗漏的其它几何断言**，B-8 只需处理这三处 + 415-447 的 flex 路径。

---

### B 组 · 按需求变更，以更强或等价改写

#### B-1 `test/p10_t7_c_feeds_test.dart:146-147` —「最新 4 条」文案硬断言

- **原断言原文**：
  ```dart
  // 用户可见提示 + 既有抓手都在（不许靠删主列表/角标换绿）。
  expect(find.byKey(GpFeedsKeys.latestHint), findsOneWidget);
  expect(find.text('最新 4 条'), findsOneWidget);
  ```
- **为什么会红**：删「最新 4 条」文案（GL-2）。源码锚点 `lib/ui/room/widgets/gp_feeds.dart:335-341`：
  ```dart
  Text('最新 4 条', key: GpFeedsKeys.latestHint, style: ...),
  ```
  删除后两个 finder 都找不到 → 2 条红。
- **更强或等价改写**：
  ```dart
  // ① 文案与标签都必须消失（比原来「存在」更严：断言「确实删了」，不是「不管」）
  expect(find.byKey(GpFeedsKeys.latestHint), findsNothing);
  expect(find.text('最新 4 条'), findsNothing);

  // ② 删文案 ≠ 删数据：原有三个抓手逐字保留
  expect(find.byKey(GpFeedsKeys.fullscreen), findsOneWidget);   // 148 逐字不动
  expect(find.byKey(GpFeedsKeys.list), findsOneWidget);         // 149 逐字不动
  expect(find.byKey(RoomKeys.gpChatInput), findsOneWidget);     // 150 逐字不动

  // ③ 正向：collectFeeds 仍取 >4 条（cap 120 未被「最新4条」反向收窄）
  final feeds = collectFeeds(f.stateOf(kHostSeat));
  expect(feeds.length, greaterThan(4),
      reason: '删提示文案不许把数据源截成 4 条');
  ```
  - 需把 `collectFeeds` 加进该文件 import（当前 23-24 行是 `show FeedItem, FeedKind, collectChats;`）→ 改为 `show FeedItem, FeedKind, collectChats, collectFeeds;`。定义位置 `lib/ui/room/view/feed_view.dart:103`：`List<FeedItem> collectFeeds(Map<String, Object?> state, {int limit = 120})`。
  - **152-157 的首帧贴底断言逐字不动**（PV-3 相关），不得为了让新用例好写而删。
  - 文件头 17-18 行本身写有「每条 flutter test 命令前 unset 代理 + NO_PROXY=127.0.0.1,localhost，命令后立刻恢复 pubspec.lock（镜像会污染 lock）」，与本报告 §5 一致。

#### B-2 删 6 档按钮 — 6 个 level key 全部 `findsNothing` + 保留两按钮 + 网格无空白占位

**统一改写口径（三件套，缺一不可）**：
```dart
// ① 6 个 level key 全部 findsNothing（逐个点名，比原来「逐个 findsOneWidget」等价且方向相反）
for (final int lv in <int>[5, 4, 3, 2, 0, -1]) {
  expect(find.byKey(GpSceneCheckKeys.level(lv)), findsNothing,
      reason: '删 6 档后第 $lv 档按钮不得再渲染');
}
// ② 保留 quickPush / editor 两个按钮 findsOneWidget 且可点
for (final Key k in <Key>[GpSceneCheckKeys.quickPush, GpSceneCheckKeys.editor]) {
  expect(find.byKey(k), findsOneWidget);
  expect(tester.widget<RoomTap>(find.byKey(k)).enabled, isTrue);
}
// ③ 该网格无空白占位 / 不塌陷
final Rect grid = tester.getRect(find.byKey(GpSceneCheckKeys.root));
expect(grid.width, greaterThan(0));
expect(grid.height, greaterThan(0));
for (final Key k in <Key>[GpSceneCheckKeys.quickPush, GpSceneCheckKeys.editor]) {
  final Rect r = tester.getRect(find.byKey(k));
  expect(r.left,   greaterThanOrEqualTo(grid.left   - 0.5));
  expect(r.right,  lessThanOrEqualTo   (grid.right  + 0.5));
  expect(r.top,    greaterThanOrEqualTo(grid.top    - 0.5));
  expect(r.bottom, lessThanOrEqualTo   (grid.bottom + 0.5));
}
```

**逐文件：**

| 位置 | 原断言原文 | 为什么会红 | 改写 |
|---|---|---|---|
| `room_ui_kp_test.dart:66-68` | 实为 import show 列表：`GpSceneCheckKeys, GpSceneCheckKp, kKpSceneLevels, kSceneCheckLevels, sceneCheckStepPayload`（**非断言**，任务行号偏差；真实 6 档断言在 `729-791`） | 若删 `kSceneCheckLevels` / `kKpSceneLevels` 常量，import 与 731-735 常量断言失效 | 常量若保留则 731-735 **逐字不动**；若删除则整段替换为上面①的 6 个 `findsNothing`。`sceneCheckStepPayload` 三键纯函数断言（741-745）**逐字不动**（业务载荷格式不许漂移） |
| `room_ui_kp_test.dart:727-790` | `expect(kSceneCheckLevels, <int>[5,4,3,2,0,-1]);` `expect(kKpSceneLevels.length, 6);` `for (i...) expect(kKpSceneLevels[i].level, kSceneCheckLevels[i]);`；`748-791`：`expect(finder, findsOneWidget, reason: '缺第 $lv 档按钮')`、`expect(tester.widget<RoomTap>(finder).enabled, isTrue)`、`expect(p['level'], lv)` | 删 6 档后 `find.byKey(level(lv))` 找不到，`findsOneWidget` 与 `widget<RoomTap>` 均红/抛 | 整条 `748-791` 改为「上面三件套」① ② ③；用例改名「删 6 档后零残留 + quickPush/editor 保留」；`793-805`「快速推送走 `scene.check.push` 且带一步」**逐字不动**。`scene.check.step` 不再由 UI 发出，但 `sceneCheckStepPayload` 纯函数与 POLICY 里的 action 不许删（H3） |
| `qa_p5_priv_probe_test.dart:216-240` | 用例名「KP 有 6 档；玩家/旁观走的是另一块（KP 块 findsNothing）」；`225-226 expect(find.byKey(GpSceneCheckKeys.root), findsOneWidget)`；`228-231 for (lv) expect(enabledOf(tester, GpSceneCheckKeys.level(lv)), isFalse)`；`233-241` 玩家/旁观侧 `root findsNothing` + 6 个 `level(lv) findsNothing` | `enabledOf` 对不存在的 key 会抛异常（**假红**，非断言失败）；用例名不再成立 | 用例改名「KP 场景检定块仍在但 6 档已删；玩家/旁观走另一块」；`225-226` **逐字保留**；228-231 换成①的 6 个 `findsNothing`；玩家/旁观侧 236-241 全部 **逐字保留**，另加 `quickPush`/`editor` 在玩家侧也 `findsNothing`；`242-243 GpSceneCheckPlKeys.root findsOneWidget` 逐字保留 |
| `p16_button_unify_test.dart:223-227` | `'gpScene': <Key>[ for (lv in [5,4,3,2,0,-1]) GpSceneCheckKeys.level(lv), GpSceneCheckKeys.quickPush, GpSceneCheckKeys.editor ],`（`_p16ButtonGroups()` 数据源） | 删 6 档后 `_expectUniform` / `_innerOverflows` / `getRect` 找不到 key → **脚本异常假红** | 只改数据源（等价改写，**不动任何断言**）：`'gpScene': <Key>[GpSceneCheckKeys.quickPush, GpSceneCheckKeys.editor],`；并新增一条纯函数用例：`expect(_p16ButtonGroups()['gpScene']!.length, 2);` + 6 个 level key `isNot(contains(...))` |
| `p16_button_unify_test.dart:583-598` | 用例名「gpScene 8 个按钮全 108×48，且恰好 2 列」；`_expectUniform(tester, 'gpScene 8 个按钮', keys, _kScene);`；`expect(lefts.length, 2, reason: 'gpScene 必须排成 2 列，实测列左边界 $lefts')` | keys 里 6 个找不到；只剩 2 按钮时列数语义变化 | 改名为「gpScene 保留 2 个按钮 108×48」；**尺寸常量 `_kScene` 逐字不动**；套用三件套①②③；`lefts.length == 2` 若新布局仍两列则**逐字不动**，若改为上下两行则等价换成 `tops.length == 2` 并保留「恰好 2 个位置」的强度 —— **不许删掉位置断言** |
| `p16_button_unify_test.dart:896-898` | 用例名「P16-1x[×$scale 字号] **6 档屏** × KP/玩家 共 12 格：按钮子树零 overflow」 | 「**6 档屏 = 6 种机型尺寸**」（899-906：`320×640 / 360×640 / 412×915 / 780×320 / 1280×800 / 1524×1016`），**不是 6 个检定档按钮** —— 勿误判、勿删用例 | **断言逻辑逐字不动**：935-944 textScaler 生效 + 钳回 1.0、947-951 `_innerOverflows` 逐组、953+ 整页异常只放行 `_kKnownP17`。唯一改动是 `223-227` 的数据源（同上），避免脚本异常假红。本期新增/改动固定尺寸控件须继续在这三档零 overflow（§3 全局） |
| `p10_t6_layout_test.dart:563-564` | `final level = tester.getRect(find.byKey(GpSceneCheckKeys.level(5))); expect(level.right, lessThanOrEqualTo(scene.right + 0.5)); expect(level.left, greaterThanOrEqualTo(scene.left - 0.5));`（注释「场景检定 6 档裁定按钮完整落在格子内」） | 删 6 档后 `getRect(level(5))` 找不到 → **抛异常假红** | 换成三件套① + 对 `quickPush`/`editor` 做原来的「右/左/下不越 `scene` 边」几何断言（把 `level` 换成两个保留按钮逐个断言）；`568+`「工具窄栏放单位按钮完整落在格子内」**逐字不动**（KP-1 移出单位后仍须可点不裁） |

#### B-3 KP 几何 — 场景检定栏与玩家信息栏叠放（`players.top > scene.bottom`、56:44 不再成立）

**`test/p10_t6_layout_test.dart:415-447`（C1 声明式树）**

- **原断言原文**（445-448）：
  ```dart
  expect(paths[RoomSlot.gpScene], <int>[83, 44, 26, 56],
      reason: '右列第一格 38/100 → 56/100');
  expect(paths[RoomSlot.gpPlayers], <int>[83, 44, 26, 44],
      reason: '右列第二格 30/100 → 44/100');
  ```
- **为什么会红**：叠放后两格共用同一父链、同 Rect，56:44 分高不再成立。
- **改写**（等价或更强）：418-434（DFS 顺序 8 槽位、`gpStatus`/`gpCombat` 不在、`gpKpLeft [17]`、`gpKpTools.first==83`、`gpMap.length==3`）、439-442（`gpKpTools [83,44,24]`、`gpMap [83,44,50]`、`gpPriv.length==3`）、449-450（`gpChat [83,46,1]`）、451-452（`gpStatus` 缺席）**全部逐字不动**；445-448 改为：
  ```dart
  expect(paths[RoomSlot.gpScene], paths[RoomSlot.gpPlayers],
      reason: '叠放：场景检定与玩家信息必须是同一格的两层');
  expect(paths[RoomSlot.gpScene]!.length, 4);
  ```

**`test/p10_t6_layout_test.dart:498-562`（C3 实测几何）**

- **原断言原文**（528-534）：
  ```dart
  expect(players.top, greaterThan(scene.bottom),
      reason: '$label 右列应是「场景在上、玩家在下」两格');
  expect(players.bottom, moreOrLessEquals(map.bottom, epsilon: 0.6),
      reason: '$label 右列底端必须与素材图底端对齐（不留空带）');
  expect(scene.top, moreOrLessEquals(map.top, epsilon: 0.6));
  expect(scene.height / players.height, closeTo(56 / 44, 0.02),
      reason: '$label 右列 38:30 应等比放大成 56:44');
  ```
- **改写**（比原来更强：原来只有 1 条 top 关系 + 1 条比例，改成 4 条边全等 + 等宽高 + 保留 bottom 对齐）：
  ```dart
  // 两格 Rect 逐边相等（叠放，不是上下分栏）
  expect(players.left,   moreOrLessEquals(scene.left,   epsilon: 0.6));
  expect(players.top,    moreOrLessEquals(scene.top,    epsilon: 0.6));
  expect(players.right,  moreOrLessEquals(scene.right,  epsilon: 0.6));
  expect(players.bottom, moreOrLessEquals(scene.bottom, epsilon: 0.6),
      reason: '$label 叠放：两格 Rect 逐边相等');
  // 叠放层 bottom == map.bottom（530 逐字保留）
  expect(players.bottom, moreOrLessEquals(map.bottom, epsilon: 0.6),
      reason: '$label 叠放层底端必须与素材图底端对齐（不留空带）');
  expect(scene.top, moreOrLessEquals(map.top, epsilon: 0.6));   // 532 逐字保留
  // 533 的 56:44 比例 → 换成等宽高（同样强，且符合叠放语义）
  expect(scene.width,  moreOrLessEquals(players.width,  epsilon: 0.6));
  expect(scene.height, moreOrLessEquals(players.height, epsilon: 0.6));
  ```
- 498-521（顶边对齐、缝隙同源、底部三块等高）、522-526（`gpStatus`/`gpCombat` `findsNothing`）、536-551（中间大块最大面积 / 宽度口径）、553-562（四个窄栏无横向滚动）**全部逐字不动**。
- `room_ui_wiring_test.dart:93-95` 见 A-8，**逐字不动**。

---

## 3. 本期必须新增的回归用例清单（按需求编号）

> 以下均为**新增**，不得替换 A 组任何既有断言；命名建议带需求编号，便于反向证伪定位。

### KP-4（P0）· `opposedDeclaredLevelSpec → opposedAttackResolve` declared 合成链路

- **零覆盖证据（实测）**：Grep `declaredLevel|declaredSpec|opposedDeclared` 于 `test/` → **No matches found**（精确零命中）。唯一含 `declared` 的是 `test/room_ui_permission_test.dart:518-522` 的局部变量 `Set<String> declared = scanAnchors().keys.toSet();`（静态锚点集合，与对抗检定无关，**勿误当作已有覆盖**）。
- **源码链路锚点**：`lib/domain/room_model_actions_combat.dart:1553`（`opposedDeclaredLevelSpec` 定义，六档 `base/roll` 表 1560-1607）、`:1611-1619`（`checkOpposed` 中 `jsTruthy(p['attack']) || jsTruthy(p['cancel'])` → `opposedAttackResolve`）、`:2135`（`opposedAttackResolve` 定义）、`:2199-2205`（「怪物/NPC 防守方由 KP 判定检定等级」注释 + `final declaredSpec = opposedDeclaredLevelSpec(asMap(p['defender'])['level']);` + `final declared = declaredSpec['ok'] == true && asMap(p['defender'])['side'] != 'pc';`）。
- **必须新增三类用例**：
  1. **怪物防守 value 生效**：`defender.side != 'pc'` 且 `level ∈ {5,4,3,2,0,-1}` → 走 declared 分支；逐档断言 `base`（100/100/100/100/1/1）、`roll`（1/20/50/51/2/96）合成出的防守 `value`，以及结果载荷里 `declaredLevel` 存在且等于入参 level；断言结果与 `oracle_*` 同口径的 `SendPlan` 结构一致（不新增/删字段）。
  2. **玩家防守等价（非怪物路径逐字不动）**：`defender.side == 'pc'`、`level` 缺键、`level` 非法（`null` / `1.5` / `99`）→ `declared == false`，回落 `resolveActorSkill` 旧路径；用与 `oracle_*` 相同 fixture 逐字段断言 `SendPlan` 与旧行为**完全一致**（不许调期望值，H4）。
  3. **六档等级旧行为不回归**：把 1553-1608 的六档 `base/roll` 映射逐档钉死，并断言非法值返回 `{ok:false, reason:'…'}` 且 `opposedAttackResolve` 回落原路径、发同样的系统提示。
  4. **链入口**：`checkOpposed` 1617-1619 的 `attack/cancel → opposedAttackResolve` 分派必须有独立用例，防止「合成逻辑写了但没接进主链」。

### KP-6a · dock→folded 翻档失焦 / 输入法收起 / 技能名回退

- 1280×800 档，用 `viewInsets` 模拟键盘（`tester.view.viewInsets` / `MediaQuery` 覆写 bottom ≈300），`tester.enterText` 复现。
- 断言：翻档后 `primaryFocus` 仍是同一 `TextField`、`controller.text` 完整保留（技能名不回退）、可**连续 `enterText` 追加**、`viewInsets.bottom` 未收起；dock↔folded 来回切换两次仍保持。
- **必须断言「焦点保持」而非仅「能点」**，否则用 `ClipRect` 硬裁蒙混过关（违反 H5）。
- 关联源码锚点：`lib/ui/room/sheets/sheet_chat_composer.dart:154-168`（P17 KP-5 注释 + `resizeToAvoidBottomInset: true`）。

### KP-5 · 场景检定栏与玩家信息栏叠放

- 两格 `Rect` 逐边相等（4 条边）、叠放层 `bottom == map.bottom`（见 B-3 改写）。
- **新增**：收起/展开切换后场景检定栏输入框 `findsOneWidget` 且 `enterText` 生效、焦点不丢。

### PV-1a · 玩家侧遮罩广播（seq diff）

| # | 用例 | 断言要点 |
|---|---|---|
| 1 | seq diff 逐条播报（**含自己发的**） | 构造 N 条新 seq，遮罩按 seq 顺序逐条出现；`it.seat == mySeat` 的那条也必须播（不许被「自己发的不闪」旧口径过滤掉） |
| 2 | 首次不弹历史 | 冷启动 / 首次订阅 `lastSeq == null` → 只建立基线、零条播报 |
| 3 | 一次 >6 条视为全量同步不刷屏 | 单次 diff > 6 → 只更新基线，播报次数 ≤ 1（或仅一条汇总），断言不出现 N 条遮罩 |
| 4 | 命中测试穿透 | 遮罩覆盖区按钮仍可点：`tester.tap` + `f.lastSent(...)` 断言发包成功；不许用整块 `IgnorePointer` 吃掉命中 |
| 5 | redacted 行不还原 | 遮罩文案对 `FeedKind.redacted` 只取 `text`，不解析、不还原结构化字段（与 `gp_feeds.dart:10`、`:710-711` 同口径） |

- 现有源码锚点（**不许破坏**）：`lib/ui/room/view/feed_view.dart:103 collectFeeds(state, {limit = 120})`；`gp_feeds.dart:111`（注释「不再用全局 seq 差值猜『是不是补拉』」+ `syncEpoch` 世代复位）、`:196`（末条 seq）、`:288`（同类注释）、`:304/:431`（collectFeeds 调用点）、`:516`（`now.last.seq != before.last.seq` 跟随判据）。本期新增广播须**保留 `syncEpoch` 语义**，否则用例 2「首次不弹历史」会红。

### PV-3 · 全屏自动实时

- 打开全屏后 `scroll.position.pixels` `closeTo(maxScrollExtent, 1.0)`（沿用 `p10_t7_c_feeds_test.dart:152-157` 口径，**逐字不动**）。
- **用户主动上滚不抢位置（P0-06 保持）**：`drag` 上滚后追加新消息，`pixels` 不被拉回底部（不许改成「永远强制贴底」）。
- **打开期间新消息实时追加**：`f.kpSession.pumpPlans(...)` 追加后 `collectFeeds(...).length` 增长且新行 `GpFeedsKeys.row(seq)` `findsOneWidget`；参照 `gp_feeds.dart:407`（全屏同样 `scrollable: true`）与 `:434`（`GpFeedsKeys.liveBody`）。

### GL-1 · 全局推进冷却

- 500ms 内重复点击**不触发第二次权威结算**：注入时钟 `nowMs`，同一 key 第二次 `throttle` `isFalse`，`now += 499` 仍 `isFalse`，`now += 1` `isTrue`；并断言第二次点击**没有产生第二个权威结算 `SendPlan`**（不能只测 `throttle` 返回值）。
- 冷却结束后合法点击不被吞：`now += 500` 后点击确实发出结算计划。
- **不许改** A-2 的两处 400ms 旧窗口断言；新用例走调用点新传的 500ms 参数。

### KP-3 · 三按钮等宽

- `tester.getSize` 实测三个 tab 的**宽与高两两完全相等，容差 0**：
  `expect(a.width, equals(b.width)); expect(b.width, equals(c.width)); expect(a.height, equals(b.height)); expect(b.height, equals(c.height));`
- 不许用 `closeTo(..., 1.0)` / `moreOrLessEquals` 放水；注意与 `p16_button_unify_test.dart` 的 `_expectUniform`（108×48 尺寸族）是两条不同用例，都要保留。

### 全局 · 固定尺寸控件 textScaler 1.3 / 1.5 / 2.0 零 RenderFlex overflow

- 复用 `p16_button_unify_test.dart:894-960` 的口径：`FlutterError.onError` 收整页异常、`_innerOverflows` 逐组查内部 Row、只放行登记的 `_kKnownP17` 已知项 —— **不得扩大「已知项」放行范围**。
- 每条新用例必须同时断言「字号真的生效」（工具栏槽位 `MediaQuery.of(ctx).textScaler.scale(13) ≈ 13*scale`）与「按钮子树被钳回 1.0」（`≈ 13`），避免「测了个假的大字体」自欺（见 935-944）。
- 修法**只用** `MediaQuery.withClampedTextScaling(maxScaleFactor: 1.0)` 包该控件子树（H5）；禁 `ClipRect` 硬裁、禁抬到页面/Theme 层。

---

## 4. 反向证伪计划（改坏哪一行 → 哪条用例必须变红）

| # | 修复点 | 改坏哪一行 | 必须变红的用例 | 预期失败形态 |
|---|---|---|---|---|
| F1 | **KP-4 declared 分支** | `lib/domain/room_model_actions_combat.dart:2205`：把 `final declared = declaredSpec['ok'] == true && asMap(p['defender'])['side'] != 'pc';` 改成 `final declared = false;`（或把 2203 换成 `final declaredSpec = <String, Object?>{'ok': false};`） | §3 KP-4 用例 1「怪物防守 value 生效」+ 用例 4「链入口」 | `Expected: ... Actual: ...`（防守 `value` 回落旧路径 / 缺 `declaredLevel`），**不得**是编译错误 |
| F2 | **KP-6a Scaffold resize** | `lib/ui/room/sheets/sheet_chat_composer.dart:168`：`resizeToAvoidBottomInset: true` → `false`（或删掉该参数） | §3 KP-6a「1280×800 + viewInsets 键盘 + dock→folded 翻档 + enterText 连续输入」 | 焦点/文本断言失败（`Expected: '侦查' Actual: ''` 或 `primaryFocus` 为 null）。若冒出 `RenderFlex overflowed` 要区分是**真回归**还是脚本造错场景 |
| F3 | **PV-1a seq diff** | 本期新增实现里的三条守卫之一：①「首次不弹历史」的 `if (lastSeq == null) { baseline = ...; return; }` 改成不建基线仍弹；②「`diff.length > 6` 全量同步」守卫改成不设上限；③「含自己发的」把 `it.seat == mySeat` 过滤掉。**具体行号待工程师实现后按符号名回填**（现源码 `gp_feeds.dart:111` 明确「不再用全局 seq 差值猜补拉」，本期广播属新增能力，勿误改现有 `syncEpoch` 复位语义） | §3 PV-1a 用例 1/2/3 分别对应 | 播报条数 / 顺序 / 可点性的断言失败 |

### 驱动脚本必须自检（本项目第一版证伪驱动曾出现 6 处「脚本自身报错造成的假红」）

1. 每轮先跑**未改坏**基线，记录 `rc=0` 与被改文件的 `sha256sum`（改坏前哈希 **H0**）。
2. 用**精确字符串替换**改坏单行，替换前后校验「命中次数 == 1」，否则立即中止（替换错位 / 改错文件会造成假红）。
3. 跑指定用例，捕获 stdout/stderr 与 rc；「红」必须**同时满足**：
   - `rc != 0`；
   - 日志含 `Some tests failed` 或 `Expected: ... Actual: ...` 断言失败标记；
   - 日志**不含** `Exception`、`PathExistsException`、`CompileError`、`Error:`、`Bad state`、`No element`、`Null check operator`、`SocketException`、`Permission denied` 等**脚本/环境异常**；
   - 命令仍带 `source /d/dev/env.sh` + `NO_PROXY=127.0.0.1,localhost,::1` + 逐文件 `-j 1` + 轮换 build 缓存，避免把环境坑当回归。
4. 恢复源码：逐字节 `cp` 回备份，`cmp -s` + `sha256sum` 验证与 H0 一致（**H2 == H0**），重跑该用例必须 `rc=0`。
5. 若第 3 步出现脚本异常 → 判**证伪无效**，修驱动后重做，**不得**计入「修复有效」结论。
6. 留三态哈希证据 **H0（改坏前）/ H1（改坏后）/ H2（恢复后）**，且 H0 == H2；`pubspec.lock` 同样恢复并验证 `fa69e596…` 前缀 + 82 处 `pub.dev`。
7. 证伪脚本本身放**工作区**（`C:/Users/60965/WorkBuddy/2026-11-08-13-25-14/`），不要落进源码工程，避免污染交付。

---

## 5. 风险与已知坑

### 5.1 环境（实测）

| 坑 | 实测证据 / 处置 |
|---|---|
| `flutter`/`dart` 找不到 | 必须先 `source /d/dev/env.sh`（内含 `PUB_HOSTED_URL=https://pub.flutter-io.cn`，正是 lock 被改写的原因）。本次 Flutter 3.47.9 / Dart 3.13.7 |
| `HTTP_PROXY` 让 flutter_tester localhost WebSocket 假红 | 所有 `flutter test` **必须**带 `NO_PROXY=127.0.0.1,localhost,::1`。`p10_t7_c_feeds_test.dart:17-18` 文件头注释亦写明此要求 |
| `PathExistsException: ...cache.dill.track.dill errno=183` | 逐文件 `-j 1` 串行 + 每个文件开跑前 `mv` 轮换 `build/{test_cache,unit_test_assets,native_assets}`。本次 18 文件零碰撞 |
| `build` 不能是 junction | 实测 `Attributes=Directory` / `LinkType` 空 / `IsReparsePoint=False` / `fsutil reparsepoint query` 4390「不是重分析点」→ 实目录。⚠️ PowerShell `Get-Item` 的 `Target` 字段会显示一个解析路径（`C:\WorkBuddy\WorkBuddy\...`），但**不是** junction 判据，别据此误判 |
| 命令授权 | 一律**前台 + `dangerouslyDisableSandbox: true`**；`run_in_background` 不继承授权会 Permission denied。本次 4 次前台批跑全部成功 |
| PowerShell 工具 | 禁止 `cmd /c`（安全策略直接拦截）。查 junction 用纯 PowerShell：`Get-Item -Force` / `[IO.FileAttributes]::ReparsePoint` / 直调 `fsutil.exe` |

### 5.2 `pubspec.lock` 恢复前后哈希证据（★ 比任务描述更严重）

**跑前备份**：`sha256 = fa69e59604415960b7449e0b5827fb5ec7eec0926a607d6078edca176504d86c`，19956 字节，82 处 `https://pub.dev`，0 处镜像，`android_file_picker 2.1.5` / `sha256 04c1306…`。

**`flutter test` 自动 pub get 的改写范围**（实测，与「只改 82 处 URL、版本号/sha256 不变」的预期**不符**）：

| 项 | 恢复前（被污染） | 恢复后 |
|---|---|---|
| 文件 sha256 | `7def6376959f5c9d882486b8e0fb0a352c2cc44db735b221ab53523b4c168fc0` | `fa69e59604415960b7449e0b5827fb5ec7eec0926a607d6078edca176504d86c` |
| `https://pub.dev` | 0 处 | **82 处** |
| `pub.flutter-io.cn` | 82 处 | **0 处** |
| `android_file_picker` version | `2.1.6` | **`2.1.5`** |
| `android_file_picker` sha256 | `e7e02f9b…` | **`04c1306eda42c23ecbf449c909f4fa05c5e66fc48cf5f994d8d08b9d45e5396b`** |
| 与原始 diff | **334 行**（含 sha256 与 version 变化，`Changed 82 dependencies!`） | `cmp -s: PASS 逐字节一致` |

- ⚠️ **必须逐字节 `cp` 恢复**，不能只做 URL 字符串替换 —— 那样会漏掉版本号和 sha256，交付的 lock 仍是脏的。
- 任务所述「sha256 前缀 `FA69E596…`」是**文件哈希**的十六进制大写写法；`sha256sum` 实际输出小写 `fa69e596…`，是同一个哈希。`grep "FA69E596"` 在 lock **内容**里 0 命中属正常（那是文件哈希，不是内容字符串），不要据此判定恢复失败。
- 版本号未动：`pubspec.yaml:19` = `2.33.0+103`、`lib/app_version.dart:15/18` = `2.33.0` / `103`。
- 备份与 18 份日志留档于工作区 `.qa_baseline_tmp/`。

### 5.3 全仓 NUL 扫描结果

扫描口径：`p.read_bytes().count(b"\x00")`，全仓 39876 个文件（含构建产物）。

| 口径 | 文件数 | 含 NUL | 结论 |
|---|---:|---:|---|
| `lib/`（全部源码与资源） | 214 | **0** | ✅ |
| `test/`（全部测试） | 194 | **0** | ✅ |
| 源码 + 文档 + 配置文本类（排除所有 `build*` / VCS 目录） | 589 | **5** | ⚠️ 见下 |
| 全仓所有文件（机械口径） | 39876 | 3843 | 二进制天然含 NUL，**不可作为源码卫生判据** |

- 那 5 个「文本类含 NUL」**全部是 Gradle 二进制锁文件**（扩展名恰好叫 `.lock`，易被文本白名单误收）：
  `android/.gradle/buildOutputCleanup/buildOutputCleanup.lock`(6)、`android/.gradle/noVersion/buildLogic.lock`(8)、`android/.gradle/9.3.1/checksums/checksums.lock`(6)、`android/.gradle/9.3.1/executionHistory/executionHistory.lock`(6)、`android/.gradle/9.3.1/fileHashes/fileHashes.lock`(6)。
  **不是** `pubspec.lock`（后者是 YAML 文本，NUL=0），也不是源码。不要去删这些运行时锁文件。
- 其余 3838 个含 NUL 文件均为二进制/构建产物：4 个 APK（`dice-realm-v2.29.0~v2.32.0.apk`，各 ~70MB、各约 9.6M 个 NUL）、`MaterialIcons-Regular.otf` / `CupertinoIcons.ttf`、shader `.frag`、`NOTICES.Z`、`*.cache.dill.track.dill`（~70MB）等，全部集中在工程里既有的 `build_stale_*` / `build_old_*` / `build_locked_*` 历史目录 —— 这也印证了 `PathExistsException` 的成因。
- **最终判定**：所有 `.dart` / 测试 / 文档 / `pubspec.lock` 等文本源码 **NUL 全 0**；若有人机械套「全仓全部文件 NUL=0」会得到 FAIL，属口径错误，不是源码污染。

### 5.4 其它源码事实（避免误改）

- `kRoomPolicy.length == 62` 被 3 处测试钉死；源码注释里的「61」已过时（位置见 A-3）。**严禁按注释改成 61**。
- `oracle_*` 共 9 个文件（8 测试 + `test/support/oracle.dart`），逐字节比对旧版 JS，不许动、不许调期望值。
- `test/` 中 `declaredLevel|declaredSpec|opposedDeclared` 精确零命中；唯一 `declared` 是 `room_ui_permission_test.dart:518-522` 的局部集合变量，与 KP-4 无关。
- `p16_button_unify_test.dart:896` 的「6 档屏」= 6 种机型尺寸，**不是** 6 个检定档按钮（易误判点，见 B-2 表）。
- `room_ui_wiring_test.dart:93-95` 是槽位存在性断言，**不是**几何断言（见 A-8）；全库 KP 几何断言只有 `p10_t6_layout_test.dart:528/530/533` 三处。

### 5.5 只读声明与副作用清单

- 本任务**未写入/修改任何 `.dart`、测试文件、`pubspec.yaml`、`gradle.properties`**；`pubspec.lock` 仅在 `flutter test` 自动改写后**逐字节恢复**到原始（`cmp -s` + sha256 双证据）。
- 唯一文件系统副作用：按任务要求把 `build/` 下 3 个缓存子目录**重命名轮换**（`mv`，**未删除任何文件**，副本保留在 `build/.qa_rot/`，共 54 项）；工作区新建 `docs/` 与 `.qa_baseline_tmp/`（备份 + 18 份日志）。
- 未出包、未改版本号、未改既有测试断言。

---

## 附录 A · 与架构设计文档 `docs/p11_incremental_design.md` 的对账补充

> 触发：架构师（software-architect）在基线报告回传后同步了 `§2.1 / §7.4 / §5.5 / §0.4 R1 / §0.5 R2`。
> 本附录为**只读核实后的增量修订**：不改动 §1–§5 的任何既有结论（基线表数字、A/B 组分组、368 用例全绿、`pubspec.lock` 恢复证据均不变），只补齐遗漏项、强化改写口径、校准 KP-4 验收口径。
> 核实方式：逐行 Read 源码/测试 + Grep，未跑测试（源码仍未改动，基线无需重跑）。

### A.1 补入 A 组「必须逐字不动」：`test/p10_t6_layout_test.dart:298-381`

原报告 A-1 只覆盖了 `p16_button_unify_test.dart:456-491` 的**纯函数**契约，遗漏了 widget 层反孤行契约。实测 B1「骰子条整齐无孤行」全文须逐字保留：

```dart
expect(_rowCount(rects), lessThanOrEqualTo(4), ...);                    // :327
// :337-354 按 centerY 阈值 6.0 分组（阈值是 P17 C-3 实测口径，不许改回 1.0）
expect(rowCounts.every((int n) => n >= 2), isTrue,
    reason: '仍有孤行，实测每行按钮数 $rowCounts');                       // :355-356
expect(peers, greaterThanOrEqualTo(1), reason: '战技仍是孤零零一行');    // :365-366
// :368-379 所有按钮四边不越 RoomKeys.gpDiceBar 外框（逐边 4 条）
expect(tester.takeException(), isNull);                                  // :380
```

与架构 §5.5「每行 ≥2、无孤行、4 行 = 4/3/3/3」同源；与 `diceBalancedRowSizes(9,3/4)` 纯函数契约构成**双层**不变量，任一层都不许放宽。

### A.2 「是缺口，不是会红项」：`test/p10_t7_c_feeds_test.dart:294-403`

该 group 现有 2 个用例：③ 全屏打开时注入新消息 → 弹层内实时出现该行（296-339）、④ 全屏内无重复/陈旧行 + 关闭后主栏仍正常（341-402）。实测**两处都没有** `scroll.position.pixels` / `maxScrollExtent` 断言。

- 所以本报告 §3 PV-3 的「打开全屏后 `pixels ≈ maxScrollExtent`」应定位为**在该 group 内补强**（架构 §5.5 第 2 点同口径），**不是**既有断言会红。
- 基线 +10 中这两条已绿，验收时勿把它们误列进「本期会红」计分。

### A.3 更强或等价改写的补强口径（采纳架构 §7.4）

**B-1（GL-2a「最新 4 条」文案）** —— 在 `findsNothing` + `collectFeeds > 4` 之外追加常量不变量（更严）：

```dart
expect(RoomTheme.feedCap, 120);   // lib/ui/room/room_theme.dart:30
expect(RoomTheme.chatCap, 60);    // :31
expect(collectFeeds(state).length, lessThanOrEqualTo(120));
```

`test/room_view_test.dart:701-702` **已有**这两条逐字断言，改写时应**保留/复用**，不要重复新建、更不要因为「删文案」顺手删掉。

**B-3（KP-5 叠放几何）** —— 在本报告「四边逐边相等 + `bottom == map.bottom` + 等宽高」之外追加：

```dart
expect(sceneRect.bottom, closeTo(mapRect.bottom, 1));      // 双底端对齐（scene & players 都要）
expect(sceneRect.height, greaterThan(prevSceneHeight));    // 拉长：正向断言
// 收起态仍保留场景检定栏（不卸载）
expect(find.byKey(GpSceneCheckKeys.modeSkill), findsOneWidget);  // gp_scene_check_kp.dart:142/289 已存在
expect(find.byKey(GpSceneCheckKeys.root), findsOneWidget);
```

本报告 §3 KP-5 的「收起后场景检定栏可输入」据此补上具体 key 口径。

### A.4 ★ 删 6 档的假红防护（对本报告 B-2 三件套①的修订）

`GpSceneCheckKeys.level(int)` 是**被测源码自己的 static 工厂**（`lib/ui/room/widgets/gp_scene_check_kp.dart:149-150`，返回 `ValueKey<String>('gpSceneCheckKp/level/$level')`）。若工程师删 6 档时**连带删掉该工厂**，本报告 B-2 的 `find.byKey(GpSceneCheckKeys.level(lv)), findsNothing` 会**编译失败** —— 属 §4 反复强调必须排除的「脚本异常假红」，不是断言失败。

因此三件套①改为**硬编码 ValueKey**，不依赖被测源码常量（采纳架构 §7.4 模板 C）：

```dart
for (final int lv in <int>[5, 4, 3, 2, 0, -1]) {
  expect(find.byKey(ValueKey<String>('gpSceneCheckKp/level/$lv')), findsNothing,
      reason: '删 6 档后第 $lv 档按钮不得再渲染');
}
// 追加「四档检定方式仍在」的正向断言
for (final m in kKpSceneModes) {
  expect(find.byKey(GpSceneCheckKeys.mode(m.value)), findsOneWidget);
}
```

已核实存在：`kKpSceneModes`（`gp_scene_check_kp.dart:96`）、`GpSceneCheckKeys.mode(String)`（`:145-146`）、`GpSceneCheckKeys.root/quickPush/editor`（`:128-131`）、`modeSkill`（`:142`）。

### A.5 架构 §7.4 模板中三处不可照抄的细节（否则编译失败 / 口径漂移）

| 模板写法 | 实测事实 | 施工口径 |
|---|---|---|
| `GpSceneCheckKpKeys.root`（模板 A） | 全库 Grep `GpSceneCheckKpKeys` **零命中**；实际类名是 `GpSceneCheckKeys`（`gp_scene_check_kp.dart:128` 起） | 换成 `GpSceneCheckKeys.root` |
| `find.byKey(GpKpPlayersKeys.toggle)`（模板 A） | `GpKpPlayersKeys` 类存在（`gp_kp_players.dart:32`），但成员只有 `root / detail(seat) / board(seat) / avatar(seat)`（`:36-44`），**没有 `toggle`** | 按实现后的真实收起控件 key，或改为点 `GpKpPlayersKeys.root` |
| 模板 A「改前」块 `closeTo(map.bottom, 1)` / `closeTo(56 / 44, 0.05)` | 项目**实际原文**是 `moreOrLessEquals(map.bottom, epsilon: 0.6)` / `closeTo(56 / 44, 0.02)`（`p10_t6_layout_test.dart:530/533`） | 模板为示意；验收与反向证伪一律以本报告 §2 B-3 的实测原文为准 |

### A.6 ★ KP-4 验收口径校准（brief 与架构 §0.5 R2 的差异，必须两边都覆盖）

- 本报告 §3 KP-4 按任务 brief 写的是「`level` → declared 合成 `base/roll` → 防守 value」。
- 架构 §0.5 R2 的**本期实际改法**是「**有 value 就用 value**」，只改 `room_model_actions_combat.dart:2203-2205` 的 `declared` 判定一行，加 `hasValue` 前置优先级：
  ```dart
  final defSpec = asMap(p['defender']);
  final v = raFinite(defSpec['value']);
  final hasValue = v != null && v >= 1 && v <= 100 && v == v.roundToDouble();
  final declared = !hasValue && declaredSpec['ok'] == true && defSpec['side'] != 'pc';
  ```
  （`opposedDeclaredLevelSpec` 函数体、`checkOpposed` 通用分支、玩家路径、通用对抗全部逐字不动，`oracle_*` 零风险。）

- **因此 §3 KP-4 的三类新增用例必须同时覆盖两条路径**，否则会漏验本期核心行为：
  1. **新载荷**（`side != 'pc'` + 合法 `value` 1–100 整数）→ 直接用该 `value`，**不被 declared 的 `base`(100/1) 覆盖**；断言 `defender['value']` 等于入参。
  2. **旧载荷**（只有 `level`、无 `value`）→ 仍走 declared 六档兜底，`declaredSpec['base'] / 'roll'` 逐档钉死（100/1、1/20/50/51/2/96）。
  3. **非怪物/非法路径**（`side == 'pc'`、`level` 非法、`value` 非法）→ 非 declared 分支逐字不动，与 `oracle_*` 同口径。
- **§4 反向证伪 F1 相应补一条**：把 `!hasValue &&` 去掉（或令 `hasValue` 恒 false）→ 上述用例 1 必须变红；原 F1「`declared = false`」仍让用例 2 变红。**两条证伪都要做**，只做一条会漏掉本期主改动。
- 架构 §0.5 另确认：全库 Grep `declaredLevel|declaredSpec` 在 `oracle_*` 中零命中，与本报告 §3 的「`test/` 精确零命中」结论一致、互相印证。

### A.7 新增风险 R1：PV-1b 改 roles 会撞骰子条 9 项契约（补进 §5 与 §3）

**基线事实（已 Read 核实）**：
- `lib/domain/room_types.dart:308` = `'check.opposed': RoomPolicyEntry(<String>[RoomRole.kp], null)`。
- `lib/ui/room/widgets/gp_dice_bar.dart:432` = `if (gate.can('check.opposed'))`，`:434` 渲染 `RoomTap(key: RoomKeys.action('check.opposed'), label: '对抗', …)`；`:17/22` 注释明确「结构门控 `gate.can(op)` 不许叠加业务前置条件」。
- `board.self` 本版本仅 `lib/domain/room_model_actions_room.dart:646` 出现一次。

**风险链**：按 PV-1b 把 roles 改成 `[kp, player] + RoomConfirm.kp` → 玩家 `gate.can('check.opposed')` 由 false 变 true → 结构性多渲染一个「对抗」按钮 → 直接撞 A-1 / A.1 的 9 项契约与「每行 ≥2」反孤行断言，且玩家会看到不该用的 KP 裁定弹层。架构裁决要求 T04-W-B 在 `gp_dice_bar.dart:432` 叠 `&& isKp` 门控。

**纳入基线观察的判据**：改动后跑 `p10_t6_layout_test.dart` B1（298-381）与 `p16_button_unify_test.dart` P16-03（456-491）。若「玩家侧按钮数 / `diceBalancedRowSizes` 结果 / 骰子条行数」与本次基线（368 用例全绿时的实测 `rects`）不一致，**判为 `&& isKp` 门控没闭环，不是产品预期行为** —— 不得通过放宽断言变绿。
**建议新增回归用例**（归入 §3 PV-1b）：`p1` / `sp1` 视角下 `RoomKeys.action('check.opposed')` 仍 `findsNothing`，且 `GpDiceBar` 采样 keys 数量与基线一致；玩家主动对抗另起的独立 `ValueKey` 新按钮 `findsOneWidget` 且可点。

### A.8 §5.5 T05 新增测试文件清单（引用，不另建文件）

本报告 §3 的所有新增用例按需求编号归入架构已规划的 7 个文件，**不重复建文件**：

| 文件 | 承载本报告 §3 的用例 |
|---|---|
| `test/p11_kp4_opposed_value_test.dart` | KP-4 三类（含 A.6 两条路径） |
| `test/p11_kp6c_scene_push_results_test.dart` | 推送检定结果 N 条 |
| `test/p11_pv1a_optoast_tracker_test.dart` | PV-1a 六项判据 |
| `test/p11_pv3_fullscreen_tail_test.dart` | PV-3 全屏贴底（含 A.2 缺口） |
| `test/p11_pv1b_approval_test.dart` | PV-1b 审批四项（含 A.7） |
| `test/p11_kp1_remove_slot_test.dart` | KP-1 删槽四分支 |
| `test/p11_kp6a_focus_test.dart` | KP-6a 三档 textScaler + 键盘 |

### A.9 对账一致、无需变更的部分（逐条确认）

- `kRoomPolicy.length == 62` / `RoomEvt.values.length == 28` / `RoomIntent.values.length == 13` 逐字不变（本报告 A-3 / H3）✓
- `oracle_*` 逐字不动且必须全绿（A-7 / H4）✓
- `test/app_version_test.dart` **不在改写清单**：本报告基线表第 1 行仅记录 `+3` 通过，A/B 组均未列入；本期升版本到 2.34.0 后它靠正则从 pubspec 读出再比 `kAppVersion/kAppBuildNumber`，自动绿 —— **不要往里写死 `2.34.0`** ✓
- `test/p12_emoji_a_test.dart:150` 的 `Icons.refresh` 是分享面板「更新为当前版本」，与本期刷新按钮无关（A-6）✓
- `throttle` 默认仍 400ms、只改调用点传 500ms；`room_session_test.dart:339-357` / `room_ui_shell_test.dart:384-396` 应继续绿（A-2）✓
- `room_ui_feeds_test.dart:338-355`（`rows.last` 正序）逐字不动（A-4）✓
- `build` 实目录、`NO_PROXY`、逐文件 `-j 1` + 轮换缓存、`pubspec.lock` 逐字节恢复 —— 架构 §5.5 第 5 点「`pubspec.lock` 未被改写」需按本报告 §5.2 的实测理解：**会被 pub get 改写（含 version/sha256），跑完必须逐字节 `cp` 恢复并 `cmp -s` 验证**，不能假设「没改」。
