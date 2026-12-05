// ============================================================
// art.dart — 美术资源路径的**单一真源** + 安全加载组件
//
// 为什么集中在这里：
//   · 资源路径散落在各页面会让改名变成全库搜索；这里一处改完全生效。
//   · `Image.asset` 直接写死路径，缺图时会在运行期抛异常；本文件统一用
//     [ArtImage] 兜底 —— 缺图/解码失败都只是**不显示**，绝不让页面崩。
//     widget 测试里资源可能不可用，这条兜底同时保护 1565 组测试。
//
// 资源来源：`ui_asset_plan.md` 清单 → `ui_assets/` 素材包 →
//   压缩后落到 `assets/images/`（转 WebP 控制包体，18.4MB → 6.1MB）。
// ============================================================

import 'package:flutter/material.dart';

import '../skin.dart';
import 'skin_decor.dart';

/// 2.51.0 皮肤化：非默认皮肤下，**装饰类**图片槽位改画皮肤专属矢量装饰，
/// **插画类**走双色调染色；**房间（d_lobby / e_game）与规则选择页（g_rules）
/// 的美术保持经典位图** —— 用户明确允许这两处保留规则风格，且
/// `gp_dice_bar.dart` 有 sha256 基线测试冻结，不能改。
///
/// 为什么按路径前缀分类而不是逐个调用点传参：调用点有几十处，按前缀分类
/// 一处生效、零调用点改动；前缀都是 `分组_用途` 的稳定命名，改名会在这里
/// 一起暴露出来。
enum _ArtKind { keep, decor, illustration }

_ArtKind _kindOf(String path) {
  if (SkinRuntime.skin == AppSkin.classic) return _ArtKind.keep;
  // ★ 2.51.0（克苏鲁 / 龙与地下城）：克苏鲁 / 龙与地下城都有自己的
  //   背景 / 分区横幅 / 入口横幅 / 卡面 / 向导头图（见下面的主题美术块），
  //   所以那五个槽位**不再**列在这里 —— 它们直接贴主题位图。
  //   下面这些槽位**没有**主题位图，而且都是「小控件 / 需要拉伸的长条」，
  //   用位图会出脏像素或变形，所以统一交给 SkinDecorBox 画矢量
  //   （这是主题美术清单里明确的做法）。
  const List<String> decor = <String>[
    'e19_panel_frame', // 栏位卡片边框（BoxFit.fill 拉伸）
    'e20_btn', // 按钮底板（2:1 拉伸）
    'e6_topbar', // 房间顶栏（4:1 拉伸）
    'e7_status_bar', // 状态条（4:1 拉伸）
    'e8_dice_bar', // 骰子栏（4:1 拉伸）
    'e16_toolbar', // 工具栏（8:1 拉伸）
    'f1_sheet_header', // 弹层头图（16:9 / 4:1）
    'f6_divider', // 分隔线（3:1 拉伸）
    'c3_wizard_progress', // 进度轨（12:1 拉伸）
    'b2_card_tile', // 卡槽条（6:1）
    'b5_avatar_frame', // 圆形头像框（小控件）
    'd4_lobby_seat', // 座位框（3:4）
    'e10_kp_tools', // KP 工具面板框（3:4）
    'e11_seat_card', // 座位卡（3:4）
    'e12_pl_char_card', // 玩家角色卡（3:4）
    'e17_scene_check', // 场景检定卡（3:2）
  ];
  for (final String k in decor) {
    if (path.contains(k)) return _ArtKind.decor;
  }
  const List<String> illus = <String>[
    'a5_home_empty_cards',
    'a6_home_empty_valhalla',
    'c4_wizard_done',
    'c7_ai_loading',
    'b4_avatar_default',
    'b8_ripped_stamp',
    'f5_state_error',
    'b3_card_back', // 卡背：保留构图，用双色调拉进主题色
    // ★ 2.51.0：场景插画（6 张舞台 + 空舞台）不重新出图，用双色调**按主题
    //   染色** —— 构图与光影都是现成的好图，只换色调，比 AI 再出 7 张
    //   更省、也更统一（主题位图只留给版面级的大图）。
    'e3_stage_default',
    'e4_stage_',
    'e5_stage_empty',
  ];
  for (final String k in illus) {
    if (path.contains(k)) return _ArtKind.illustration;
  }
  return _ArtKind.keep;
}

/// 所有资源路径。命名与清单一致：`分组_用途_比例`。
class Art {
  const Art._();

  // ---------- A 首页 ----------
  static const String appBg = 'assets/images/a_home/a1_app_bg_9x16.webp';
  static const String appBgLight = 'assets/images/a_home/a1_app_bg_light_9x16.webp';
  static const String homeHeader = 'assets/images/a_home/a2_home_header_3x1.webp';
  static const String sectionHeader = 'assets/images/a_home/a3_section_header_6x1.webp';
  static const String emptyCards = 'assets/images/a_home/a5_home_empty_cards_1x1.png';
  static const String emptyValhalla = 'assets/images/a_home/a6_home_empty_valhalla_1x1.png';

  // 首页两个分类的分区头图（6:1 细长装饰条，文字由 App 渲染）
  static const String sectionAdventure =
      'assets/images/a_home/a3_section_adventure_6x1.webp';
  static const String sectionAdventureLight =
      'assets/images/a_home/a3_section_adventure_light_6x1.webp';
  static const String sectionArchive =
      'assets/images/a_home/a3_section_archive_6x1.webp';
  static const String sectionArchiveLight =
      'assets/images/a_home/a3_section_archive_light_6x1.webp';

  // ============================================================
  // 主题专属美术（AI 生图 / gpt-image-2.6）
  //
  // ★ 这些图里**没有任何文字**：标题、副标题、按钮文案全部由 App 渲染，
  //   后期改文案不需要重新出图。
  // ★ 路径前缀 `assets/images/<skin>/`：`_kindOf` 对它们返回 `keep`，
  //   即**直接贴位图**（不参与旧皮肤的矢量替代 / 双色调），所以换图
  //   不用改渲染层；只有没配主题图的槽位才走矢量装饰。
  // ★ 小按钮 / 需要拉伸的位图**不用 AI 生图**（会出脏像素、位图拉伸会
  //   变形），一律由 `ui/skin_decor.dart` 画矢量。
  // ============================================================

  // ---- 克苏鲁的呼唤 ----
  static const String cocBg = 'assets/images/coc/coc_bg_9x16.webp';
  static const String cocSection = 'assets/images/coc/coc_section_6x1.webp';
  static const String cocBannerRoom = 'assets/images/coc/coc_banner_room_2x1.webp';
  static const String cocBannerAi = 'assets/images/coc/coc_banner_ai_2x1.webp';
  static const String cocBannerRandom =
      'assets/images/coc/coc_banner_random_2x1.webp';
  static const String cocBannerWizard =
      'assets/images/coc/coc_banner_wizard_2x1.webp';
  static const String cocBannerCards =
      'assets/images/coc/coc_banner_cards_2x1.webp';
  static const String cocBannerValhalla =
      'assets/images/coc/coc_banner_valhalla_2x1.webp';
  static const String cocCardFace = 'assets/images/coc/coc_card_face_3x4.webp';
  static const String cocEmpty = 'assets/images/coc/coc_empty_1x1.webp';
  static const String cocWizardHeader =
      'assets/images/coc/coc_wizard_header_3x1.webp';
  static const String cocRoomEntry = 'assets/images/coc/coc_room_entry_3x1.webp';
  static const String cocLobbyHeader =
      'assets/images/coc/coc_lobby_header_16x9.webp';
  static const String cocGameBg = 'assets/images/coc/coc_game_bg_9x16.webp';

  // ---- 龙与地下城 ----
  static const String dndBg = 'assets/images/dnd/dnd_bg_9x16.webp';
  static const String dndSection = 'assets/images/dnd/dnd_section_6x1.webp';
  static const String dndBannerRoom = 'assets/images/dnd/dnd_banner_room_2x1.webp';
  static const String dndBannerAi = 'assets/images/dnd/dnd_banner_ai_2x1.webp';
  static const String dndBannerRandom =
      'assets/images/dnd/dnd_banner_random_2x1.webp';
  static const String dndBannerWizard =
      'assets/images/dnd/dnd_banner_wizard_2x1.webp';
  static const String dndBannerCards =
      'assets/images/dnd/dnd_banner_cards_2x1.webp';
  static const String dndBannerValhalla =
      'assets/images/dnd/dnd_banner_valhalla_2x1.webp';
  static const String dndCardFace = 'assets/images/dnd/dnd_card_face_3x4.webp';
  static const String dndEmpty = 'assets/images/dnd/dnd_empty_1x1.webp';
  static const String dndWizardHeader =
      'assets/images/dnd/dnd_wizard_header_3x1.webp';
  static const String dndRoomEntry = 'assets/images/dnd/dnd_room_entry_3x1.webp';
  static const String dndLobbyHeader =
      'assets/images/dnd/dnd_lobby_header_16x9.webp';
  static const String dndGameBg = 'assets/images/dnd/dnd_game_bg_9x16.webp';

  /// 按「主题」取图：默认主题按亮度在两张经典图里挑，克苏鲁 / 龙与地下城
  /// 各有固定的一张（它们是单版主题，不带亮 / 暗两套）。
  static String themed(
    String classicDark,
    String? classicLight,
    String coc,
    String dnd,
    Brightness b,
  ) {
    switch (SkinRuntime.skin) {
      case AppSkin.coc:
        return coc;
      case AppSkin.dnd:
        return dnd;
      case AppSkin.classic:
        return pick(classicDark, classicLight, b);
    }
  }

  /// 「开始冒险」分区头图（默认两版 / 克苏鲁 / 龙与地下城）
  static String sectionAdventureFor(Brightness b) =>
      themed(sectionAdventure, sectionAdventureLight, cocSection, dndSection, b);

  /// 「角色档案」分区头图（同上）
  static String sectionArchiveFor(Brightness b) =>
      themed(sectionArchive, sectionArchiveLight, cocSection, dndSection, b);

  static const String bannerRoom = 'assets/images/a_home/a_home_banner_room_2x1.webp';
  static const String bannerAi = 'assets/images/a_home/a_home_banner_ai_2x1.webp';
  static const String bannerRandom = 'assets/images/a_home/a_home_banner_random_2x1.webp';
  static const String bannerWizard = 'assets/images/a_home/a_home_banner_wizard_2x1.webp';
  static const String bannerValhalla = 'assets/images/a_home/a_home_banner_valhalla_2x1.webp';

  // 亮色皮肤的同款横幅（同一套几何锁定，只换配色）
  static const String bannerRoomLight =
      'assets/images/a_home/a_home_banner_room_light_2x1.webp';
  static const String bannerAiLight = 'assets/images/a_home/a_home_banner_ai_light_2x1.webp';
  static const String bannerRandomLight =
      'assets/images/a_home/a_home_banner_random_light_2x1.webp';
  static const String bannerWizardLight =
      'assets/images/a_home/a_home_banner_wizard_light_2x1.webp';
  static const String bannerValhallaLight =
      'assets/images/a_home/a_home_banner_valhalla_light_2x1.webp';

  /// 按当前主题取入口横幅。
  ///
  /// 默认皮肤按亮度在传入的两张经典图之间挑；克苏鲁 / 龙与地下城按
  /// **经典图路径**换成同一语义的主题横幅（查不到就回退默认 ——
  /// 宁可图不对味，也不要空白块）。
  static String banner(String dark, String light, Brightness b) {
    if (SkinRuntime.skin != AppSkin.classic) {
      final bool coc = SkinRuntime.skin == AppSkin.coc;
      if (dark == bannerRoom) return coc ? cocBannerRoom : dndBannerRoom;
      if (dark == bannerAi) return coc ? cocBannerAi : dndBannerAi;
      if (dark == bannerRandom) return coc ? cocBannerRandom : dndBannerRandom;
      if (dark == bannerWizard) return coc ? cocBannerWizard : dndBannerWizard;
      if (dark == bannerValhalla) {
        return coc ? cocBannerValhalla : dndBannerValhalla;
      }
    }
    return b == Brightness.dark ? dark : light;
  }

  /// 按当前主题取全站背景图。
  static String appBgFor(Brightness b) =>
      themed(appBg, appBgLight, cocBg, dndBg, b);

  /// 按当前皮肤取同一用途的两套图。
  ///
  /// [light] 传 `null` 表示「还没有亮色版」—— 此时回退暗色图（宁可图不对味，
  /// 也不要整块空白：`ArtImage` 缺图是静默不显示的）。
  static String pick(String dark, String? light, Brightness b) =>
      b == Brightness.dark ? dark : (light ?? dark);

  // ---------- B 角色卡 ----------
  static const String cardFace = 'assets/images/b_card/b1_card_face_3x4.webp';
  static const String cardFaceLight =
      'assets/images/b_card/b1_card_face_light_3x4.webp';
  static const String cardTile = 'assets/images/b_card/b2_card_tile_6x1.webp';
  static const String cardBack = 'assets/images/b_card/b3_card_back_3x4.webp';
  static const String cardBackLight =
      'assets/images/b_card/b3_card_back_light_3x4.webp';
  static const String avatarDefault = 'assets/images/b_card/b4_avatar_default_1x1.png';
  static const String avatarFrame = 'assets/images/b_card/b5_avatar_frame_1x1.png';
  static const String rippedStamp = 'assets/images/b_card/b8_ripped_stamp_1x1.png';

  /// 卡面底纹（默认两版 / 克苏鲁 / 龙与地下城）
  static String cardFaceFor(Brightness b) =>
      themed(cardFace, cardFaceLight, cocCardFace, dndCardFace, b);

  /// 卡背（两套皮肤）
  ///
  /// 主题皮肤没有单独的卡背图：直接复用同主题的卡面框 —— 卡背只在一处
  /// 占位用，复用比例一致的 3:4 框比回退到「经典皮肤的金框」更不跳。
  static String cardBackFor(Brightness b) =>
      themed(cardBack, cardBackLight, cocCardFace, dndCardFace, b);

  // ---------- C 车卡 ----------
  static const String wizardHeader = 'assets/images/c_wizard/c1_wizard_header_3x1.webp';
  static const String wizardHeaderLight =
      'assets/images/c_wizard/c1_wizard_header_light_3x1.webp';

  /// 向导头图（默认两版 / 克苏鲁 / 龙与地下城）
  static String wizardHeaderFor(Brightness b) => themed(
      wizardHeader, wizardHeaderLight, cocWizardHeader, dndWizardHeader, b);
  static const String wizardProgress = 'assets/images/c_wizard/c3_wizard_progress_12x1.webp';
  static const String wizardDone = 'assets/images/c_wizard/c4_wizard_done_1x1.png';
  static const String aiLoading = 'assets/images/c_wizard/c7_ai_loading_1x1.png';

  // ---------- 首页「角色档案」两个入口横幅（2:1，两套皮肤） ----------
  //
  // 规则卡面（`ruleCardFor`）在下方 `_ruleCards` 表里实现，
  // 这里只保留首页用的两张，避免同文件两套映射。

  /// 首页「已保存的角色卡」入口横幅。
  static const String homeBannerCards =
      'assets/images/a_home/a_home_banner_cards_2x1.webp';
  static const String homeBannerCardsLight =
      'assets/images/a_home/a_home_banner_cards_light_2x1.webp';

  static String homeBannerCardsFor(Brightness b) => themed(
      homeBannerCards, homeBannerCardsLight, cocBannerCards, dndBannerCards, b);

  /// 首页「英灵殿」入口横幅（2:1，两套皮肤）。素材早已入包，此前未接。
  static const String homeBannerValhalla =
      'assets/images/a_home/a_home_banner_valhalla_2x1.webp';
  static const String homeBannerValhallaLight =
      'assets/images/a_home/a_home_banner_valhalla_light_2x1.webp';

  static String homeBannerValhallaFor(Brightness b) => themed(homeBannerValhalla,
      homeBannerValhallaLight, cocBannerValhalla, dndBannerValhalla, b);

  // ---------- D 房间招募期 ----------
  /// 房间入口页头图（创建 / 加入那一页）。两套皮肤各一张：
  /// 暗色是原来的金色线稿酒馆长桌；亮色是 P11 补的暖米色日光版 ——
  /// 原先亮色复用暗色图，在象牙底上像一块"黑色补丁"（用户明确提过）。
  static const String roomEntryHeader =
      'assets/images/d_lobby/d1_room_entry_header_3x1.webp';
  static const String roomEntryHeaderLight =
      'assets/images/d_lobby/d1_room_entry_header_light_3x1.webp';

  static String roomEntryHeaderFor(Brightness b) => themed(
      roomEntryHeader, roomEntryHeaderLight, cocRoomEntry, dndRoomEntry, b);

  static const String lobbyHeader = 'assets/images/d_lobby/d2_lobby_header_16x9.webp';
  static const String lobbyHeaderLight =
      'assets/images/d_lobby/d2_lobby_header_light_16x9.webp';

  /// 大厅头图（默认两版 / 克苏鲁 / 龙与地下城）
  static String lobbyHeaderFor(Brightness b) => themed(
      lobbyHeader, lobbyHeaderLight, cocLobbyHeader, dndLobbyHeader, b);
  static const String lobbySeat = 'assets/images/d_lobby/d4_lobby_seat_3x4.webp';

  // ---------- E 房间游戏期 ----------
  static const String gameBg = 'assets/images/e_game/e1_game_bg_9x16.webp';
  static const String gameBgLight = 'assets/images/e_game/e1_game_bg_light_9x16.webp';
  static const String gameBgLand = 'assets/images/e_game/e2_game_bg_land_16x9.webp';
  static const String gameBgLandLight =
      'assets/images/e_game/e2_game_bg_land_light_16x9.webp';

  /// 游戏页背景（两套皮肤 × 横竖两版）。
  /// [landscape] 为 true 时按屏幕方向取 16:9 横版，避免 9:16 竖图在横屏被
  /// `BoxFit.cover` 上下各裁约 31%；横屏暗 / 亮各有一张专属横版，亮色不再
  /// 回退竖版（P15：让金色装饰在两台设备 × 横竖两种朝向下都完整可见）。
  /// 竖屏仍取 9:16 竖版，暗 / 亮各一张，逻辑逐字不变。
  static String gameBgFor(Brightness b, {bool landscape = false}) {
    // 主题皮肤只有一张 9:16 竖版：横屏时用同一张 `BoxFit.cover` 居中裁切
    // （AI 图居中构图，裁掉上下 31% 仍然成立），不回退经典皮肤的横版图。
    if (SkinRuntime.skin != AppSkin.classic) {
      return themed(gameBg, gameBgLight, cocGameBg, dndGameBg, b);
    }
    if (!landscape) return pick(gameBg, gameBgLight, b);
    return pick(gameBgLand, gameBgLandLight, b);
  }
  static const String stageDefault = 'assets/images/e_game/e3_stage_default_16x9.webp';
  static const List<String> stageSets = <String>[
    'assets/images/e_game/e3_stage_default_16x9.webp',
    'assets/images/e_game/e4_stage_forest_16x9.webp',
    'assets/images/e_game/e4_stage_cellar_16x9.webp',
    'assets/images/e_game/e4_stage_library_16x9.webp',
    'assets/images/e_game/e4_stage_coast_16x9.webp',
    'assets/images/e_game/e4_stage_street_16x9.webp',
  ];
  static const String stageEmpty = 'assets/images/e_game/e5_stage_empty_1x1.png';
  static const String topbar = 'assets/images/e_game/e6_topbar_4x1.webp';
  static const String statusBar = 'assets/images/e_game/e7_status_bar_4x1.webp';
  static const String diceBar = 'assets/images/e_game/e8_dice_bar_4x1.webp';
  static const String kpTools = 'assets/images/e_game/e10_kp_tools_3x4.webp';
  static const String seatCard = 'assets/images/e_game/e11_seat_card_3x4.webp';
  static const String plCharCard = 'assets/images/e_game/e12_pl_char_card_3x4.webp';
  static const String toolbar = 'assets/images/e_game/e16_toolbar_8x1.webp';
  static const String sceneCheck = 'assets/images/e_game/e17_scene_check_3x2.webp';

  // ---- 栏位面板装饰边框（暗 / 亮两套，1:1 方形，供 SectionBox 铺底）----
  // 用于跑团房间所有栏位卡片（KP + 玩家视角、各弹层 SectionBox 共用）。
  // 用 `BoxFit.fill` 拉伸铺满卡片：四角花饰固定在四角，中央为平静渐变，
  // 因此任意长宽比都不丢边框、也不喧宾夺主（中央留白给正文）。
  static const String panelFrameDark =
      'assets/images/e_game/e19_panel_frame_dark_1x1.webp';
  static const String panelFrameLight =
      'assets/images/e_game/e19_panel_frame_light_1x1.webp';

  /// 栏位卡片底纹（按当前皮肤取；缺亮色版则回退暗色）。
  static String panelFrameFor(Brightness b) =>
      pick(panelFrameDark, panelFrameLight, b);

  /// 栏位卡片装饰双线金框的线色（暗/亮各一，取主题金）。
  /// 暗底金 #D4A94A、亮底金 #B8873A —— 与 AppPalette 一致。
  static const Color panelLineDark = Color(0xFFD4A94A);
  static const Color panelLineLight = Color(0xFFB8873A);

  /// 按皮肤取装饰框线色。
  ///
  /// ★ 2.51.0：默认皮肤仍是暗金 / 亮金两个固定值（房间那批几何与颜色断言
  ///   依赖它）；非默认皮肤改用当前色板的强调色，否则墨纸 / 星穹下房间的
  ///   矢量双线框还是金色，会和靛青 / 星辉青的控件色打架。
  static Color frameLineColorFor(Brightness b) {
    if (SkinRuntime.skin != AppSkin.classic) return SkinRuntime.palette.gold;
    return b == Brightness.dark ? panelLineDark : panelLineLight;
  }

  // ---- 按钮底板纹理（暗 / 亮两套，2:1 宽版，供 RoomButtonSkin 铺底）----
  // 一条细金描边内框 + 极轻的顶部高光（emboss），中央平整留给图标与文字。
  // 铺在所有 RoomTap（140+ 个可点件）的底色上，视觉与栏位边框统一为维多利亚金线。
  static const String btnPlateDark =
      'assets/images/e_game/e20_btn_dark_2x1.webp';
  static const String btnPlateLight =
      'assets/images/e_game/e20_btn_light_2x1.webp';

  /// 按钮底板纹理（按当前皮肤取；缺亮色版则回退暗色）。
  static String btnPlateFor(Brightness b) =>
      pick(btnPlateDark, btnPlateLight, b);



  // ---- P20 需求 2：5 类关键事件横幅的 16:9 底图 ----
  // 文字**由 App 生成并画在图下方**（不烘焙进图里），所以这 5 张只出画面。
  // ★ 纯 Dart 的 `critical_event_tracker.dart` 里有一份逐字相同的镜像
  //   （`EventBannerArt`，因为那个文件不能 import 本文件——本文件带
  //   `package:flutter`）。改动路径时**两处一起改**；也可以在接 tracker 时
  //   用 `CriticalEventTracker(artOf: ...)` 注入这里的常量，让 `Art` 保持
  //   单一真源。
  /// 进入战斗。
  static const String e18BannerCombat =
      'assets/images/e_game/e18_banner_combat_16x9.webp';

  /// 战斗结束。
  static const String e18BannerCombatEnd =
      'assets/images/e_game/e18_banner_combat_end_16x9.webp';

  /// 角色死亡。
  static const String e18BannerDeath =
      'assets/images/e_game/e18_banner_death_16x9.webp';

  /// 临时 / 不定疯狂、获得新疯狂症状。
  static const String e18BannerMadness =
      'assets/images/e_game/e18_banner_madness_16x9.webp';

  /// 永久疯狂（SAN 归零 → 撕卡）。
  static const String e18BannerRipped =
      'assets/images/e_game/e18_banner_ripped_16x9.webp';

  // ---- 2.51.4：5 类关键事件横幅的主题版（16:9，与经典版同构图口径：
  //   中央留暗给文字、上下左右有戏）----
  static const String cocBannerCombat =
      'assets/images/coc/coc_event_combat_16x9.webp';
  static const String cocBannerCombatEnd =
      'assets/images/coc/coc_event_combat_end_16x9.webp';
  static const String cocBannerDeath =
      'assets/images/coc/coc_event_death_16x9.webp';
  static const String cocBannerMadness =
      'assets/images/coc/coc_event_madness_16x9.webp';
  static const String cocBannerRipped =
      'assets/images/coc/coc_event_ripped_16x9.webp';

  static const String dndBannerCombat =
      'assets/images/dnd/dnd_event_combat_16x9.webp';
  static const String dndBannerCombatEnd =
      'assets/images/dnd/dnd_event_combat_end_16x9.webp';
  static const String dndBannerDeath =
      'assets/images/dnd/dnd_event_death_16x9.webp';
  static const String dndBannerMadness =
      'assets/images/dnd/dnd_event_madness_16x9.webp';
  static const String dndBannerRipped =
      'assets/images/dnd/dnd_event_ripped_16x9.webp';

  /// 事件横幅按皮肤取图。
  ///
  /// ★ 传入的是**经典**路径（`Art.e18Banner*`，也可能是纯 Dart 的
  ///   `critical_event_tracker.dart` 里那份逐字镜像），按路径等值判断换成
  ///   主题图；未知路径原样返回（默认皮肤因此逐字不变）。
  static String eventBannerFor(String classicAsset) {
    if (SkinRuntime.skin == AppSkin.classic) return classicAsset;
    final bool coc = SkinRuntime.skin == AppSkin.coc;
    if (classicAsset == e18BannerCombat) {
      return coc ? cocBannerCombat : dndBannerCombat;
    }
    if (classicAsset == e18BannerCombatEnd) {
      return coc ? cocBannerCombatEnd : dndBannerCombatEnd;
    }
    if (classicAsset == e18BannerDeath) {
      return coc ? cocBannerDeath : dndBannerDeath;
    }
    if (classicAsset == e18BannerRipped) {
      return coc ? cocBannerRipped : dndBannerRipped;
    }
    if (classicAsset == e18BannerMadness) {
      return coc ? cocBannerMadness : dndBannerMadness;
    }
    return classicAsset;
  }

  // ---------- F 通用 ----------
  static const String sheetHeader = 'assets/images/f_common/f1_sheet_header_16x9.webp';
  static const String sheetHeaderLight =
      'assets/images/f_common/f1_sheet_header_light_4x1.webp';
  static const String stateLoading = 'assets/images/f_common/f3_state_loading_1x1.png';
  static const String stateEmpty = 'assets/images/f_common/f4_state_empty_1x1.png';
  static const String stateError = 'assets/images/f_common/f5_state_error_1x1.png';
  static const String stateErrorLight =
      'assets/images/f_common/f5_state_error_light_1x1.png';

  /// 错误态插画（两套皮肤）
  static String stateErrorFor(Brightness b) =>
      pick(stateError, stateErrorLight, b);

  /// 空列表插画：「已保存的角色卡」空态（默认 / 克苏鲁 / 龙与地下城）。
  static String emptyCardsFor(Brightness b) =>
      themed(emptyCards, emptyCards, cocEmpty, dndEmpty, b);

  /// 空列表插画：「英灵殿」空态（同上，复用同主题的空态插画）。
  static String emptyValhallaFor(Brightness b) =>
      themed(emptyValhalla, emptyValhalla, cocEmpty, dndEmpty, b);

  /// 空列表插画（默认两版 / 克苏鲁 / 龙与地下城）。
  /// 主题皮肤没有单独出空态图时回退经典插画，由 `SkinDuotone` 拉进主题色。
  static String stateEmptyFor(Brightness b) =>
      themed(stateEmpty, stateEmpty, cocEmpty, dndEmpty, b);
  static const String divider = 'assets/images/f_common/f6_divider_3x1.webp';

  /// 弹层头图（两套皮肤）
  static String sheetHeaderFor(Brightness b) =>
      pick(sheetHeader, sheetHeaderLight, b);

  // ---------- G 规则系统卡面（规则选择页） ----------
  static const String ruleCardCoc7 = 'assets/images/g_rules/r1_coc7_2x1.webp';
  static const String ruleCardCoc7Light =
      'assets/images/g_rules/r1_coc7_light_2x1.webp';
  static const String ruleCardDnd5e = 'assets/images/g_rules/r2_dnd5e_2x1.webp';
  static const String ruleCardDnd5eLight =
      'assets/images/g_rules/r2_dnd5e_light_2x1.webp';
  static const String ruleCardCustom = 'assets/images/g_rules/r3_custom_2x1.webp';
  static const String ruleCardCustomLight =
      'assets/images/g_rules/r3_custom_light_2x1.webp';

  // 主题版规则卡面（2:1，1536x768）。规则选择页每张卡都跟着皮肤换图，
  // 否则默认主题的配色会孤零零地嵌在新主题里。
  static const String cocRuleCardCoc7 = 'assets/images/coc/coc_rule_coc7_2x1.webp';
  static const String cocRuleCardDnd5e =
      'assets/images/coc/coc_rule_dnd5e_2x1.webp';
  static const String cocRuleCardCustom =
      'assets/images/coc/coc_rule_custom_2x1.webp';
  static const String dndRuleCardCoc7 = 'assets/images/dnd/dnd_rule_coc7_2x1.webp';
  static const String dndRuleCardDnd5e =
      'assets/images/dnd/dnd_rule_dnd5e_2x1.webp';
  static const String dndRuleCardCustom =
      'assets/images/dnd/dnd_rule_custom_2x1.webp';

  /// 四套取值顺序固定为 [经典暗, 经典亮, 克苏鲁, 龙与地下城]。
  static const Map<String, List<String?>> _ruleCards = <String, List<String?>>{
    'coc7': <String?>[
      ruleCardCoc7,
      ruleCardCoc7Light,
      cocRuleCardCoc7,
      dndRuleCardCoc7,
    ],
    'dnd5e': <String?>[
      ruleCardDnd5e,
      ruleCardDnd5eLight,
      cocRuleCardDnd5e,
      dndRuleCardDnd5e,
    ],
    'custom': <String?>[
      ruleCardCustom,
      ruleCardCustomLight,
      cocRuleCardCustom,
      dndRuleCardCustom,
    ],
  };

  /// 某条规则的卡面图（2:1，按当前皮肤取）。
  ///
  /// 未登记的 id 回退到通用卡面底纹 —— 以后新增规则先有卡面再补图也不会空屏。
  static String ruleCardFor(String ruleId, Brightness b) {
    final List<String?>? four = _ruleCards[ruleId];
    if (four == null || four.length < 4) return cardFaceFor(b);
    return themed(four[0]!, four[1], four[2]!, four[3]!, b);
  }

  // ---------- 图标 ----------
  static String die(String name) => 'assets/images/icons/dice/$name.png';
  static String wizardIcon(String name) => 'assets/images/icons/wizard/$name.png';
  static String icon(String name) => 'assets/images/icons/general/$name.png';
  static String badge(String name) => 'assets/images/icons/badge/$name.png';
  static String shareState(String name) => 'assets/images/icons/share/$name.png';
}

/// 安全图片：缺图 / 解码失败 / 测试环境无 asset bundle 时**静默不显示**，
/// 绝不抛异常打断页面构建（这是能放心铺进全站的前提）。
class ArtImage extends StatelessWidget {
  const ArtImage(
    this.path, {
    super.key,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.alignment = Alignment.center,
    this.opacity,
    this.fallback,
  });

  final String path;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Alignment alignment;
  final double? opacity;

  /// 缺图 / 解码首帧前的替代内容。
  ///
  /// 默认 `null` → 保持老行为（铺一层跟随皮肤的表面色）。
  /// 需要「图没了也要有语义标记」的调用点可以传一个**矢量图标**；
  /// 不要传 emoji 文本 —— 各设备字形不一致，和线稿素材也不搭。
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final _ArtKind kind = _kindOf(path);

    // ★ 2.51.0：非默认皮肤下，装饰槽位不贴经典位图（配色会与墨纸 / 星穹
    //   打架），改画皮肤矢量装饰。矢量装饰里**不含任何文字**，标题仍由
    //   调用方渲染，方便后期改字。
    if (kind == _ArtKind.decor) {
      return SkinDecorBox(
        path: path,
        width: width,
        height: height,
        opacity: opacity,
      );
    }

    Widget img = Image.asset(
      path,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      filterQuality: FilterQuality.medium,
      // 缺图不是崩溃理由，但也**不能返回透明** —— 透明会露出父级深色底，
      // 在亮色皮肤下就是一块黑（用户亲眼所见）。这里同样铺皮肤表面色。
      errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
          fallback ??
          ColoredBox(
            color: Theme.of(c).colorScheme.surfaceContainerHighest,
          ),
      // ★ P8 修复「亮色下头图先是一块黑的，过一下才出来」：
      //   Image.asset 解码是**异步**的，第一帧到达前 Image 没有内容，
      //   于是露出父级底色 —— 暗色皮肤下正好是深蓝、亮色皮肤下就是一块
      //   突兀的黑。这里在解码期铺一层**跟随皮肤的**表面色，出图时再换成
      //   真图，视觉上就是「底色 → 淡入图片」，而不是「黑块 → 跳变」。
      frameBuilder: (BuildContext c, Widget child, int? frame, bool sync) {
        if (sync || frame != null) return child;
        return fallback ??
            ColoredBox(
              color: Theme.of(c).colorScheme.surfaceContainerHighest,
            );
      },
    );
    if (kind == _ArtKind.illustration) {
      img = ColorFiltered(
        colorFilter: SkinDuotone.filterFor(
          SkinRuntime.skin,
          SkinRuntime.palette,
        ),
        child: img,
      );
    }
    if (opacity != null) {
      img = Opacity(opacity: opacity!, child: img);
    }
    return img;
  }
}

/// 把图片铺成装饰背景（用于 Container.decoration）
DecorationImage? artDecoration(
  String path, {
  BoxFit fit = BoxFit.cover,
  Alignment alignment = Alignment.center,
  double opacity = 1,
}) {
  final _ArtKind kind = _kindOf(path);
  // 非默认皮肤：装饰槽位返回 null（调用方本来就是「有图贴图、没图纯色」），
  // 矢量装饰由 [SkinDecorBox] / [SkinBackdrop] 在 widget 层画。
  if (kind == _ArtKind.decor) return null;
  // 这里不能兜底错误，所以调用方仍需保证路径存在；
  // 缺图时 Flutter 只是在 decoration 层记一条错误，不会崩。
  return DecorationImage(
    image: AssetImage(path),
    fit: fit,
    alignment: alignment,
    opacity: opacity,
    colorFilter: kind == _ArtKind.illustration
        ? SkinDuotone.filterFor(SkinRuntime.skin, SkinRuntime.palette)
        : null,
    onError: (Object e, StackTrace? s) {},
  );
}
