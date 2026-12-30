# 骰境 TRPG 2.42.0 · 施工单（P20 批）

> 基线：`2.41.0+111`（发布版）。目标：`2.42.0+112`。
> 依据：4 路只读勘察（需求1+5 / 需求2 / 需求3 / 需求4）+ QA 基线。
> 主理人裁定见 §0，冲突切分见 §2。

---

## 0. 主理人裁定（有代码依据，不是猜）

| # | 争点 | 裁定 | 依据 |
|---|---|---|---|
| D1 | 需求1「玩家发起对抗」是哪个入口 | **只做入口 B（攻击对抗）**：`gp_combat_list.dart:180-191` → `showPlayerAttackSheet` → `{auto:true, attack:true, ...}` | 用户限定「战斗模式中」+「选择反击」；入口 A（`showPlayerOpposedRequestSheet`/通用技能对抗）**没有 reaction 概念、完全不结算伤害**（`_autoOpposedCheck` 只发 1 条文本 log），加反击=新功能，不在本批 |
| D2 | 需求1 反击伤害默认值 | **空则默认 `1D3`**（保留老口径），非法骰式报错不结算 | `opposedAttackResolve:2571-2586` 既有默认 |
| D3 | 需求2 弹窗时长 | **4 秒**，不可点击关闭（保持 `IgnorePointer` 全穿透） | `room_notice_overlay.dart:89` 的穿透被 `test/room_notice_overlay_test.dart:108-141` 锁死；需求要求「不影响点击」 |
| D4 | 需求2 疯狂症状名 | **不显示**，只显示「获得 1 项新的疯狂症状」 | `room_model_host_core.dart:453-472`：玩家端只下发 `madnessCount`，症状名刻意不外传 |
| D5 | 需求2 事件源 | **state diff，不解析 log** | 永久疯狂一次产 3 条 log、死亡路径 2 每写状态就重复 warn → log 驱动会重复弹；且 `room_model_reduce.dart:85-96` 的 log 只留 5 键 |
| D6 | 需求3④ 删除范围 | **只删玩家 dock 的 `gpStatus` 节点**，`RoomSlot`/`plSlots` 枚举不动，折叠档与大厅保留 | 与 KP-3 删 `gpStatus` 先例一致（`room_layout.dart:128-136`）；动枚举会牵连 6 处计数断言 |
| D7 | 需求3⑤ 队友栏收起 | **复刻 `gp_kp_players.dart:120-157` 两段式**：收起态返回 `Align + SizedBox(28) + Row[IgnorePointer(标题), RoomTap(展开)]`，**不建铺满整格的 Card** | `AbsorbPointer` 会锁死下层（连自己的展开按钮都点不到）；只 `Offstage` 包 body 而外层 Card 还在 → Card 的 Material `hitTestSelf==true` 继续吃 pointer。两者都是用户提过的「收起后下层点不到」成因 |
| D8 | 需求3⑥⑦ 双层滚动 | **把 `gpPlChat`/`gpPlLog` 加进 `_slotView` 紧约束白名单**，`GpFeeds` 加 `fill` 模式（`Expanded(list) + 底部输入行`） | 现在整卡 ≈308dp > 格高 ≈130dp，外层 `SingleChildScrollView` 被迫出现；内层 220dp ListView 又吃手势（`gp_combat_list.dart:203-215` 有同型病历） |
| D9 | 需求4① 布局方案 | **方案 A 组合格**：折叠档 `gpMap` 格渲染 `GpMapStage + 4dp缝 + GpKpTools` 常驻展开；`gpKpTools` 从方块列表摘掉但仍留在 `kpSlots` | 只红 2 条断言（`room_ui_layout_test.dart:158-159/165`）；dock 骨架零改动，约 20 条几何断言不受影响（手机竖/横、平板竖全是 folded，只有平板横屏是 dock） |
| D10 | 需求4② BGM 状态共享 | **播放态真源放全局 `musicPort` 的 `stream`**，控制器加 `state` getter；端口新增 `resume()` | 现在每个弹层 `late final` 自建 controller → 状态不共享：控制台在播，打开快捷弹层后 `_state=idle`，点暂停只提示「没有正在播放」而音乐照放；且 `MusicPort` 无 `resume()`，`play()` 内部 stop+play ⇒ 暂停后按播放会从头重放 |
| D11 | 需求5 BGM 停止钩子 | `room_entry_page.dart` 的 `_onSessionChanged` 里 `musicPort.stop()`（在 `if (exit.kind == _entryExitKind) return;` **之后**）；另在 `dispose()` 兜底 | 该函数是整间房唯一壳体、每台设备各跑一遍；`exit.kind ∈ {closed, ended, kicked}` 时已排除 SUSPENDED（`room_exit.dart:86` 明确挂起不算离开） |
| D12 | 需求5 结团按钮失效 | **一并修**：`sheet_kp_panel.dart:403` `ctl.hostAction('session.end')` → `ctl.dangerAction('session.end')` | `session.end` 是 `RoomConfirm.twice`，`hostAction` 只入 pending 没人确认 → 游戏内结团静默失效；大厅用的是 `dangerAction`（`room_lobby_page.dart:715/754`）所以正常 |

---

## 1. 需求 → 改动清单（精确到文件:行号）

### 需求 1（玩家攻击对抗的反击伤害）
| 步骤 | 文件 | 动作 |
|---|---|---|
| 1 | `sheets/sheet_opposed.dart:1045-1143` | `showMonsterValueSheet` 返回值从 `int?` 升级为 `({int value, String damage})?`（或新建 `MonsterValueResult`）；`reaction=='counter'` 时多显示一个「反击伤害骰式（如 1D6+2）」输入框，新 key `MonsterValueSheetKeys.damage`；空值默认 `1D3` |
| 2 | `room_request_watcher.dart:605-635` | `_replyPlayerAttack` 收集 damage，`confirm` 载荷追加 `'damage': expr`（**`r.payload` 必须仍是 `{op,by}`**，`ReplyMessage` 有硬约束 `:257`） |
| 3 | `domain/room_model_host_intent.dart:534-560` | `confirmPending` 增加：`reaction=='counter'` 且 damage 非空 → `payload['defender'] = {...defender, 'damage': expr}`。只做非空/长度白名单轻校验 |
| 4 | `domain/room_model_actions_combat.dart:2571-2586` | 判据由 `if (declared && reaction=='counter')` 改为 `if (reaction=='counter')`；内部：有 `defender.damage` → `rules.parseExpr` 校验（非法 `sysTo` 报错并 return，沿用 `:2580-2583` 文案）→ `counterDmg={'expr':expr,'db':'0'}`；无 damage → `declared` 时兜底 `'1D3'`，否则保持旧行为 |
| 5 | 同文件 `:2701-2709`（可选） | 反击时日志显示的 DB 与实际（0）不一致 → `'db': attackerWins ? db : '0'` |

**顺带修复**：第 4 步会让 KP 直发攻击对抗的「反击伤害骰式」（`sheet_opposed.dart:413-418`）从死代码复活（原来 `:770-783` 只发 value 不发 level ⇒ `declared=false` ⇒ 伤害被丢）。

### 需求 2（5 类事件横幅）
新增 3 个文件（零改动既有 domain）：
- `lib/ui/room/critical_event_tracker.dart`（纯 Dart）：输入 `state`，输出事件列表；按 `(seat, 事件类型, 状态跃迁)` 去重；首帧登记基线不弹历史；`syncEpoch` 变化 reset；rewind/rollback 回退不作为事件
- `lib/ui/room/event_banner_copy.dart`（纯 Dart）：文案纯函数，见下表
- `lib/ui/room/widgets/room_event_banner.dart`：`Stack[ArtImage(底图, cover), 底部渐变 scrim + 标题/副行]`，`maxWidth: min(520, 屏宽-48)`，圆角 14，`IgnorePointer` 全穿透，最多 2 条

改 3 个文件：
- `room_ui_local.dart`：**新增独立 `banners` 队列 + `pushBanner(text, subtitle, art, ttl=4s)` + `clearBanners()`**（**不动 `optoasts` / `notice`**，它们被 1500+ 用例锁死）
- `widgets/room_notice_overlay.dart`：`ListenableBuilder` 追加读 `banners`，渲染在 `optoasts` 下方
- `room_game_page.dart`：watcher 挂载点（`RoomOptoastWatcher` 旁边同层）→ 新增 `RoomEventBannerWatcher` 或复用同一 watcher 里加一段
- `lib/ui/art.dart`：追加 5 个底图常量

文案（APP 生成，可随时改）：
| 事件 | 标题 | 副行 | 底图 |
|---|---|---|---|
| 进入战斗 | `⚔ 战斗开始` | `共 N 名行动者：A、B、C…`（最多 4 个 + 「等 N 人」） | `e18_banner_combat_16x9` |
| 战斗结束 | `战斗结束` | `回到探索模式` | `e18_banner_combat_end_16x9` |
| 死亡 | `沈砚清 已死亡` | `撕卡 —— 该角色只能通过聊天框交流` | `e18_banner_death_16x9` |
| 永久疯狂 | `沈砚清 陷入永久疯狂` | `撕卡 —— SAN 已归零` | `e18_banner_ripped_16x9` |
| 临时/不定疯狂 | `沈砚清 陷入临时疯狂` / `陷入不定疯狂` | `症状将持续 N 轮` / `需治愈才能解除` | `e18_banner_madness_16x9` |
| 新疯狂症 | `沈砚清 获得 1 项新的疯狂症状` | （空，不显示症状名） | `e18_banner_madness_16x9` |

素材：5 张 `assets/images/e_game/e18_banner_*_16x9.webp`（已生成，`pubspec.yaml` 因 `e_game/` 已声明而**零改动**）

### 需求 3（玩家平板横屏 7 项）
| 项 | 文件 | 动作 |
|---|---|---|
| ① | `gp_pl_char_card.dart:336` | `'保存到已保存'` → `'保存到角色卡'`（1 行，零测试破坏） |
| ② | `room_layout.dart:208-209` + `gp_pl_sketch.dart` / `gp_pl_notes.dart` | 删两个叶子节点；两 widget 加 `fill` 模式（`Expanded` 画布/列表）；按钮 → `openRoomSlotFullscreen`（`room_layout.dart:516-526`，已重提供 RoomScope） |
| ③ | `room_layout.dart:207` + `room_game_page.dart:971-973` + `room_ui_local.dart` | 删 `gpPlCombat` 叶子；`gpPlMap` 分支改为 `isCombat(state) ? _plCombatStageCell(...) : _mapStage(readOnly:true)`；`_combatStageCell` 加 `bool readOnly` 参数（**玩家传 true，否则玩家能画公开素材=权限事故**）；新增 `plCombatPanelCollapsed`（默认 `true`=收起） |
| ④ | `room_layout.dart:223` + `room_request_watcher.dart:347-371` | 删 dock 的 `gpStatus` 节点；**★ 必改**：挂载预置 `_seen` 的例外从「仅 KP pending」扩到「玩家/旁观不预置」，否则进页面时已存在的请求永远点不到（弹窗不弹、卡片没了） |
| ⑤ | `room_layout.dart:201-211` + `gp_pl_mates.dart` + `room_game_page.dart:920` | 右列改 `RoomStackNode([gpPlScene flex100, gpPlMates flex1])`；`gp_pl_mates` 收起实现按 D7 复刻；`_slotView` 的紧约束例外加 `gpPlMates && !matesOpen`；**`roomDockMinWidthOf(gpPlScene)` 288→260**（1024×768 实测格宽 279.5 < 288 会 tooNarrow） |
| ⑥a | `gp_feeds.dart:536-543/602-626` | 加显式 `bool _stick = true`；`_tailChanged && _stick` 才跳；`UserScrollNotification` 时按 `pixels >= max-8` 更新；删掉 `_correctBottomAfterLayout` 的 `>1dp` 静默早退；花幸运 `onTap` 里先 `_stick = true` |
| ⑥b | `gp_feeds.dart:355-370` | 全屏从 `showRoomSheet` 改 `showFullscreenReader`（真路由+紧约束），`FeedList(scrollable:true)` 自然首帧贴底 |
| ⑦ | `gp_feeds.dart:373-393` + `room_panel_kit.dart` | `GpFeeds` 加 `fill` 模式：`Expanded(FeedList) + 底部输入行`；`SectionBox` 加 `bool expand=false`（默认逐字不变）；只有玩家 dock 的两个信息流传 `fill:true` |

### 需求 4（KP 折叠档 2 项）
| 项 | 文件 | 动作 |
|---|---|---|
| ① | `room_layout.dart`（kpSlots 白名单）+ `room_game_page.dart`（`_foldedContent`）+ `gp_kp_tools.dart` | `RoomKeys.kpSlots` 不删元素、加进「常驻展开白名单」；`_foldedContent` 白名单加 `gpKpTools`；`gpMap` 格渲染组合格；`gpKpTools` 从方块列表摘掉（若分支里显式排除）；`GpKpTools` 接受外部约束（不可滚→可滚） |
| ② | `room_music_ports.dart` + `room_music_controller.dart` + `sheet_music.dart` | 端口新增 `resume()`（`AudioPlayer.resume`）+ 播放态真源；`MusicConsoleController` 加 `state` getter（读端口）、`play()` 加 resume 分支；`MusicSceneQuickPanel` 加播放/暂停/停止三按钮 + 当前曲目/场景名；**`test/support/room_ui_harness.dart` 的 `FakeMusicPort` 必须同步实现 `resume`** |

### 需求 5（结团停 BGM）
`room_entry_page.dart`：`_onSessionChanged` 里 `musicPort.stop()`（D11 位置）+ `dispose()` 兜底；`sheet_kp_panel.dart:403` 改 `dangerAction`（D12）。

---

## 2. 执行切分（两波，热点文件独占）

### 第一波（4 路并行，文件集零重叠）
| 工 | 范围 | 独占文件 | 需求 |
|---|---|---|---|
| **A** | 对抗反击伤害 + 结团停 BGM | `sheets/sheet_opposed.dart`、`room_request_watcher.dart`、`domain/room_model_host_intent.dart`、`domain/room_model_actions_combat.dart`、`room_entry_page.dart`、`sheets/sheet_kp_panel.dart`、`test/support/room_ui_harness.dart`（FakeMusicPort 除外，归 D） | 1 + 5 + 3④（watcher 部分） |
| **B** | 事件横幅（纯新增） | 新增 `critical_event_tracker.dart`、`event_banner_copy.dart`、`widgets/room_event_banner.dart`；改 `lib/ui/art.dart`（只加常量） | 2 |
| **C** | 玩家侧组件层 | `widgets/gp_feeds.dart`、`gp_pl_sketch.dart`、`gp_pl_notes.dart`、`gp_pl_char_card.dart`、`gp_pl_mates.dart`、`widgets/room_panel_kit.dart` | 3①②⑤(组件)⑥⑦ |
| **D** | BGM 控制（纯音乐层） | `room_music_ports.dart`、`room_music_controller.dart`、`sheets/sheet_music.dart`、`test/support/room_ui_harness.dart`（FakeMusicPort 加 resume） | 4② |

### 第二波（1 路，收口三个热点文件）
| 工 | 独占文件 | 内容 |
|---|---|---|
| **E** | `widgets/room_layout.dart`、`room_game_page.dart`、`room_ui_local.dart`、`gp_kp_tools.dart` | 需求 3②③④⑤ 的布局声明接线、需求 2 的 banners 队列+overlay+watcher 挂载、需求 4① 组合格 |

派 E 时必须等 A/B/C/D 回报（依赖它们的字段名与签名）。

---

## 3. 硬约束（全员遵守）

1. **domain 出站事件与 log 文案被 259 条 oracle 锁死**：`test/fixtures/room_actions.json` 逐字节比对。**不许改任何既有 log 文案、不许新增 RoomEvt/RoomIntent 成员**（例外：`confirmPending` 合并 defender.damage 不改事件形状）。
2. `kRoomPolicy.length == 62`、`RoomEvt.values.length == 28`、`RoomIntent.values.length == 13` 逐字不变；`RoomKeys.plSlots`/`kpSlots` 枚举元素不删（只从 dock 声明里删节点）。
3. `room_notice_overlay.dart` 的 `IgnorePointer` 穿透被 `test/room_notice_overlay_test.dart:108-141` 锁死；`kOptoastTtl=2s`、40 字截断、`flood>6` 被 `p11_pv1a_optoast_tracker_test.dart:164` 锁死 —— **本批不动 optoast，新开 banners 通路**。
4. 固定尺寸控件在 textScaler 1.3/1.5/2.0 下不溢出；只用 `MediaQuery.withClampedTextScaling(maxScaleFactor:1.0)` 包该控件子树；禁 `ClipRect` 硬裁。
5. 不许跑 `flutter test` 做全量（留给 QA 独占窗口）；工程师只做代码 + 静态自检（`dart analyze` 单文件可选）。
6. 不许改 `pubspec.yaml`（`e_game/` 已声明，新图直接放进去）；不许改 `pubspec.lock`。
7. **API KEY 绝不写入任何文件**（勘察报告已提醒：本轮明文贴出过，建议用户后续轮换）。
8. 源码门禁：`room_game_page.dart` 必须仍含字面量 `final squares = roomOrderedContentSlots(`（`p10_t3b_rule_diff_test.dart:749-767`）；`sheet_music.dart` 禁出现 `Timer` / `showDialog` / `dart:io` / 「下一期」「后续版本提供」字样。

---

## 4. 已知会红的测试（QA 同步改）

| 测试 | 原因 |
|---|---|
| `p10_t3_layout_test.dart:111-130` | 玩家 dock 落位表逐格相等（②③④⑤ 删/改节点） |
| `p10_t3_layout_test.dart:132-166` | 13 个容器各一个（②④ 后变少） |
| `room_ui_wiring_test.dart:110-131` | 逐块点名 `gpPlCombat`/`gpPlSketch`/`gpPlNotes`/`gpStatus` |
| `room_ui_layout_test.dart:436-460` | 量 13 个容器 Rect |
| `room_ui_layout_test.dart:158-159/165` | 折叠档展开列表含 `gpKpTools`、容器数 7→6（需求 4①） |
| `p16_button_unify_test.dart:681-685` | `gpPlScene` 的 Rect 与 roll 宽度（⑤ 拉长后需跑一遍确认，宽度不变大概率绿） |
| `p10_t7_c_feeds_test.dart` / `p11_pv3_fullscreen_tail_test.dart` / `room_ui_feeds_test.dart` | FeedList 贴底/上滚不抢/全屏贴底（⑥⑦ 改动后**必须全绿**，这是回归网） |
