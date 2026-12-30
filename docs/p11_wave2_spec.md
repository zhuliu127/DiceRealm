# 骰境 TRPG 2.34.0 · Wave2 正式施工单（QA 独占）

> 主理人汇编。技术依据：`p11_qa_baseline.md`（18 文件 368 用例全绿的真实基线）、
> `dice-realm/docs/p11_incremental_design.md` v1.1、`p11_wave1_contract.md` §5.2/§5.3/§5.4。
> **本文档是 Wave2 派工的唯一依据**；Wave1 施工单里的 §5.3/§5.4 是它的摘录。

---

## 0.0 ★ 口径冲突裁定优先级（发生分歧时以此为准，不得回头照抄旧文档）

本期产生了 5 份文档，彼此有 4 处实质冲突。**优先级从高到低**：

| 级 | 文档 | 效力 |
|---|---|---|
| 1 | **`docs/p11_wave2_spec.md`（本文件）** | Wave2 施工的唯一依据；与下面任何文档冲突时以本文件为准 |
| 2 | `docs/p11_wave1_contract.md` §5.3 / §5.4（主理人已按磁盘事实核实并修正） | 会红清单与编译期引用的精确行号 |
| 3 | `docs/p11_qa_baseline.md` §1–§5 + 附录 A | 改动前 368 用例全绿的真实基线、A 组「逐字不动」清单 |
| 4 | `dice-realm/docs/p11_incremental_design.md` v1.1 | 架构与任务分解；其 §7.4 模板已被下方裁定 D 部分推翻 |
| 5 | 各 worker 回报里的行号 / 用例数 | **只作线索，不作依据**（已实测有 3 处报错，见下） |

**裁定 A — `structuralKpOnly` 改法**：**以本文件 §2.1 为准**（保留列表原样、只把玩家循环里 `check.opposed` 一条特判 `isTrue`），**推翻架构 v1.1 §7.4 模板 D**「把该 op 从列表删掉、旁观视角加回」。理由：该列表被 3 个循环共用（`:590` 玩家 / `:607` 旁观 / `:629` KP），实测旁观与 KP 两循环完全不受影响（W-B 的 `&& isKp` 门控保证 `findsNothing`/`findsOneWidget` 仍成立），删条目会连带改 3 处且有放宽风险。

**裁定 B — T-22 的 A/B 分组**：`test/room_ui_permission_test.dart:591` 归 **B 组（确定会红、按更强或等价改写）**，不是 A 组。QA 基线 §2 未收录该条，架构 v1.1 首次发现，主理人已按磁盘核实。

**裁定 C — 黄金 fixture 行号与用例数**：**以本文件 §2.3 为准**。T01 回报里的「`#202/#203/#725/#726`」是**用例编号不是文件行号**；`kFixtureSizes` 是 `room_model.json: 525` / `room_actions.json: 259`（T01 把两个数写反了）。且 **kp 那两条也要改 `confirm`**（T01 只报了 player 两条），因为 `needs()` 是纯权限表查询、不区分发起者。

**裁定 D — 六档常量删除后的口径**：QA 基线 §2 B-2 写的是「常量若保留则逐字不动；若删除则整段替换」—— W-A **已实际删除**，故走「删除」分支，且性质变为**编译期失败**（不是断言变红）。**以本文件 §3 的 13 处清单为准**，其中 `room_ui_kp_test.dart:68/69` 的 import show 两行最易漏。另 `KpSceneLevel` 数据类**裁决保留**（public 顶层、零引用、Dart 不报 unused），本期不清理、不阻塞。

**裁定 E — KP-3 等宽溢出**：W-B 首版 `equalWidth` 分支用 `SizedBox(width:w)` 箍住默认 `ActionChip`，实测左窄栏 1280dp → 内容区约 185dp → `w≈57.7dp`，而默认 chip 内容约 99dp ⇒ **1.0 基线即 RenderFlex overflow**。已派 W-B 返工（新增专用紧凑 chip + `FittedBox(scaleDown)`、默认分支逐字不动）。**Wave2 需实测四档 textScaler 零溢出 + 三 tab 宽高容差 0**；若仍溢出，判源码 Bug 反馈 W-B 修复，**不许放宽断言或删用例**。

**裁定 F — 「少一行」**：PV-2 只挪按钮不动骨架，代码算术不支持减行（9→10 后 per=3 档 `[3,3,2,2]` 总 5 行 +1、per=4 档持平）。**如实告知用户，不许包装成「已优化」**。`p10_t6_layout_test.dart:298-381` B1 反孤行双层不变量属 A 组逐字不动；若变红判布局坏了、修代码，不许改断言。

---

## 0. 准入条件（派发前主理人逐条核）

1. Wave0+Wave1 共 9 份回报全部到齐（T01、T02、T03、W-A~W-F）。
2. 每个改动/新增文件连续采样 sha256 稳定（无并发覆盖），NUL 扫描全 0。
3. `pubspec.lock` 仍是 `fa69e596…` / 82 处 `pub.dev` / 0 镜像（`cmp -s` PASS）。
4. 跨文件接口冻结表（施工单 §3 I1–I17）逐项在落盘源码里核实存在且签名一致：
   `showClueSheet<T>(BuildContext)`、`showPlayerOpposedRequestSheet<T>(BuildContext)`、
   `RoomOptoastWatcher()`（无参）、`pushOptoast` / `clearOptoasts` / `playersPanelCollapsed`、
   `FeedOptoastTracker.sync`、`RoomStackNode`、两个新 `ValueKey`。
5. **从 Wave1 回报里补齐 4 个待定名**（写进 §1 文件集后才能派发）：
   - W-E 新增的收起控件 key 名与类型（`GpKpPlayersKeys.*`）
   - W-F 新「递出」按钮的独立 `ValueKey` 字面量
   - W-D `FeedOptoastTracker` 最终接收的参数类型（`FeedItem` 还是轻量记录）
   - W-D `RoomNoticeKeys.optoast(int id)` 的实际命名

---

## 1. Wave2 独占文件集（只改这些，其它一律只读）

### 1.1 既有测试改写（6 个）
```
test/room_ui_permission_test.dart          # T-22 权限契约（§2.1）
test/p10_t6_room_fixes_test.dart           # 用例 4B（§2.2）
test/room_ui_kp_test.dart                  # 六档常量/工厂编译期引用（§3）
test/p16_button_unify_test.dart            # 六档 key 数据源 + 尺寸用例（§3）
test/qa_p5_priv_probe_test.dart            # 六档权限探针（§3）
test/p10_t6_layout_test.dart               # KP 叠放几何 + 六档几何（§4）
test/p10_t7_c_feeds_test.dart              # 「最新 4 条」文案 + 全屏贴底补强（§4）
```

### 1.2 黄金 fixture 改值（2 个，只改 expect）
```
test/fixtures/room_actions.json             # :9713-9728 / :9730-9745
test/fixtures/room_model.json               # :4689-4703 / :4705-4719
```

### 1.3 新增回归用例（7 个）
```
test/p11_kp4_opposed_value_test.dart        # KP-4 三条路径 + 链入口
test/p11_kp6c_scene_push_results_test.dart  # 推全体 M×N 条 result + M×N 条 check log
test/p11_pv1a_optoast_tracker_test.dart     # 遮罩六项判据
test/p11_pv3_fullscreen_tail_test.dart      # 全屏首帧贴底 + 上滚不抢位置
test/p11_pv1b_approval_test.dart            # 审批四项 + R1 门控
test/p11_kp1_remove_slot_test.dart          # 真删槽四分支
test/p11_kp6a_focus_test.dart               # 三档 textScaler + 键盘
```
**★ 不得重复建同名文件**：`test/p11_*` 已有 8 个历史文件（`p11_authz_ready_test.dart`、
`p11_fix2_sheet_test.dart`、`p11_fix_intent_test.dart`、`p11_lifecycle_test.dart`、
`p11_luck_push_test.dart`、`p11_misc_bug_test.dart`、`p11_overlay_test.dart`、
`p11_status_bar_test.dart`），全部只读、不许改。上面 7 个是**新文件名**，逐一确认不冲突。

### 1.4 明令不动
`test/app_version_test.dart`（零 diff，正则从 pubspec 读真值）、`oracle_*` 9 文件、
`test/fixtures/room_rules.json`、`test/room_equivalence_test.dart` 的 `kFixtureSizes`、
`test/p12_emoji_a_test.dart:150`、所有 `lib/**` 源码（Wave1 已定稿）、
`pubspec.yaml` / `lib/app_version.dart` / `pubspec.lock` / `gradle.properties`。

---

## 2. `check.opposed` 权限契约真变（B 组，更强或等价）

### 2.1 `test/room_ui_permission_test.dart`（T-22）

`structuralKpOnly`（`:574-577`）**保留原样不动**（仍含 `'check.opposed'`，注释可同步为
「gp_dice_bar：if (isKp && gate.can)」）。它被 3 个循环共用，实测：
- `:590-595` 玩家视角：`gate.can isFalse` 会红 → **只把 `check.opposed` 这一条特判 `isTrue`**；
  同循环的 `find.byKey(RoomKeys.action(op)), findsNothing` **逐字保留**（W-B 门控保证仍成立）。
- `:607-613` 旁观视角 `[...structuralKpOnly, 'combat.roll', 'aid.apply']`：spectator 的
  `gate.can('check.opposed')` 仍 false、`findsNothing` 仍成立 → **零改动**。
- `:629-635` KP 视角：`gate.can isTrue` + `findsOneWidget` 仍成立 → **零改动**。

新增正向断言：`find.byKey(RoomGamePage.playerOpposedKey), findsOneWidget`。
`:332` 锚点数 28 / `:353` `kRoomPolicy.length == 62` / `:361` 无锚点清单 / `:363` 铺满 62
**全部逐字不动**。禁止把 op 从列表删掉再「加回」、禁止 `findsOneWidget→findsWidgets`、
禁止改恒真、禁止 skip。

### 2.2 `test/p10_t6_room_fixes_test.dart:414-424` 用例 4B
`:423` `isFalse` → `isTrue`；`:422` `find.byKey(...), findsNothing` **逐字保留**；
用例标题「POLICY = [kp]」同步；**用例不删**，补一条权限正向断言。

### 2.3 黄金 fixture 4 条（只改 `expect` 的值）

| 文件:行号 | 用例 | 原 expect | 新 expect |
|---|---|---|---|
| `room_actions.json:9713-9728` | `A:needs:check.opposed:kp#202` | `{allowed:true, confirm:null}` | `{allowed:true, confirm:"kp"}` |
| `room_actions.json:9730-9745` | `A:needs:check.opposed:player#203` | `{allowed:false, confirm:null}` | `{allowed:true, confirm:"kp"}` |
| `room_model.json:4689-4703` | `N:check.opposed:kp#725` | `{allowed:true, confirm:null}` | `{allowed:true, confirm:"kp"}` |
| `room_model.json:4705-4719` | `N:check.opposed:player#726` | `{allowed:false, confirm:null}` | `{allowed:true, confirm:"kp"}` |

- **kp 那两条也要改 `confirm`**：`needs()` 是纯权限表查询、不区分发起者；参照
  `A:needs:madness.cure:kp#112`（`room_actions.json:8183`）与 `N:madness.cure:kp#635`
  （`room_model.json:3249`）的 `confirm:"kp"` 写法（**字符串**）。
- `spectator#204`（`:9747`）/ `#727`（`:4721`）期望 `allowed:false, confirm:null` **不变**。
- **★ 等价用例计数红线**：`test/room_equivalence_test.dart:33-38` 的 `kFixtureSizes` =
  `room_model.json: 525` / `room_actions.json: 259` / `room_rules.json: 455` /
  `room_sequences.json: 122`，逐字钉死。**只能改 `expect` 的值**，不许增删条目、
  不许改 `name`/`tag`/`fn`/`args`/`seed`。这些是 `needs()` 权限面用例，不是 `oracle_*` 契约。
- `expect` 必须与 T01 改后的 `kRoomPolicy` 实际行为一致（`room_equivalence_test.dart`
  逐条比对 Dart 输出），**不许为了变绿乱改期望**。

---

## 3. 六档符号删除 → `test/` 编译期引用（13 处，一处不漏）

W-A 已删除 `kSceneCheckLevels`、`kKpSceneLevels`、`GpSceneCheckKeys.level(int)` 工厂、
六档 `RoomTapTile` 循环（`roomTapWrap2` 由 8 变 2，仅剩「推送检定」「检定编辑器」）。
`KpSceneLevel` 数据类**裁决保留**（public 顶层、零引用、Dart 不报 unused），本期不清理。

**这批不是「断言变红」，是「符号不存在 → 编译失败」**。Wave1 阶段 `test/` 编译不过属预期，
Wave2 必须全部改完，否则全量回归起不来。

| 文件 | 行号 | Wave2 处置 |
|---|---|---|
| `room_ui_kp_test.dart` | `:68` / `:69` | **★ 最易漏**：从 import `show` 列表删掉 `kKpSceneLevels,` / `kSceneCheckLevels,`；`:70` `show sceneCheckStepPayload` **保留** |
| 同上 | `:731/:732/:733/:734` | `kSceneCheckLevels` 常量断言与 `kKpSceneLevels.length/[...].level` 整组（`:727-790`）替换为下面三件套 |
| 同上 | `:751` | `for (final lv in kSceneCheckLevels)` → `for (final int lv in <int>[5,4,3,2,0,-1])` |
| 同上 | `:776` | `find.byKey(GpSceneCheckKeys.level(lv))` → `find.byKey(ValueKey<String>('gpSceneCheckKp/level/$lv'))` |
| `p16_button_unify_test.dart` | `:225` | `:223-227` 数据源改 `<Key>[GpSceneCheckKeys.quickPush, GpSceneCheckKeys.editor]` + 新增 `expect(length, 2)` |
| 同上 | `:587` | `:583-598` 改硬编码 key；**`_kScene` 尺寸常量逐字不动**；`lefts.length==2` 若新布局仍两列则逐字不动，改上下两行则等价换 `tops.length==2`（**不许删位置断言**） |
| `qa_p5_priv_probe_test.dart` | `:229` | `enabledOf(tester, GpSceneCheckKeys.level(lv))` 对不存在 key 会抛异常（假红）→ 改 6 个硬编码 `findsNothing` |
| 同上 | `:239` | 改硬编码写法但**保持 `findsNothing` 强度**；`GpSceneCheckKeys.root` 的 `findsOneWidget` 保留；玩家/旁观侧 `:233-241` 逐字保留 |
| `p10_t6_layout_test.dart` | `:564` | `tester.getRect(find.byKey(GpSceneCheckKeys.level(5)))` → 换成对 `quickPush`/`editor` 逐个做原「右/左/下不越 `scene` 边」几何断言；`:568+` 工具窄栏断言逐字不动 |

**统一三件套**：① 6 个 `ValueKey<String>('gpSceneCheckKp/level/$lv')` 逐个 `findsNothing`
（比原来逐个 `findsOneWidget` 等价、方向相反）；② 新增正向断言 —— `kKpSceneModes` 四档 +
`GpSceneCheckKeys.mode(m.value)` 逐个 `findsOneWidget`、`quickPush`/`editor` `findsOneWidget`
且 `enabled isTrue`、网格 `width/height > 0` 且两个按钮四边不越框；
③ `sceneCheckStepPayload` 三键纯函数断言（`:736`）**保留**。

**★ 不许动**：`p16_button_unify_test.dart:896` 用例名「6 档屏」= **6 种机型尺寸**
（320×640/360×640/412×915/780×320/1280×800/1524×1016），不是 6 个检定档按钮；
`sceneTile = Size(108,48)` 尺寸断言；`:456-491` 骰子条 9 项纯函数契约；
`p10_t6_layout_test.dart:298-381` B1 反孤行（`_rowCount<=4`、centerY 阈值 6.0、
`every(n>=2)`、`peers>=1`、四边不越框、`takeException() isNull`）——**变红必须修代码，
不许改断言**；`p12_emoji_a_test.dart:150` 的 `Icons.refresh` 是分享面板「更新为当前版本」。

---

## 4. 行为真变的其它改写（更强或等价）

### 4.1 GL-2a「最新 4 条」文案（`p10_t7_c_feeds_test.dart:146-147`）

**★★ 编译期陷阱（与 §3 同类，主理人首版 spec 也踩了）**：W-C 已把
`GpFeedsKeys.latestHint` 常量**连同文案一起删除**（不留孤儿键），
`gp_feeds.dart:97-100` 注释明确说明。所以
`find.byKey(GpFeedsKeys.latestHint)` **编译失败**（符号不存在），不是断言变红。
原字面量从 `_gh_backup/lib/ui/room/widgets/gp_feeds.dart` 查得：
`ValueKey<String>('gpFeeds/latestHint')`。
**一律改用硬编码字面量**，不依赖已删符号、也不许把常量加回源码：

```dart
expect(find.byKey(const ValueKey<String>('gpFeeds/latestHint')), findsNothing,
    reason: 'GL-2a：误导文案与其 key 必须一并消失');
expect(find.text('最新 4 条'), findsNothing);
// 原有三个抓手逐字保留
expect(find.byKey(GpFeedsKeys.fullscreen), findsOneWidget);   // :148
expect(find.byKey(GpFeedsKeys.list), findsOneWidget);         // :149
expect(find.byKey(RoomKeys.gpChatInput), findsOneWidget);     // :150
// 复用 test/room_view_test.dart:701-702 已有的常量不变量（不要重复新建、更不要顺手删）
expect(RoomTheme.feedCap, 120);
expect(RoomTheme.chatCap, 60);
// 正向：删文案 ≠ 删数据
// ★ 该用例造的是 8 条 **chat**（_chat(...) + FeedPane.chat），所以断言 collectChats
//   而不是 collectFeeds（logs+dice 在该用例里恒为 0 条）。chatCap=60。
final chats = collectChats(f.stateOf(kHostSeat));
expect(chats.length, greaterThan(4));
expect(chats.length, lessThanOrEqualTo(60));
```
`collectChats` 本就在该文件 import 里；若改用 `collectFeeds` 需补 import，但**本用例必须用 collectChats**（chat pane，logs/dice 为空）。
`:152-157` 首帧贴底断言**逐字不动**；`:294-403` 是**缺口不是会红项**，在该 group
**补强**「打开全屏后 `pixels ≈ maxScrollExtent`」，别计进「会红」计分。
`p16_wave1_theme_test.dart:100-103` / `p16_button_unify_test.dart:781-791` 的
`Icons.refresh` / `feedCap` / `chatCap` 断言保持绿、逐字不动。

### 4.2 KP-5 叠放几何（`p10_t6_layout_test.dart`）
- `:415-447` 声明式树：`:418-434`（DFS 8 槽位、`gpStatus`/`gpCombat` 不在、`gpKpLeft [17]` 等）、
  `:439-442`（`gpKpTools [83,44,24]`、`gpMap [83,44,50]`）、`:449-450`、`:451-452`
  **全部逐字不动**；`:445-448` 的 56:44 分高改为：
  ```
  expect(paths[RoomSlot.gpScene], paths[RoomSlot.gpPlayers],
      reason: '叠放：场景检定与玩家信息必须是同一格的两层');
  expect(paths[RoomSlot.gpScene]!.length, 4);
  ```
- `:498-562` 实测几何：四边逐边相等（left/top/right/bottom 各一条 `moreOrLessEquals(..., epsilon:0.6)`）
  + `players.bottom == map.bottom` + `scene.top == map.top`（`:530`/`:532` 逐字保留）
  + `scene.bottom ≈ mapRect.bottom` + `scene.width == players.width` + `scene.height == players.height`
  + **正向** `sceneRect.height > prevSceneHeight`（拉长）
  + **正向** 收起后 `GpSceneCheckKeys.modeSkill` 与 `GpSceneCheckKeys.root` 仍 `findsOneWidget`（未卸载）。
  `:498-521`/`:522-526`/`:536-551`/`:553-562` **全部逐字不动**。
- `test/room_ui_wiring_test.dart:93-95` 是**槽位存在性**断言（不是几何），逐字不动。
- 全库 KP 几何断言只有 `:528/:530/:533` 三处，别漏也别多改。

---

## 5. 新增回归用例（7 个文件，逐项验收）

### 5.1 `p11_kp4_opposed_value_test.dart`（**P0，本链路无 oracle 覆盖**）
`test/` 中 `declaredLevel|declaredSpec|opposedDeclared` 精确零命中。必须覆盖**三条路径**：
1. **新载荷**：`defender.side != 'pc'` + 合法 `value` 1–100 整数 → 直接用该 value，
   **不被 declared 的 `base`(100/1) 覆盖**；断言 `defender['value']` 等于入参。
2. **旧载荷**：只有 `level`、无 `value` → 仍走 declared 六档兜底，
   `declaredSpec['base']/'roll'` 逐档钉死（成功四档 base=100/roll=51,50,20,1；
   失败档 base=1）。
3. **非怪物/非法路径**：`side=='pc'`、`level` 非法（`null`/`1.5`/`99`）、`value` 非法
   → 非 declared 分支逐字不动，与 `oracle_*` 同口径 fixture 逐字段比对 `SendPlan`。
4. **链入口**：`checkOpposed:1617-1619` 的 `attack/cancel → opposedAttackResolve` 分派独立用例。

### 5.2 `p11_kp6c_scene_push_results_test.dart`
推全体（`targetSeat=='*'`）产生 **M 步 × N 人** 条 result + 同数 `kind:'check'` PUBLIC log
+ 一次 sceneCheck 更新；每人技能值可不同（`skillBaseOf` 读角色卡）、撕卡玩家跳过；
断言**没有** for 循环调 `sceneCheckStep` 导致的 cursor 覆盖；原 `sys('KP 推送了场景检定…')` 摘要保留。

### 5.3 `p11_pv1a_optoast_tracker_test.dart`（六项判据）
① seq diff 逐条播报**含自己发出的**；② 首次冷启动只建基线、零条播报；
③ 一次 diff >6 视为全量同步、不刷屏；④ **命中测试穿透**（遮罩覆盖区按钮仍可点，
`tester.tap` + `f.lastSent(...)` 断言发包成功）；⑤ `redacted` 只取 text 不还原；
⑥ 排除 `chat`、40 字截断、`syncEpoch` 变化 reset。追加：D7 解耦 —— 记录栏 M×N 条
照出，遮罩层 flood 守卫独立生效，**不许削减记录条数**。

### 5.4 `p11_pv3_fullscreen_tail_test.dart`
打开全屏后 `scroll.position.pixels ≈ maxScrollExtent`（沿用
`p10_t7_c_feeds_test.dart:152-157` 口径）；**用户主动上滚不抢位置（P0-06 保持）**；
打开期间新消息实时追加且新行 `findsOneWidget`；私密栏/记录栏/聊天栏三条路径都覆盖。

### 5.5 `p11_pv1b_approval_test.dart`
① 玩家新按钮 `findsOneWidget` 且可点；② **R1 门控**：`p1`/`sp1` 视角下
`find.byKey(RoomKeys.action('check.opposed'))` 仍 `findsNothing`，`GpDiceBar` 采样 keys
数量与基线一致（不一致＝门控没闭环，**判源码 Bug，不许放宽断言**）；
③ 申请进 pending → KP 同意 → `auto:true` 自动检定 → PUBLIC log；
④ KP 拒绝 / 120s TTL / 重复提交去重；⑤ KP 自己发起 `seat==kHostSeat` 直接 applyAction、不弹待办。

### 5.6 `p11_kp1_remove_slot_test.dart`
真删槽（不是仅标记 `down`/`dead`）；同 base id 的多行动 `#n` 槽一并删；
`turn` 四分支（`i<turn`→`-1`、`i>turn`→不变、`i==turn`→`clamp(0,len-1)`、`round` 不变）；
删「末位+当前行动」不越界；`combat.set` 载荷带齐 `order`/`turn`/`round`；写一条 PUBLIC 记录。

### 5.7 `p11_kp6a_focus_test.dart`
1280×800 档用 `viewInsets` 模拟键盘（bottom≈300）+ `tester.enterText` 复现
「dock→folded 翻档导致失焦」；断言 `primaryFocus` 仍是同一 TextField、
`controller.text` 完整保留（技能名不回退「侦查」）、可**连续追加输入**、
dock↔folded 来回切换两次仍保持；三档 textScaler 1.3/1.5/2.0。
**★ 修法锚点是 `room_game_page.dart:428` 游戏页 Scaffold 的 `resizeToAvoidBottomInset`**，
不是 `sheet_chat_composer.dart:168`（那是聊天弹层、`true` 本来就对、逐字不动）。
必须断言「焦点保持」而非仅「能点」，否则 `ClipRect` 硬裁能蒙混过关。

### 5.8 全局：固定尺寸控件 textScaler 1.3/1.5/2.0 零 overflow
复用 `p16_button_unify_test.dart:894-960` 口径：`FlutterError.onError` 收整页异常、
`_innerOverflows` 逐组查内部 Row、**只放行已登记的 `_kKnownP17`**（不许扩大放行范围）；
每条同时断言「字号真的生效」`MediaQuery.of(ctx).textScaler.scale(13) ≈ 13*scale`
与「按钮子树被钳回 1.0」`≈ 13`，避免「测了个假的大字体」。

**★ 追加 KP-3 专项（裁定 E）**：在 1280×800 KP dock 档 pump `GpKpLeft`，对
`PanelTabs(equalWidth:true)` 的三个 tab 在 **1.0 / 1.3 / 1.5 / 2.0** 四档逐档断言：
① `tester.takeException()` 为 null、`_innerOverflows` 零命中（**1.0 基线也要过**，
W-B 首版正是在基线就溢出）；② `tester.getSize` 的 `width` 两两相等、`height` 两两相等
（**容差 0**，不许用 `closeTo`/`moreOrLessEquals` 放水）；③ 「NPC·怪物」文字完整可读
（`find.text('NPC·怪物')` 能命中，不许被 ellipsis 截断）；④ 默认分支
`equalWidth=false`（`gp_combat_list.dart:147-152`）渲染树与基线一致。
若溢出 → **判源码 Bug 反馈 W-B 修复，不许放宽断言或删用例**。

### 5.5 ★★ Wave1 落地后新发现的会红项（施工方回报，主理人已核磁盘确认）

> 这三组**不在** QA 基线、架构 v1.1、Wave1 施工单 §5.3/§5.4 的任何清单里，是 W-F / W-E 落盘后才浮现的。Wave2 必须一并处理，否则全量回归必红。

**（1）`act/scene.clue` 锚点撤回 → T-30 静态锚点表变化**（来源 W-F，主理人已核 `kFrozenNoAnchor`）
W-F 把递线索迁进 `showClueSheet` 后，原 `sheet_scene.dart:383` 的 `RoomKeys.action('scene.clue')` 锚点**整体移除**（连注释里的完整调用写法都收敛了），且新「递出」用独立 `ValueKey`。后果：
- `test/room_ui_permission_test.dart:332` `expect(table.length, 28)` → **27**（少 1 个 act 锚点）。
- 同文件 `:351-364` 的 `kFrozenNoAnchor`（`:174-214`，实测 34 条）需**新增 `'scene.clue'`**（字典序在 `'scene.check.step'` 与 `'scene.mode'` 之间，带一行注释说明「KP-7 迁入独立 ValueKey，链路与 POLICY 未动」）。
- `:363` `expect(noAnchor.length + table.length, 62)` 仍成立（35 + 27 = 62），**该断言逐字不动**；`:353` `kRoomPolicy.length == 62` **逐字不动**（POLICY 未增删，`scene.clue` 仍在 POLICY 里，只是不再挂 act 锚点）。
- **★ 这不是放宽**：断言强度不变（仍逐条钉死清单长度与并集铺满 62），只是清单内容随「UI 锚点迁移」这个真实行为变更同步。

**（2）`kDrawColors` 5 → 6**（来源 W-E）
KP-2 追加第 6 色 `#e67e22` 后：
- `test/room_view_test.dart:694` `expect(kDrawColors.length, 5)` → `6`，建议追加正向断言 `expect(kDrawColors[5], '#e67e22')` 与 `expect(RoomTheme.drawColor(5), '#e67e22')`。
- `test/room_ui_kp_test.dart:569` `expect(kDrawColors.length, 5)` → `6`；用例名「5 色切换」改「6 色」。
- 同文件 `:570-572` tap `GpKpToolsKeys.color(3)` 断言 `#3498db` **仍绿**（前 5 色顺序未动），建议**新增** tap `color(5)` → `toolColorIndex == 5` 且绘制色为 `#e67e22` 的正向断言。
- `test/room_view_test.dart:695-697` 用 `kDrawColors.last` / `.first` 动态取值，**仍绿、逐字不动**。

**（3）`p16_wave1_sheets_test.dart` 的递线索断言迁移**（来源 W-F）
- `:332` `field(tester, '线索目标座位', SceneSheetKeys.clueSeat, allowAll: true)` 在 `SceneSheet()` 内找 → 该控件已迁到 `ClueSheet`，**改为先打开 `showClueSheet` 再断言**（key 名 `SceneSheetKeys.clueSeat` 不变，仍逐字保留）。
- `:379-415`「KP-6 场景检定 p:p1 提交成裸 seat」用例的 `:381`/`:384`/`:407` `find.byKey(RoomKeys.action('scene.clue'))` → 现 **`findsNothing`**；改用 `SceneSheetKeys.clueSubmit`（值 `'sceneClue/submit'`）。**载荷断言必须保留**：`all['seat'] == '*'`、`p1['seat'] == 'p1'`（`*` 剥前缀逻辑未变，属等价或更强）。
- `:386`/`:409` 的 `f.lastSent(action: 'scene.clue')` **仍有效**（domain action 名未改，只是 UI 锚点换了 key），保持不动。
- `:340-353` 的源码门禁（`labelText: '目标座位'` isFalse / `UnitPickerField(` isTrue / `unitValueToSeat(` isTrue）**仍满足、逐字不动**。

**（5）★ `room_model.json` 的 `P:check.opposed#558` 漏改（第二批必补，否则全量必红）**
`room_model_core_test.dart:159` 的 `POLICY` 组直接返回 `kRoomPolicy[key]!.toJson()` 与 fixture 逐条比对；该用例期望仍是 `{'roles': ['kp'], 'confirm': null}`，而 T01 改后实际是 `{'roles': ['kp','player'], 'confirm': 'kp'}`。QA 第一批只改了 `N:check.opposed:kp#725` / `:player#726` 两条 **needs** 用例，漏了这条 **P:**（POLICY 定义）用例，且第一批未跑 `room_model_core_test.dart`。
- 处置：`test/fixtures/room_model.json` `cases[102]`（`P:check.opposed#558`）的 `expect` → `{"roles": ["kp","player"], "confirm": "kp"}`。**只改 expect 值**，`name`/`fn`/`args`/`seed`/`tag` 一字不动（`kFixtureSizes` 的 525 不许变）。
- 对照参照：`P:madness.cure#528`（`{'roles': ['player','kp'], 'confirm': 'kp'}`）、`P:sheet.healwound#563`、`P:aid.apply#564` 同形。
- **必须实跑验证**：`room_model_core_test.dart`（消费 P: 组）、`room_coverage_test.dart`（tags 覆盖）、`room_equivalence_test.dart`（525 条数）。`room_purity_test.dart` / `room_save_test.dart` 虽也加载该 fixture，但实测不含 `MconstMember`/`P:` 断言，不校验该组。

**（4）T03 三处自报偏差的裁定**（主理人已核磁盘，均**保留、不需返工**）
- **递线索按钮加 `if (isKp)`**：✅ **保留**。`scene.clue` 的 POLICY 本就是 `[kp]`，且题面「递线索按钮放在 KP 工具栏对抗右边」明确是 KP 侧；不加门控会给玩家凭空多一个按钮、改变按钮数基线。Wave2 断言按「KP 侧 `clueQuickKey findsOneWidget`、玩家侧 `findsNothing`」写。
- **`mainActions = [更多工具, 主动对抗]`**：✅ **保留**。PV-2 移除治疗、PV-1b 在原位补「主动对抗」，骨架未动。`treatKey` 常量保留但不再渲染（W-B 的 `gp_dice_bar.dart:449` 是唯一渲染点）。
- **`RoomGridSpec.of` 新增可选命名参数 `viewportShortSide`（默认 null → 与改前逐字等价）**：✅ **保留**。这是 KP-6a 修根因的最小手段（用不受 insets 压缩的 `screenSize.shortestSide`）。Wave2 写该纯函数用例时**不传该参数即旧语义**，五个档位阈值常量与判定式未动。
- T03 第二轮自查已自行修掉「与 W-E 重复实现收起标题行」的问题（`_playersStackCell`/`_playersHeader`/`playersPanelToggleKey` 全库零命中，`_bodyOf(gpPlayers)` 只剩 `return GpKpPlayers();`）。**Wave2 收起断言一律用 `GpKpPlayersKeys.collapseToggle`（`gp_kp_players.dart:46`，值 `'gpKpPlayers/collapseToggle'`）**。

---

## 6. 反向证伪计划（改坏 → 必须变红；驱动脚本自检）

| # | 改坏哪一行 | 必须变红 | 失败形态 |
|---|---|---|---|
| F1a | `room_model_actions_combat.dart:2204-2205` 去掉 `!hasValue &&`（或令 `hasValue` 恒 false） | §5.1 用例 1「新载荷 value 生效」 | `Expected: … Actual: …` 断言失败，**不得**是编译错误 |
| F1b | 同处 `declared` 改 `false` | §5.1 用例 2「旧载荷六档兜底」 | 同上；**两条证伪都要做**，只做一条会漏本期主改动 |
| F2 | `room_game_page.dart:363` 的 `resizeToAvoidBottomInset: false` 删掉/改回 true | §5.7 键盘+翻档用例 | 焦点/文本断言失败；若冒 `RenderFlex overflowed` 要区分真回归与脚本造错场景 |
| F3 | `FeedOptoastTracker` 三条守卫之一（首次基线 / flood 上限 / 含自己发的） | §5.3 用例 1/2/3 | 播报条数/顺序/可点性断言失败 |

**驱动脚本必须自检**（本项目第一版曾出现 6 处「脚本自身报错造成的假红」）：
1. 先跑未改坏基线，记 `rc=0` 与被改文件 sha256（**H0**）。
2. 精确字符串替换改坏单行，替换前后校验「命中次数 == 1」，否则立即中止。
3. 「红」必须**同时满足**：`rc != 0`、日志含 `Some tests failed` 或 `Expected: … Actual: …`、
   日志**不含** `Exception` / `PathExistsException` / `CompileError` / `Error:` / `Bad state` /
   `No element` / `Null check operator` / `SocketException` / `Permission denied`。
4. 恢复源码逐字节 `cp` 回备份，`cmp -s` + sha256 验证 **H2 == H0**，重跑该用例 `rc=0`。
5. 出现脚本异常 → 判**证伪无效**，修驱动后重做，不得计入「修复有效」。
6. 留三态哈希 H0/H1/H2 证据；`pubspec.lock` 同样恢复并验证。
7. 证伪脚本放**工作区**（`C:/Users/60965/WorkBuddy/2026-11-08-13-25-14/`），不落源码工程。

---

## 7. 环境纪律（★ 不照做会全假红 / 污染交付）

```bash
source /d/dev/env.sh                    # 必须先 source，否则 flutter/dart command not found
cd C:/Users/60965/WorkBuddy/2026-10-08-18-34-17/dice-realm
cp pubspec.lock /tmp/pubspec.lock.orig  # 跑测试前先备份
# 每个文件开跑前轮换缓存目录名（避开 PathExistsException errno=183）：
for d in test_cache unit_test_assets native_assets; do
  [ -e "build/$d" ] && mv "build/$d" "build/.qa_rot/${d}_<序号>"
done
NO_PROXY=127.0.0.1,localhost,::1 flutter test -j 1 test/<file>.dart
cp /tmp/pubspec.lock.orig pubspec.lock && cmp -s /tmp/pubspec.lock.orig pubspec.lock
```

- **所有 `flutter test` 必须带 `NO_PROXY=127.0.0.1,localhost,::1`**，否则 flutter_tester 的
  localhost WebSocket 假红（`WebSocketException: Invalid WebSocket upgrade request`）。
- **逐文件 `-j 1` 串行 + 每批前轮换 `build/{test_cache,unit_test_assets,native_assets}` 目录名**；
  一次性跑全库会撞 `PathExistsException ...cache.dill.track.dill errno=183`。
- `build` 必须是**实目录**，绝不能是 junction（junction 让 `Directory('build').existsSync()` 返回 false、
  native-assets 阶段必崩）。
- 命令**前台执行 + `dangerouslyDisableSandbox: true`**（`run_in_background` 不继承授权）。
- **★ `pubspec.lock` 一定会被 pub get 改写**：不只是 82 处 `pub.dev`→镜像 URL，
  还会把 `android_file_picker` 的 version `2.1.5→2.1.6` 与 sha256 一起改掉
  （实测 diff 334 行、`Changed 82 dependencies!`）。**必须逐字节 `cp` 恢复**，不能只做 URL 替换。
  恢复后核对文件 sha256 = `fa69e59604415960b7449e0b5827fb5ec7eec0926a607d6078edca176504d86c`
  （19956 B）、82 处 `pub.dev`、0 处镜像、`cmp -s` PASS。注意 `fa69e596…` 是**文件哈希**
  不是 lock 内容字符串，`grep "FA69E596"` 在内容里 0 命中属正常。
- 全仓 NUL 扫描口径：`lib/` 214 文件、`test/` 194 文件应全 0；文本类命中的 5 个含 NUL
  文件全是 `android/.gradle/**/*.lock` 二进制运行时锁，**不是源码污染、不要删**。
- 备份与日志留档在工作区 `.qa_baseline_tmp/` 或新建目录，不落源码工程。

---

## 8. 验收门槛与智能路由

**逐字不动的核心不变量（Wave2 也不许放宽）**：62/28/13；
`diceBalancedRowSizes(9,3)/(9,4)==[3,3,3]`、`diceMaxPerRow(348)==3/(400)==4`；
`p10_t6_layout_test.dart:298-381` B1 反孤行双层不变量；
`room_session_test.dart:339-357` / `room_ui_shell_test.dart:384-396` 400ms 节流；
`room_ui_feeds_test.dart:338-355` 私密栏正序 `rows.last`；
`p10_t3_layout_test.dart:198-221` 折叠档点开显示真块；
`room_ui_wiring_test.dart:93-95` 槽位存在性；`oracle_*` 9 文件；
`p12_emoji_a_test.dart:150`；`app_version_test.dart`；
`RoomTheme.feedCap==120` / `chatCap==60`。

**全绿判据**：全量 `flutter test` 绿，**无 skip、无 `findsOneWidget→findsWidgets` 降级、
无恒真改写、无删用例**；`pubspec.lock` 已逐字节恢复；7 个新用例文件全部实跑通过；
反向证伪 F1a/F1b/F2/F3 三态哈希 H0==H2 且「红」是断言失败而非脚本异常。

**智能路由（每轮测试后必须判定）**：
- 源码有 Bug → 反馈给对应 Wave1 worker 修复（附具体失败断言与 `文件:行号`），
  主理人中转，**不许 QA 直接改源码**。
- 测试代码有 Bug → QA 自行修复。
- 全部通过 → 报告成功。
- **最多 2 轮**：第 1 轮发现问题反馈修复，第 2 轮回归验证；2 轮仍不过则输出报告标注遗留问题。

---

## 9. 交付前检查清单

- [ ] 6 个既有测试改写、2 个 fixture 改值、7 个新用例文件全部落盘且 NUL=0
- [ ] 契约计数 62/28/13、骰子条 9 项、400ms 节流、私密栏正序等核心不变量逐字未动
- [ ] 全量回归绿、零 skip / 零降级 / 零恒真 / 零删用例
- [ ] `pubspec.lock` 逐字节恢复（`cmp -s` PASS、`fa69e596…`、82 处 `pub.dev`）
- [ ] 反向证伪 F1a/F1b/F2/F3 三态哈希证据齐全
- [ ] 版本三处 `2.34.0+104` 一致、`app_version_test.dart` 零 diff
- [ ] **本期不出 APK**：`android/local.properties` 与 `_manual_test_checklist.md` 的旧版本
  指纹属预期，不改；若用户后续要求出包，另走「升版→构建→AOT 重编校验→更新指纹」闭环
- [ ] 交付报告：TL;DR、交付状态、测试通过率、已知问题数、文件清单、下一步建议
