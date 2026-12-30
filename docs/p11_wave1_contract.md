# 骰境 TRPG 2.34.0 · Wave0+Wave1 冻结契约与派工纪律

> 本文件是**主理人汇编的派工单**，技术结论来自高见远的 `dice-realm/docs/p11_incremental_design.md`
> 与严过关的 `2026-11-08-13-25-14/docs/p11_qa_baseline.md`，不新增技术决策。
> 所有 Wave1 worker **第一步必须完整读本文件**，再读自己任务相关的源码。全程中文。

---

## 0. 工程与本期口径

- 源码根目录：`C:/Users/60965/WorkBuddy/2026-10-08-18-34-17/dice-realm`（**非 git 仓库**，不用 commit）
- 当前 `2.33.0+103` → 本期 `2.34.0+104`
- 视角：KP = 平板横屏；玩家 = 非平板横屏（手机竖/横、平板横屏布局应相同）
- **本期不出 APK**，只交付源码 + 测试 + 升版本号
- 主要 UI 在 `lib/ui/room/`（80 个 dart），规则层在 `lib/domain/`
- 老 APP 参考源码：`C:/Users/60965/WorkBuddy/2026-11-08-13-25-14/_oldapp_ref/web`

---

## 1. ★ 并发纪律（违反会互相覆盖，本项目踩过）

1. **你只改「本任务文件集」列出的文件**，其它一律只读。6 个 worker 并行，文件集两两零重叠，**任何文件只归属一个 worker**。
2. **★ 禁止跑 `flutter` / `dart` 命令**（含 `flutter test`、`dart analyze`、`flutter pub get`）。
   理由：多 worker 并发跑测试会撞 `PathExistsException ...cache.dill.track.dill errno=183`、争抢 `build/` 缓存目录名，且 `flutter test` 会自动 pub get 污染 `pubspec.lock`（见 §6）。
   **全量测试与静态分析统一由 Wave2 的 QA 独占跑**。你只做代码 + **静态全局一致性审查**（逐文件 Read 回来核对、检查跨文件调用签名是否对齐）。
3. **不许改任何既有测试文件**（`test/**`）——Wave2 由 QA 独占改写。你若发现某条既有断言会被本期行为变更打破，**在回传报告里列出来**，不要自己动。
4. 不要在工作区或源码工程里创建临时脚本；不要动 `pubspec.lock`、`gradle.properties`、`analysis_options.yaml`。
5. 写文件前先 Read 现有内容；改完再 Read 一次确认没有写坏（本项目发生过机器死机把文件刷成 100% NUL，以及两个 worker 互相覆盖成不确定态）。

---

## 2. 用户已拍板的产品口径（不得自行更改）

| # | 决策 |
|---|---|
| D1 | 需求 4：**数值优先、移除六档**。甲方怪物复用已有输入框（默认 50），乙方新增；domain `declared` 改「有 value 优先」；攻击对抗六档选择器移除。非怪物路径与通用对抗逐字不动 |
| D2 | 需求 7：递线索按钮挂 `GpToolbar.extensions`、与 `GpDiceBar` **平级**（不是骰子条第 10 项） |
| D3 | 二.1 玩家主动对抗：**复用「申请治愈」的 `RoomConfirm.kp` + pending + `RoomRequestWatcher` 审批链路** |
| D4 | 本期 16 条全量推进，**不出 APK** |
| D5 | 需求 5「空隙」= **右列内部**：右列两格合并为一个共 rect 的 Stack，两栏拉长占满整个右列，底端仍与 `gpMap` 对齐 |
| D6 | 二.1 自动检定参数 = **玩家在弹层选对抗技能与目标，技能值由权威端 `skillBaseOf(角色卡)` 读取**，KP 同意后 `rules.check` 自动掷骰；怪物侧沿用 KP-4 的 value |
| D7 | 需求 6c 多步编辑器 = **M 步 × N 人全部展开**（一次产生 M×N 条结果）。**注意**：游戏记录栏照出 M×N 条；遮罩广播层仍由 `FeedOptoastTracker` 的 flood 守卫（一次 diff >6 视为全量同步、不刷屏）兜住，两层解耦，**不许为了让遮罩好看而削减记录条数** |

其余按推荐执行：遮罩广播按老 APP 口径（KP+全体玩家都弹、只取公开 logs/dice、不含聊天/暗骰/私密、同屏最多 3 条错峰、单条 2 秒、40 字截断、可穿透点击、自己做的也弹、首次不弹历史、一次涌入 >6 条不刷屏）；推送检定由权威端立即掷骰；全屏「更新」按钮保留但改自动实时；移出战斗**真删槽**；冷却 500ms + 置灰；用户主动上滚不抢位置（保留 P0-06）；KP-2 第 6 色用 `#e67e22`（老 APP 只有 5 色且色值全不同，注释「与旧版同序」只是顺序语义）。

**★ 必须如实告知用户的既有结论（不许包装成「已优化」）**：二.2「工具栏少一行」代码算术做不到——把「治疗」搬进 `tailGroup` 后条目 9→10，`per=3` 档 `[3,3,2,2]`（总 5 行，反而 +1）、`per=4` 档 `[4,3,3]`（持平）。按 D4 口径**只挪按钮、不动骨架**。

---

## 3. 跨任务接口冻结（所有 worker 按此写代码，不要读别的文件「判断当前值」）

> 6 个 worker 并行，下游文件此刻可能还没落地。**一律按本表签名写**，联调由 Wave2 统一验。

| # | 接口 | 冻结值 | 生产方 → 消费方 |
|---|---|---|---|
| I1 | `check.opposed` POLICY | `RoomPolicyEntry([kp, player], RoomConfirm.kp)`（改 roles+confirm，**不加条目**） | T01 → 全体 |
| I2 | `gp_dice_bar.dart:432` 渲染条件 | 叠 `isKp`：`if (isKp && gate.can('check.opposed'))`，玩家侧该按钮仍不渲染 | W-B（R1 闭环） |
| I3 | KP-4 `defender` 载荷 | `{side:'monster', value:int 1..100, reaction, actorId}`，**不含 `level`**；甲方复用既有 `attacker.value` | W-F → T02 |
| I4 | domain `declared` 判定 | `final declared = !hasValue && declaredSpec['ok']==true && side != 'pc';`，`hasValue` = value 为 1..100 整数。**旧载荷（只有 level）仍走 declared 兜底** | T02 |
| I5 | PV-1b 申请载荷 | `RoomIntent.act` 的 `p = {op:'check.opposed', auto:true, skill, targetSeat, by}` | T03 → T02 |
| I6 | KP-6c `scene.check.push` | 载荷字段不变；结果 = `results` M×N 条 + M×N 条 `kind:'check'` PUBLIC log + **一次** sceneCheck 更新 | T02 → T05 |
| I7 | KP-5 叠放 | `RoomStackNode(flex:26, children:[RoomSlotNode(gpScene), RoomSlotNode(gpPlayers)])`，`buildRoomLayout` 新分支用 `Stack + Positioned.fill`；两格 Rect 逐边相等 | T03 |
| I8 | KP-5 收起态 | `RoomUiLocal.playersPanelCollapsed` + `setPlayersPanelCollapsed(bool)`（**独立字段，不复用 `combatPanelCollapsed`**）；只控 `GpKpPlayers` 子树，**绝不卸载 `GpSceneCheckKp`** | W-D → T03 / W-E |
| I9 | PV-1a 新增类 | `FeedOptoastTracker.sync(List<FeedItem> items, {required int syncEpoch}) -> List<String>`、`FeedOptoastTracker.textOf(FeedItem)`、`RoomOptoastWatcher()`（无参构造，`build` 返回 `SizedBox.shrink()`）、`RoomUiLocal.pushOptoast(String,{Duration ttl=2s})` / `clearOptoasts()` / `optoasts`、`RoomNoticeKeys.optoast(int id)` | W-D → T03 |
| I10 | KP-7 递线索弹层 | `showClueSheet<T>(BuildContext context)`，定义在 `lib/ui/room/sheets/sheet_scene.dart`；按钮 key = `RoomGamePage.clueQuickKey = ValueKey('roomGame/clueQuick')` | W-F → T03 |
| I11 | PV-1b 玩家申请弹层 | `showPlayerOpposedRequestSheet<T>(BuildContext context)`，定义在 `lib/ui/room/sheets/sheet_opposed.dart`；按钮 key = `RoomGamePage.playerOpposedKey = ValueKey('roomGame/playerOpposed')` | W-F → T03 |
| I12 | 新按钮 key 规则 | I10/I11 两个 key **都不挂** `RoomKeys.action(op)`（与「治疗」`treatKey` 同款：只开本机弹层/不发 intent 的按钮不挂 action key，避免 T-30 探针误判）。**禁用** `RoomKeys.action('scene.clue')` | T03 |
| I13 | `GpFeedsKeys.latestHint` | 移除常量 + 移除 `Text('最新 4 条')`；**不动 `feedCap=120`/`chatCap=60`/`_tail()`** | W-C → T05 |
| I14 | 版本号 | `pubspec.yaml:19` = `version: 2.34.0+104`；`lib/app_version.dart:15` = `'2.34.0'`、`:18` = `104` | T01 |
| I15 | GL-1 冷却 | 只在调用点 `gp_pl_char_card.dart:365-370` 传 `window: const Duration(milliseconds: 500)`；**`throttle` 默认 400ms 不变**；`gp_combat_list.dart:216-223` 的 `combat.next` 补同款节流 + 置灰 | W-E |
| I16 | PV-2 按钮交接 | T03 从 `room_game_page.dart:1133-1146` 的 `mainActions` **移除**「治疗」；W-B 在 `gp_dice_bar.dart` 的 `tailGroup` **紧邻「战技」右侧加入**「治疗」（用 `RoomGamePage.treatKey`，回调 `openTreatSheet`） | T03 ↔ W-B |
| I17 | `PanelTabs` | 只加可选参数 `this.equalWidth = false`；为 true 时 `LayoutBuilder` 动态均分 `w=(maxWidth-2*6)/tabs.length`，不写死像素 | W-B |

---

## 4. 硬约束 checklist（每个 worker 回传时逐条打勾）

- **C1** 骨架默认不动，本期**唯一授权**改骨架的是 KP-5（经 `RoomStackNode`）；未推翻 dock/folded 档位判定、`RoomSlot`/`RoomKeys` 命名、共用 gap 机制。
- **C2** `kRoomPolicy.length == 62`（**不是 61**，源码注释已过时，严禁按注释改回 61）、`RoomEvt.values.length == 28`、`RoomIntent.values.length == 13` 逐字不变；**未新增** POLICY action / 事件 / 意图类型。
- **C3** 骰子条 9 项纯函数契约 `diceBalancedRowSizes(9,3)==[3,3,3]`、`(9,4)==[3,3,3]`、`diceMaxPerRow(348)==3/(400)==4`、`kDiceTileW == RoomBtnSize.diceTile.width` 逐字保留；**未把 KP 侧新按钮插成 `GpDiceBar` 第 10 项**（见 D2）。R1 门控（I2）必须闭环。注意区分两件事：PV-2 会把**玩家侧「治疗」**搬进 `tailGroup` 使实际条目 9→10（这是 D2 已拍板口径），但**纯函数契约的入参 9 与 `p10_t6_layout_test.dart:298-381` 的 widget 不变量断言仍须逐字不动且保持绿**（详见 §5 修正条）。
- **C4** `PanelTabs` 只加可选参数（默认 false），`gp_combat_list.dart:147-152`「顺序/怪物信息」零影响，未全局改共用件。
- **C5** `lib/domain/data/skills.dart` / `occupations.dart` GENERATED 禁改；`oracle_*` 9 个文件逐字不动；`lib/domain/room_rules_combat.dart` 只读红线（`_check:183-188`）。KP-4 只改 `declared` 判定一行 + 保旧载荷兜底。
- **C6** 未改任何既有测试；未放宽断言 / 删用例 / skip / `findsOneWidget→findsWidgets` / 改恒真。行为真变处由 Wave2 QA 按「更强或等价」改写（保留核心不变量逐字 + 新增正向断言）。
- **C7** 所有新增/改动的 `SizedBox + Text` 定宽控件必须能在 textScaler **1.3 / 1.5 / 2.0** 下不溢出；**唯一允许写法** `MediaQuery.withClampedTextScaling(maxScaleFactor: 1.0)` 包该控件子树（现有 `clampBtnText` 即此范式）；禁 `ClipRect` 硬裁、禁抬到页面/Theme 层、禁改 `ThemeData.textTheme`。
- **C8** `lib/ui/room/sheets/room_sheet.dart` 全局壳**禁改**（18+ 个 `showRoomSheet` 调用点共用）；`refreshTopSheet()` 全库仅 3 处引用别全局改。
- **C9** `lib/ui/room/sheets/sheet_chat_composer.dart:168` 的 `resizeToAvoidBottomInset: true` 是聊天弹层、**逐字不动**（QA 报告反向证伪 F2 把它误标为 KP-6a 修法锚点，已纠正）。KP-6a 真正锚点是 `room_game_page.dart:363` 游戏页 Scaffold。
- **C10** 令牌/deviceId 不进存档/导出/日志；云端全量存档只走 hostToken-only `/backup`；房间消息仍 WS + `hub.broadcast`；**协议/网络/服务端零改动**。
- **C11** `test/app_version_test.dart` **零 diff**（它用正则从 pubspec 读 `x.y.z+n` 再比 `kAppVersion`/`kAppBuildNumber`，禁止往测试里写死 `2.34.0`）。
- **C12** `const GpKpPlayers()` 已去 const 并自带 `ListenableBuilder(local)`（`room_game_page.dart:837-840` 注释：const 实例会被元素树按 identical 跳过更新）；收起态只控 `GpKpPlayers` 子树、未卸载 `GpSceneCheckKp`。
- **C13** 播报严格绑「新产生的公开记录/公开骰条目」，排除 `chat`、`redacted` 只取 text 不还原；本期**不新增任何「画笔/清屏」公开 log**（老 APP `room-model.js:2396-2403` 用户明确要求去掉）。
- **C14** 2 秒计时**必须**走 `RoomUiLocal.scheduleDismiss`（可注入，`gp_feeds.dart:113-116` 的 FakeAsync 口径），watcher 里**禁裸 Timer**；保留 `String? notice` 单条语义与 `showNotice`/`clearNotice` 逐字不动（全库 20+ 调用点），队列用独立 `optoasts` 字段。

---

## 5. QA 改动前基线（已实测，作为后续验收对照）

- **18 个必跑文件 / 368 用例 / 368 通过 / 0 失败 / 0 跳过**，rc 全 0；源码零改动；`pubspec.lock` 已逐字节恢复（`cmp -s: PASS`，sha256 `fa69e596…`，82 处 `pub.dev`）。
- **A 组「必须逐字不动」**（Wave2 也不许放宽）：
  - `p16_button_unify_test.dart:456-491` 骰子条 9 项纯函数契约
  - `room_session_test.dart:339-357` / `room_ui_shell_test.dart:384-396` 400ms 节流（注入时钟）
  - `room_coverage_test.dart:110-128`、`room_ui_permission_test.dart:353`、`room_actions_test.dart:194-201` 的 62/28/13 覆盖矩阵
  - `room_ui_feeds_test.dart:338-355` 私密栏 12 条正序、`rows.last` 是最新
  - `p10_t3_layout_test.dart:198-221` 折叠档点开显示真块
  - `room_ui_wiring_test.dart:93-95` 是**槽位存在性**断言（不是几何），逐字不动
  - `p12_emoji_a_test.dart:150` 的 `Icons.refresh` 是**分享面板「更新为当前版本」**，与 `showRoomSheet` 刷新按钮无关，勿误判
  - `oracle_*` 9 文件
- **易误判点**：`p16_button_unify_test.dart:896` 用例名里的「**6 档屏**」= 6 种机型尺寸（320×640 / 360×640 / 412×915 / 780×320 / 1280×800 / 1524×1016），**不是 6 个检定档按钮**，不许据此删用例。
- **全库 KP 几何断言精确定位**：只有 `p10_t6_layout_test.dart:528 / 530 / 533` 三处；`room_ui_wiring_test.dart:93-95` 不是几何。
- **KP-4 零覆盖坐实**：`test/` 中 `declaredLevel|declaredSpec|opposedDeclared` 精确零命中；唯一含 `declared` 的是 `room_ui_permission_test.dart:518-522` 的局部集合变量，与本需求无关。
- **Wave2 必须处理的既有断言（B 组，更强或等价）**：`p10_t7_c_feeds_test.dart:146-147`「最新 4 条」；`room_ui_kp_test.dart:727-790`、`qa_p5_priv_probe_test.dart:216-240`、`p16_button_unify_test.dart:223-227/583-598`、`p10_t6_layout_test.dart:563-564` 的六档按钮；`p10_t6_layout_test.dart:415-447/498-562` 的 KP 几何；**以及 `test/room_ui_permission_test.dart`（见下方 §5.2 T-22，确定会红项）**。
- **★ 修正（QA 附录 A.1，本条优先于上一条）**：`p10_t6_layout_test.dart:298-381` 的 B1「骰子条整齐无孤行」属 **A 组「必须逐字不动」**，**不是会红项**。它断言的是不变量（`_rowCount <= 4`、按 centerY 阈值 6.0 分组后 `every(n>=2)` 无孤行、`peers>=1` 战技不孤零、所有按钮四边不越 `RoomKeys.gpDiceBar` 外框、`takeException() isNull`）。PV-2 把条目 9→10 后仍应绿（per=3 档 `[3,3,2,2]`、per=4 档 `[4,3,3]` 都满足）。**若这组变红，判为布局坏了（溢出/孤行/越框），必须修代码，不许改断言、不许放宽阈值**。
- `p10_t7_c_feeds_test.dart:294-403` 是**缺口不是会红项**：现有 2 个用例已绿但无 `scroll.position.pixels` / `maxScrollExtent` 断言。Wave2 应在该 group **补强**「打开全屏后 `pixels ≈ maxScrollExtent`」，不要把它计进「本期会红」。

---

### 5.1 QA 附录 A 对账补丁（Wave1 施工方与 Wave2 必读）

- **A.4 假红防护（★）**：`GpSceneCheckKeys.level(int)` 是**被测源码自己的 static 工厂**（`gp_scene_check_kp.dart:149-150`，返回 `ValueKey<String>('gpSceneCheckKp/level/$level')`）。W-A 删 6 档时若连带删掉该工厂，Wave2 写 `find.byKey(GpSceneCheckKeys.level(lv)), findsNothing` 会**编译失败**——属脚本异常假红，不是断言失败。因此 Wave2 一律用**硬编码** `ValueKey<String>('gpSceneCheckKp/level/$lv')` 遍历 `[5,4,3,2,0,-1]`，并追加「四档检定方式仍在」正向断言（`kKpSceneModes` + `GpSceneCheckKeys.mode(m.value)` 逐个 `findsOneWidget`）。W-A **可以**删该工厂（不留孤儿键），Wave2 不依赖它。
- **A.5 架构 §7.4 模板三处不可照抄**（照抄会编译失败 / 口径漂移）：

  | 模板写法 | 实测事实 | 正确写法 |
  |---|---|---|
  | `GpSceneCheckKpKeys.root` | 全库 Grep `GpSceneCheckKpKeys` **零命中** | `GpSceneCheckKeys.root`（`gp_scene_check_kp.dart:128` 起） |
  | `find.byKey(GpKpPlayersKeys.toggle)` | 类存在（`gp_kp_players.dart:32`）但成员只有 `root/detail/board/avatar`（`:36-44`），**无 `toggle`** | 按 W-E 实现后的真实收起控件 key，或点 `GpKpPlayersKeys.root` |
  | 模板 A 的 `closeTo(map.bottom,1)` / `closeTo(56/44,0.05)` | 项目实际原文是 `moreOrLessEquals(map.bottom, epsilon:0.6)` / `closeTo(56/44, 0.02)`（`p10_t6_layout_test.dart:530/533`） | 一律以实测原文为准 |

- **A.3 改写补强**：GL-2a 在 `findsNothing` + `collectFeeds > 4` 之外，追加并**复用** `test/room_view_test.dart:701-702` 已有的 `RoomTheme.feedCap==120` / `chatCap==60` 逐字断言（不要重复新建、更不要顺手删）；KP-5 在四边逐边相等之外追加 `sceneRect.bottom ≈ mapRect.bottom`、`playersRect.bottom ≈ mapRect.bottom`、`sceneRect.height > prevSceneHeight`（拉长正向断言）、收起后 `GpSceneCheckKeys.modeSkill` 与 `GpSceneCheckKeys.root` 仍 `findsOneWidget`（证明未卸载）。
- **A.6 KP-4 验收双路径（★ Wave2 必测）**：① **新载荷**（`side!='pc'` + 合法 `value` 1–100 整数）→ 直接用该 value、**不被 declared 的 `base`(100/1) 覆盖**，断言 `defender['value']` 等于入参；② **旧载荷**（只有 `level`、无 value）→ 仍走 declared 六档兜底，`declaredSpec['base']/'roll'` 逐档钉死（100/1、1/20/50/51/2/96）；③ **非怪物/非法路径**（`side=='pc'`、level 非法、value 非法）→ 非 declared 分支逐字不动、与 `oracle_*` 同口径。反向证伪 F1 **必须做两条**：去掉 `!hasValue &&`（或令 hasValue 恒 false）→ 用例①必须红；`declared=false` → 用例②必须红。只做一条会漏掉本期主改动。
- **A.7 R1 闭环判据（Wave2 必测）**：`p1` / `sp1` 视角下 `find.byKey(RoomKeys.action('check.opposed'))` 仍 `findsNothing`，`GpDiceBar` 采样 keys 数量与基线一致；玩家主动对抗的独立新按钮 `findsOneWidget` 且可点。若玩家侧按钮数 / 行数与基线不一致 → 判为 `&& isKp` 门控没闭环，**不许通过放宽断言变绿**。
- **A.9 版本与 lock**：`test/app_version_test.dart` 不在改写清单（正则读 pubspec，升到 2.34.0 后自动绿，**禁止写死 `2.34.0`**）；`pubspec.lock` 一定会被 pub get 改写，跑完必须逐字节 `cp` 恢复 + `cmp -s`，不能假设「没改」。

### 5.2 ★ T-22 权限契约真变（确定会红项，Wave2 独占改写）

> 来源：架构师 v1.1 补充 + QA #22 对账。v1.0 曾把 `test/room_ui_permission_test.dart` 误列为「只读核对」，**实际必须改且归 Wave2/T05 独占**。

**为什么会红（产品契约真变，不是脚本假红）**：
- `room_ui_permission_test.dart:574-577` 的 `structuralKpOnly` 集合含 `'check.opposed'`；玩家视角用例 `:591` 断言 `f.controllerOf('p1').gate.can('check.opposed') isFalse`。
- T01 把 `room_types.dart:308` 的 roles 改成 `[kp, player] + RoomConfirm.kp` 后，该值变 `true` → **必红**。PV-1b 本来就是要给玩家这个权限，属**预期行为变更**。
- **不许用放宽断言的方式变绿**（不许删用例、不许 `findsOneWidget→findsWidgets`、不许改恒真、不许把 `isFalse` 改成「不检查」）。

**「更强或等价」改写模板（架构 §7.4 模板 D，逐条照做）**：
```dart
// ① 结构层：原有的 findsNothing 逐字保留（玩家侧不该渲染 KP 的「对抗」按钮 —— R1 门控保证）
expect(find.byKey(RoomKeys.action('check.opposed')), findsNothing);
// ② 权限层：玩家 gate.can 由 false 变 true，改成正向断言（口径更强：从「无权」变成「确实有权」）
expect(f.controllerOf('p1').gate.can('check.opposed'), isTrue,
    reason: 'PV-1b：玩家可发起对抗，走 RoomConfirm.kp 审批');
// ③ 新增正向断言：玩家工具栏的独立新按钮确实存在
expect(find.byKey(RoomGamePage.playerOpposedKey), findsOneWidget);
// ④ 旁观视角：把该 op 显式加回「不该渲染」列表（不放宽，保持结构性检查强度）
```
- `:332` 锚点数 28、`:353` `kRoomPolicy.length == 62`、`:361` 无锚点清单、`:363` 铺满 62 —— **全部逐字不动**。
- `scanAnchors()` 是**静态源码扫描**（只解析 `RoomKeys.action(...)` 字面量），`&& isKp` 不动字面量；玩家新按钮用独立 `ValueKey`（非 `act/` 前缀）⇒ 静态锚点表零漂移。
- `actEnabled()` 只扫**运行时已渲染**且 key 以 `act/` 开头的 `RoomTap`；T-30 契约管的是 `enabled`，不是渲染条件。**R1 门控改的是 `if (...)`，`enabled: gate.can('check.opposed') && !locked` 逐字不动** ⇒ 门控本身不会造成探针假红。

**派工变更**：Wave2/T05 文件集**新增** `C:/Users/60965/WorkBuddy/2026-10-08-18-34-17/dice-realm/test/room_ui_permission_test.dart`；既有热测试文件由 5 个变 **6 个**（`p10_t6_layout_test.dart`、`p16_button_unify_test.dart`、`room_ui_kp_test.dart`、`qa_p5_priv_probe_test.dart`、`p10_t7_c_feeds_test.dart`、`room_ui_permission_test.dart`）。T01 回传须写明「R1 待 W-B 闭环、T-22 待 Wave2 改写」。

### 5.3 ★★ T01 回报追加：`check.opposed` 放宽 roles 的**完整会红清单**（Wave2 必须逐条处理）

> 来源：T01（software-engineer-8）实际落盘后逐项复核。这批**QA 基线报告 §2 与架构 v1.1 都未列全**，尤其 4 条黄金 fixture 与 1 个 widget 用例。全部是**产品契约真变**（PV-1b 本就要给玩家该权限），**不许放宽断言、不许删用例、不许 skip**。

**★ 行号勘误（主理人已逐条 Read 核实，以此表为准）**：T01 回报里的「`#202/#203/#725/#726`」是**用例编号不是文件行号**；`kFixtureSizes` 两个数也写反了 —— 实际是 `room_model.json: 525`、`room_actions.json: 259`（`test/room_equivalence_test.dart:35/37`）。

| # | 精确位置 | 现状 | 改后 | 处置 |
|---|---|---|---|---|
| T-22a | `test/room_ui_permission_test.dart:590-595`（玩家视角循环内 `:591`） | `gate.can(op) isFalse` | 对 `check.opposed` 特判 `isTrue` | **见下方「正确改法」**；`:332` 锚点 28 / `:353` POLICY 62 / `:361` 无锚点清单 / `:363` 铺满 62 逐字不动 |
| T-22b | `test/p10_t6_room_fixes_test.dart:414-424` 用例 4B | `gate.can('check.opposed') isFalse`（`:423`） | `isTrue` | 同用例的 `find.byKey(...), findsNothing`（`:422`）**逐字保留**（W-B 的 `&& isKp` 门控保证仍成立）；用例标题「POLICY = [kp]」同步；**用例不删** |
| T-22c | `test/fixtures/room_actions.json:9713-9728` `A:needs:check.opposed:kp#202` | `{allowed:true, confirm:null}` | `{allowed:true, confirm:"kp"}` | ★ **kp 那条也要改 confirm**（`needs()` 是纯权限表查询、不区分发起者）；参照 `A:needs:madness.cure:kp#112`（`:8183`，`confirm:"kp"`） |
| T-22d | `test/fixtures/room_actions.json:9730-9745` `A:needs:check.opposed:player#203` | `{allowed:false, confirm:null}` | `{allowed:true, confirm:"kp"}` | 同上；`spectator#204`（`:9747`）**不变** |
| T-22e | `test/fixtures/room_model.json:4689-4703` `N:check.opposed:kp#725` | `{allowed:true, confirm:null}` | `{allowed:true, confirm:"kp"}` | 参照 `N:madness.cure:kp#635`（`:3249`，`confirm:"kp"`） |
| T-22f | `test/fixtures/room_model.json:4705-4719` `N:check.opposed:player#726` | `{allowed:false, confirm:null}` | `{allowed:true, confirm:"kp"}` | 同上；`spectator#727`（`:4721`）**不变** |

**★★ T-22a 的正确改法（别照抄架构 §7.4 模板 D）**：`structuralKpOnly`（`room_ui_permission_test.dart:574-577`）**被 3 个循环共用**，模板 D 说「把该 op 从列表删掉、旁观视角显式加回」会连带改动 3 处且有放宽风险。实测：
- `:590-595` 玩家视角循环 → `gate.can isFalse` 会红，但 `findsNothing` 因 W-B 门控**仍成立**；
- `:607-613` 旁观视角循环（`[...structuralKpOnly, 'combat.roll', 'aid.apply']`）→ spectator 的 `gate.can('check.opposed')` 仍 false、`findsNothing` 仍成立，**完全不受影响**；
- `:629-635` KP 视角循环 → `gate.can isTrue` + `findsOneWidget` **完全不受影响**（W-B 门控 isKp=true 时照常渲染）。

⇒ **保留 `structuralKpOnly` 列表原样不动**（仍含 `'check.opposed'`，注释「gp_dice_bar：if (gate.can)」可同步为「if (isKp && gate.can)」），**只把玩家视角循环里 `check.opposed` 的 `gate.can isFalse` 一条拆出来特判 `isTrue`**，`findsNothing` 逐字保留，并新增 `find.byKey(RoomGamePage.playerOpposedKey), findsOneWidget` 正向断言。这样 3 个循环里的 `findsNothing`/`findsOneWidget` 强度全部不降、旁观与 KP 两循环零改动。

**★ 等价用例计数红线**：`test/room_equivalence_test.dart:33-38` 的 `kFixtureSizes` 把 `room_model.json: 525` / `room_actions.json: 259` 逐字钉死（另有 `room_rules.json: 455`、`room_sequences.json: 122`）。T-22c–f **只能改 `expect` 的值**，不许增删条目、不许改 case 数量、不许改 `tag`/`name`/`fn`/`args`，否则等价用例必红。这些是 `needs()` 权限面用例，**不是 `oracle_*` 契约**（`oracle_*` 9 文件与 `fixtures/room_rules.json` 逐字不动）；但 `room_equivalence_test.dart` 会逐条比对 fixture 期望与 Dart 实际输出，改 `expect` 必须与 T01 改后的 `kRoomPolicy` 行为一致，**不许为了变绿乱改期望**。

**★ R1 旁支（已转 W-F 闭环）**：`sheet_opposed.dart:308/311/312/391/392/433` 用 `gate.can('check.opposed')` 控 `enabled`/`hint`。roles 放宽后，若有玩家可达**旧** `showOpposedSheet` 入口，KP 专用裁定按钮会变可点、绕过 I5 载荷。W-F 须 Grep 全库 `showOpposedSheet` 调用点核实玩家侧无入口（W-B 的 `&& isKp` 门控 + KP 面板仅 `isKp`）；若发现第三条路径，在**弹层入口**加 `isKp` 守卫，**不动 `enabled:` 表达式**（T-30）、不删锚点。`showPlayerOpposedRequestSheet` 必须完全独立、不复用 `:402-439` KP 裁定 UI。

**★ 陈旧注释订正（可选，Wave2 顺手）**：`room_types.dart:121`（「27 项」，实测 28）、`room_controller.dart:73`（「61 项」，实测 62）、`room_model_host_intent.dart:203`（「61 条」）、`test/p18_house_rules_test.dart:24`、`test/room_ui_permission_test.dart:351`（用例标题）。**只改注释文字，不许动任何断言或计数**。

**★ 本期不出 APK 的报备**：`android/local.properties:9` 仍写 `flutter.versionName=2.32.0`、`:10` `flutter.versionCode=102`，`_manual_test_checklist.md` 顶部 APK 指纹也是旧版。本期未出包，**两者均未改属预期**；若用户后续要求出包，Wave2 之后需单独走「升版→构建→AOT 重编校验→更新 checklist 指纹」闭环，别把这两处当成漏改。

### 5.4 ★★ W-A 已落盘：6 档符号删除后 `test/` 的**编译期引用点**（Wave2 必修，最易漏）

> 来源：W-A（software-engineer-11）已实际写盘并回报，主理人已核 sha256 `7d399c0c…` / `ac25619d…`、NUL=0。
> 已删除：`kSceneCheckLevels`、`kKpSceneLevels`、`GpSceneCheckKeys.level(int)` 工厂、六档 `RoomTapTile` 循环；`roomTapWrap2` 由 8 变 2（仅剩「推送检定」「检定编辑器」）。`KpSceneLevel` 数据类按删除清单保留（public 顶层、零引用、Dart 不报 unused）——**本期不清理，不阻塞**。
> **★ 这批引用不是「断言变红」，是「符号不存在 → 编译失败」（脚本异常假红）**。Wave1 阶段 `test/` 整体编译不过属预期（测试归 Wave2 独占），但 Wave2 必须**一处不漏**地改完，否则跑全量回归时整个 suite 起不来。

**全库残留引用精确清单（主理人 Grep 实测，13 处）**：

| 文件 | 行号 | 引用 | Wave2 处置 |
|---|---|---|---|
| `test/room_ui_kp_test.dart` | `:68` / `:69` | `import ... show` 列表里的 `kKpSceneLevels,` / `kSceneCheckLevels,` | **★ 最易漏**：从 show 列表删掉这两个符号；`:70` `show sceneCheckStepPayload` 仍有效**保留** |
| 同上 | `:731` | `expect(kSceneCheckLevels, [5,4,3,2,0,-1])` | 整组 `:727-790` 改为硬编码 key 的 `findsNothing` + 正向断言（见下） |
| 同上 | `:732` / `:733` / `:734` | `kKpSceneLevels.length` / `for(i<kSceneCheckLevels.length)` / `kKpSceneLevels[i].level` | 同上整组替换 |
| 同上 | `:751` | `for (final lv in kSceneCheckLevels)` | 改 `for (final int lv in <int>[5,4,3,2,0,-1])` |
| 同上 | `:776` | `find.byKey(GpSceneCheckKeys.level(lv))` | 改 `find.byKey(ValueKey<String>('gpSceneCheckKp/level/$lv'))` |
| `test/p16_button_unify_test.dart` | `:225` / `:587` | `GpSceneCheckKeys.level(lv)`（`:223-227` 数据源、`:583-598` 尺寸用例） | `:223-227` 数据源改为 `<Key>[GpSceneCheckKeys.quickPush, GpSceneCheckKeys.editor]` + 新增 `expect(length, 2)`；`:587` 改硬编码 key；**`_kScene` 尺寸常量逐字不动** |
| `test/qa_p5_priv_probe_test.dart` | `:229` / `:239` | `enabledOf(tester, GpSceneCheckKeys.level(lv))` / `find.byKey(GpSceneCheckKeys.level(lv)), findsNothing` | 前者改 6 个硬编码 key `findsNothing`（`enabledOf` 对不存在的 key 会抛异常＝假红）；后者改硬编码写法但**保持 `findsNothing` 强度**；`GpSceneCheckKeys.root` 的 `findsOneWidget` 保留 |
| `test/p10_t6_layout_test.dart` | `:564` | `tester.getRect(find.byKey(GpSceneCheckKeys.level(5)))` | 换成对 `quickPush` / `editor` 逐个做原「右/左/下不越 `scene` 边」几何断言；`:568+` 工具窄栏断言逐字不动 |

**统一改写口径（三件套，§5.1 A.4）**：① 6 个 `ValueKey<String>('gpSceneCheckKp/level/$lv')` 全部 `findsNothing`（逐个点名，等价强度）；② 新增正向断言 `kKpSceneModes` 四档 + `GpSceneCheckKeys.mode(m.value)` 逐个 `findsOneWidget`、`quickPush`/`editor` `findsOneWidget` 且可点、网格 `width/height > 0` 且两个按钮四边不越框；③ `sceneCheckStepPayload` 三键纯函数断言（`:736`）**保留**。
**再加 A.3 正向断言**：收起后 `GpSceneCheckKeys.modeSkill` 与 `GpSceneCheckKeys.root` 仍 `findsOneWidget`（证明 `GpSceneCheckKp` 未被卸载）——W-A 已保证两个 key 原样在位。

**★ 不许动**：`p16_button_unify_test.dart:896` 用例名「6 档屏」= 6 种机型尺寸，**不是 6 个检定档按钮**；`sceneTile = Size(108,48)` 尺寸断言；`:456-491` 骰子条 9 项纯函数契约；`p10_t6_layout_test.dart:298-381` B1 反孤行；`p12_emoji_a_test.dart:150`；`oracle_*` 9 文件；`app_version_test.dart`。

---

## 6. 环境纪律（Wave2 QA 用；Wave1 不跑命令，仅知悉）

- `flutter` / `dart` 必须先 `source /d/dev/env.sh`
- 所有 `flutter test` 带 `NO_PROXY=127.0.0.1,localhost,::1`（否则 localhost WebSocket 假红）
- **逐文件 `-j 1` 串行 + 每个文件开跑前轮换 `build/{test_cache,unit_test_assets,native_assets}` 目录名**，避开 `PathExistsException errno=183`
- `build` 必须是**实目录**，不能是 junction
- 命令**前台执行 + `dangerouslyDisableSandbox: true`**（后台不继承授权）
- **★ `pubspec.lock` 恢复必须逐字节 `cp`**，不能只做 URL 替换：`flutter test` 自动 pub get 会改 82 处 `https://pub.dev`→镜像，**还会把 `android_file_picker` 的 version `2.1.5→2.1.6` 与 sha256 一起改掉**（实测 diff 334 行、`Changed 82 dependencies!`）。恢复后核对文件 sha256 = `fa69e59604415960b7449e0b5827fb5ec7eec0926a607d6078edca176504d86c`（19956 字节）、82 处 `pub.dev`、0 处镜像，`cmp -s` PASS。注意 `fa69e596…` 是**文件哈希**，不是 lock 内容字符串，`grep "FA69E596"` 在内容里 0 命中属正常。
- 全仓 NUL 扫描：`lib/` 214 文件、`test/` 194 文件 **NUL 全 0**；文本类命中的 5 个含 NUL 文件全是 `android/.gradle/**/*.lock` 二进制运行时锁，**不是源码污染、不要删**。

---

## 7. 任务总览（文件集零重叠）

| 任务 | 文件集概要 | 需求 |
|---|---|---|
| **T01** | `pubspec.yaml`、`lib/app_version.dart`、`lib/domain/room_types.dart`（+ `test/app_version_test.dart` 只读核对） | 版本升级、PV-1b 契约层 |
| **T02** | `lib/domain/room_model_actions_combat.dart`（★独占）+ 4 个 domain 只读核对 | KP-1 / KP-4(domain) / KP-6c / PV-1b(auto) |
| **T03** | `lib/ui/room/room_game_page.dart`（★独占 7 路）、`widgets/room_layout.dart`、`view/room_view.dart`、`room_controller.dart` | KP-5 / KP-6a / KP-7 / PV-1a / PV-1b / PV-2 / PV-3 |
| **W-A+W-B** | `widgets/gp_scene_check_kp.dart`（★）、`room_button_size.dart`、`gp_dice_bar.dart`（★）、`gp_toolbar.dart`、`gp_kp_left.dart`、`room_panel_kit.dart` | KP-6a/6b/6c、R1 门控、PV-2、KP-3 |
| **W-C+W-D** | `widgets/gp_privates.dart`、`gp_feeds.dart`、`room_ui_local.dart`、`widgets/room_notice_overlay.dart` + 新增 `feed_optoast_tracker.dart`、`room_optoast_watcher.dart` | PV-3 / GL-2a / GL-2b / PV-1a / KP-5 收起态 |
| **W-E+W-F** | `widgets/gp_kp_tools.dart`、`room_theme.dart`、`gp_kp_players.dart`、`gp_pl_char_card.dart`、`gp_combat_list.dart`、`sheets/sheet_opposed.dart`、`sheets/sheet_scene.dart` | KP-2 / KP-5 / GL-1 / KP-1(UI) / KP-4(UI) / KP-7 / D7 |
| **T05（Wave2）** | 5 个既有测试改写 + 7 个新测试文件（QA 独占） | 全量回归验收 |

**Wave2 由 QA 独占**，在 Wave0+Wave1 全部回传并核对文件哈希稳定后才启动。

---

## 8. 回传格式（每个 worker 必须遵守）

完成后用 `SendMessage` 把以下内容**全文**回传 `team-lead`（别只说「已完成」）：

1. 改动清单：每个文件 `绝对路径:行号` + 改了什么（逐条）
2. **全局一致性审查**结论 `IS_PASS: YES/NO`；NO 则自行修复后重审（最多 2 轮）
3. C1–C14 逐条打勾结果（有偏差要说明）
4. 本任务**遗留问题 / 与冻结契约的偏差 / 需要 Wave2 处理的既有断言**
5. 每个改动文件的 `sha256`（供主理人核对稳定性）

---

## 9. 参考文档（需要细节时自行 Read）

- 架构设计全文：`C:/Users/60965/WorkBuddy/2026-10-08-18-34-17/dice-realm/docs/p11_incremental_design.md`
- QA 基线全文：`C:/Users/60965/WorkBuddy/2026-11-08-13-25-14/docs/p11_qa_baseline.md`
- 老 APP 遮罩实现：`C:/Users/60965/WorkBuddy/2026-11-08-13-25-14/_oldapp_ref/web/js/ui/room-ui.js:3764-3872`、`web/css/app.css:1298-1326`
