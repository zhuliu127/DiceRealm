// ============================================================
// skin.dart — 主题定义：4 套主题 = 默认暗 / 默认亮 / 克苏鲁 / 龙与地下城
//
// ★ 为什么单独一个文件：
//   `theme.dart` 要 import `ui/art.dart`（背景图），而 `ui/art.dart`
//   需要知道「当前是哪套主题」才能决定贴哪张位图 / 画哪套矢量装饰。
//   把**纯数据**（枚举 / 色板 / 形状 / 当前状态）放这里，两边都只依赖本
//   文件，就不会有循环 import。
//
// ★ 四套主题：
//   · [AppSkin.classic] 默认：原有「深渊 / 羊皮卷」金线风格，含**暗、亮**
//     两版（设置页显示为两项）。色值与形状**逐值不变**（老用户零差异）。
//   · [AppSkin.coc] 克苏鲁的呼唤：固定**暗色**，青黑深渊 + 做旧黄铜 +
//     病态青绿，圆角小、描边硬（1920 年代档案卡）。
//   · [AppSkin.dnd] 龙与地下城：固定**亮色**，羊皮纸 + 酒红皮革 + 鎏金，
//     中等圆角、衬线标题（冒险者角色卡）。
//
// ★ 硬约束（改之前先读）：
//   1. `AppPalette.dark` / `AppPalette.light` 的每个色值**不许动** ——
//      `test/p16_wave1_theme_test.dart`、`test/qa_236_regression_test.dart`
//      逐字断言了 surface / onSurface 的十六进制。
//   2. 新主题只允许改「颜色 + 圆角 + 字体族」这类**装饰参数**，
//      绝不允许改任何布局（padding / 字号 / 高度），否则房间那 200+ 条
//      几何断言会整片红。
//   3. 文字永远由 App 渲染：主题美术资源里**不出现任何文字**（含印章、
//      符号字形），方便后期改文案。
//   4. 美术资源由 AI 生图（见素材清单）；小按钮 / 需要拉伸的位图
//      一律画矢量，不用位图，避免脏像素与拉伸变形。
// ============================================================

import 'package:flutter/material.dart';

/// 皮肤风格。每套都有亮、暗两个版本（共 6 套色板）。
enum AppSkin {
  /// 默认：原有「深渊 / 羊皮卷」金线风格，含亮、暗两版。
  classic,

  /// 克苏鲁的呼唤：1920 年代调查员，青黑深渊 + 做旧黄铜 + 病态绿雾。
  /// **固定暗色**（这套主题只有一版）。
  coc,

  /// 龙与地下城：羊皮纸 + 酒红皮革 + 鎏金，龙纹与哥特石雕。
  /// **固定亮色**（羊皮纸底，只有一版）。
  dnd;

  /// 持久化用的稳定 id（写进 settings.json，**不要**随枚举改名而改）。
  String get id => name;

  /// 设置页显示名。
  String get label => switch (this) {
        AppSkin.classic => '默认',
        AppSkin.coc => '克苏鲁的呼唤',
        AppSkin.dnd => '龙与地下城',
      };

  /// 设置页副标题（一句风味说明，不带 emoji）。
  String get tagline => switch (this) {
        AppSkin.classic => '金线 · 深渊与羊皮卷',
        AppSkin.coc => '黄铜 · 深渊雾',
        AppSkin.dnd => '鎏金 · 龙纹羊皮',
      };

  /// 固定亮度：非 null 时**忽略**旧的亮 / 暗设置（这两套主题各只有一版）。
  Brightness? get fixedBrightness => switch (this) {
        AppSkin.classic => null,
        AppSkin.coc => Brightness.dark,
        AppSkin.dnd => Brightness.light,
      };

  /// 从持久化的值解析；未知值一律回退默认皮肤（老版本写坏的键不会崩）。
  ///
  /// ★ 2.51.0 起 `ink` / `astral` 已下线：老 settings.json 里残留的这两个
  ///   值同样回退默认皮肤，不会卡在没有的主题上。
  static AppSkin fromId(Object? raw) {
    final String s = raw is String ? raw : '';
    for (final AppSkin e in AppSkin.values) {
      if (e.id == s) return e;
    }
    return AppSkin.classic;
  }
}

/// 皮肤的「形状」参数：圆角 / 标题字族 / 标题字距。
///
/// ★ 只含**装饰**参数。字号、间距、高度一律不在这里 —— 动那些等于动布局。
@immutable
class SkinShape {
  const SkinShape({
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    this.titleFontFamily,
    this.titleLetterSpacing = 0,
    this.borderWidth = 1,
  });

  /// 小圆角：输入框 / 按钮 / SnackBar。
  final double radiusSm;

  /// 中圆角：卡片 / 对话框。
  final double radiusMd;

  /// 大圆角：底部弹层。
  final double radiusLg;

  /// 标题字族；`null` = 系统默认无衬线（与旧版一致）。
  final String? titleFontFamily;

  /// 标题额外字距（旧版标题自带 1~2 的字距，这里是**叠加**值）。
  final double titleLetterSpacing;

  /// 描边粗细。
  final double borderWidth;

  /// 默认皮肤：与旧版 `Radii` 逐值一致（9 / 14 / 20）。
  static const SkinShape classic = SkinShape(
    radiusSm: 9,
    radiusMd: 14,
    radiusLg: 20,
    titleFontFamily: null,
    titleLetterSpacing: 0,
    borderWidth: 1,
  );

  /// 克苏鲁的呼唤：小圆角 + 衬线标题 + 略粗描边（做旧的硬边框）。
  static const SkinShape coc = SkinShape(
    radiusSm: 4,
    radiusMd: 8,
    radiusLg: 12,
    titleFontFamily: 'serif',
    titleLetterSpacing: 1.1,
    borderWidth: 1.2,
  );

  /// 龙与地下城：中等圆角 + 衬线标题（羊皮纸 / 皮革书页的柔和边缘）。
  static const SkinShape dnd = SkinShape(
    radiusSm: 7,
    radiusMd: 11,
    radiusLg: 16,
    titleFontFamily: 'serif',
    titleLetterSpacing: 0.8,
    borderWidth: 1.2,
  );

  static SkinShape of(AppSkin skin) => switch (skin) {
        AppSkin.classic => classic,
        AppSkin.coc => coc,
        AppSkin.dnd => dnd,
      };
}

/// 一套皮肤的完整色板。
///
/// 为什么是独立类而不是 Map：字段名即语义，写错会编译报错；
/// Map 写错键名只会在运行期变成 null，那种 bug 在深色主题里极难发现。
@immutable
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.bg,
    required this.bgGradA,
    required this.bgGradB,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.border,
    required this.borderStr,
    required this.text,
    required this.textDim,
    required this.textMute,
    required this.gold,
    required this.goldSoft,
    required this.goldStr,
    required this.teal,
    required this.tealSoft,
    required this.danger,
    required this.dangerSoft,
    required this.success,
    required this.successSoft,
    required this.arcane,
    required this.arcaneSoft,
    this.skin = AppSkin.classic,
    this.onGoldColor,
    this.onTealColor,
  });

  final Brightness brightness;

  /// 这套色板属于哪套皮肤（`Palette.use(p)` 靠它反推当前皮肤）。
  final AppSkin skin;

  final Color bg;
  final Color bgGradA;
  final Color bgGradB;
  final Color surface;
  final Color surface2;
  final Color surface3;

  final Color border;
  final Color borderStr;

  final Color text;
  final Color textDim;
  final Color textMute;

  /// 主强调色。默认皮肤下就是「金」；新皮肤下是各自的强调色（靛青 / 星辉青）。
  final Color gold;
  final Color goldSoft;

  /// 强调色的「文字版」：深色下更亮、浅色下更深，
  /// 否则强调色文字压在底色上会糊成一片。
  final Color goldStr;

  final Color teal;
  final Color tealSoft;
  final Color danger;
  final Color dangerSoft;
  final Color success;
  final Color successSoft;
  final Color arcane;
  final Color arcaneSoft;

  /// 强调色按钮上的前景色；`null` 时沿用旧版的「按亮度推导」。
  final Color? onGoldColor;

  /// 青色按钮上的前景色；`null` 时沿用旧版的「按亮度推导」。
  final Color? onTealColor;

  /// 强调色按钮上的前景色
  Color get onGold =>
      onGoldColor ??
      (brightness == Brightness.dark
          ? const Color(0xFF1A1408)
          : const Color(0xFF2A1D06));

  /// 青色按钮上的前景色
  Color get onTeal =>
      onTealColor ??
      (brightness == Brightness.dark
          ? const Color(0xFF06201C)
          : const Color(0xFF04241F));

  // ---------------- 默认皮肤 · 暗色：深渊 ----------------
  // ★ 逐值冻结：test/p16_wave1_theme_test.dart 断言 surface == 0xFF161F2E，
  //   test/qa_236_regression_test.dart 断言 onSurface == 0xFFE8EEF7。
  static const AppPalette dark = AppPalette(
    brightness: Brightness.dark,
    skin: AppSkin.classic,
    bg: Color(0xFF0B1119),
    bgGradA: Color(0xFF0D1420),
    bgGradB: Color(0xFF131C2B),
    surface: Color(0xFF161F2E),
    surface2: Color(0xFF1C2738),
    surface3: Color(0xFF233047),
    border: Color(0x17FFFFFF), // rgba(255,255,255,.09)
    borderStr: Color(0x29FFFFFF), // rgba(255,255,255,.16)
    text: Color(0xFFE8EEF7),
    textDim: Color(0xFF93A3BA),
    textMute: Color(0xFF66748C),
    gold: Color(0xFFD4A94A),
    goldSoft: Color(0x24D4A94A),
    goldStr: Color(0xFFF0C96A),
    teal: Color(0xFF46B9A8),
    tealSoft: Color(0x2446B9A8),
    danger: Color(0xFFE0605A),
    dangerSoft: Color(0x24E0605A),
    success: Color(0xFF4FB98A),
    successSoft: Color(0x244FB98A),
    arcane: Color(0xFF8A7DE0),
    arcaneSoft: Color(0x268A7DE0),
  );

  // ---------------- 默认皮肤 · 亮色：羊皮卷 ----------------
  // 底色不是纯白而是暖象牙：纯白配金色会显得廉价，也压不住插图里的暖调。
  // 所有正文色对底色的对比度都 ≥ 4.5:1（WCAG AA）。
  // ★ 逐值冻结：surface == 0xFFFFFCF5、text == 0xFF2C2240。
  static const AppPalette light = AppPalette(
    brightness: Brightness.light,
    skin: AppSkin.classic,
    bg: Color(0xFFF7F1E4),
    bgGradA: Color(0xFFFCF8F0),
    bgGradB: Color(0xFFEDE3D1),
    surface: Color(0xFFFFFCF5),
    surface2: Color(0xFFF6EFDF),
    surface3: Color(0xFFEADFCB),
    border: Color(0x1F6B5836),
    borderStr: Color(0x336B5836),
    text: Color(0xFF2C2240),
    textDim: Color(0xFF6B6079),
    textMute: Color(0xFF8B8095),
    gold: Color(0xFFB8873A),
    goldSoft: Color(0x24B8873A),
    goldStr: Color(0xFF8A5F1E),
    teal: Color(0xFF1F8C7D),
    tealSoft: Color(0x241F8C7D),
    danger: Color(0xFFBE3A2C),
    dangerSoft: Color(0x24BE3A2C),
    success: Color(0xFF2F8A62),
    successSoft: Color(0x242F8A62),
    arcane: Color(0xFF6B5BC7),
    arcaneSoft: Color(0x266B5BC7),
  );

  // ---------------- 克苏鲁的呼唤（固定暗色：阿卡姆 · 黄铜与雾） ----------------
  // 青黑深渊底 + 做旧黄铜强调 + 病态青绿次级色 + 铁锈红危险色。
  // 不是默认皮肤的深紫夜空：色相整体偏青，黄铜比金更暗更脏。
  static const AppPalette coc = AppPalette(
    brightness: Brightness.dark,
    skin: AppSkin.coc,
    bg: Color(0xFF060D0E),
    bgGradA: Color(0xFF0A1416),
    bgGradB: Color(0xFF04090A),
    surface: Color(0xFF0E191B),
    surface2: Color(0xFF152325),
    surface3: Color(0xFF1E3033),
    border: Color(0x1FCFE0D2),
    borderStr: Color(0x33CFE0D2),
    text: Color(0xFFEDE3C8),
    textDim: Color(0xFFA9B0A0),
    textMute: Color(0xFF7A8478),
    gold: Color(0xFFC9A44D),
    goldSoft: Color(0x26C9A44D),
    goldStr: Color(0xFFE7C777),
    teal: Color(0xFF5FA88F),
    tealSoft: Color(0x265FA88F),
    danger: Color(0xFFCE6B52),
    dangerSoft: Color(0x26CE6B52),
    success: Color(0xFF7FA66A),
    successSoft: Color(0x267FA66A),
    arcane: Color(0xFF8E7BB8),
    arcaneSoft: Color(0x268E7BB8),
    onGoldColor: Color(0xFF1A1408),
    onTealColor: Color(0xFF06120F),
  );

  // ---------------- 龙与地下城（固定亮色：羊皮纸 · 酒红与鎏金） ----------------
  // 暖羊皮纸质底 + 暗金强调 + 深酒红危险色 + 森林绿次级色。
  // 底色比默认亮色更黄更旧，正文色是深棕而不是冷紫黑。
  static const AppPalette dnd = AppPalette(
    brightness: Brightness.light,
    skin: AppSkin.dnd,
    bg: Color(0xFFEFE1C4),
    bgGradA: Color(0xFFF7EDD8),
    bgGradB: Color(0xFFE3D2B0),
    surface: Color(0xFFFBF3E2),
    surface2: Color(0xFFF1E5CD),
    surface3: Color(0xFFE4D3B2),
    border: Color(0x33613F28),
    borderStr: Color(0x4D613F28),
    text: Color(0xFF2A1A12),
    textDim: Color(0xFF6A5140),
    textMute: Color(0xFF75604B),
    gold: Color(0xFFA9722A),
    goldSoft: Color(0x26A9722A),
    goldStr: Color(0xFF7E5218),
    teal: Color(0xFF2F6B58),
    tealSoft: Color(0x262F6B58),
    danger: Color(0xFF8E2B22),
    dangerSoft: Color(0x268E2B22),
    success: Color(0xFF2F6B3F),
    successSoft: Color(0x262F6B3F),
    arcane: Color(0xFF6A3E8E),
    arcaneSoft: Color(0x266A3E8E),
    onGoldColor: Color(0xFF2A1208),
    onTealColor: Color(0xFFF7EFDC),
  );

  /// 旧接口：**默认皮肤**按亮度取（`buildTheme(b)` 与一批测试依赖这个语义）。
  static AppPalette of(Brightness b) => b == Brightness.dark ? dark : light;

  /// 按「皮肤 + 亮度」取色板。
  ///
  /// 克苏鲁 / 龙与地下城是**单版主题**：色板不随亮度变（`fixedBrightness`
  /// 会在 `SkinRuntime.use` 里把亮度也钉住）。
  static AppPalette ofSkin(AppSkin skin, Brightness b) {
    final bool dark = b == Brightness.dark;
    return switch (skin) {
      AppSkin.classic => dark ? AppPalette.dark : AppPalette.light,
      AppSkin.coc => AppPalette.coc,
      AppSkin.dnd => AppPalette.dnd,
    };
  }

  /// 全部 4 套色板（测试遍历用：对比度 / 取值 / 形状）。
  static const List<AppPalette> all = <AppPalette>[
    dark,
    light,
    coc,
    dnd,
  ];
}

/// 当前皮肤状态（单一真源）。
///
/// `theme.dart` 的 `Palette` 门面与 `ui/art.dart` 的装饰选择都只读这里，
/// 所以两者永远同步，也不会出现「色板换了、装饰没换」的错帧。
class SkinRuntime {
  const SkinRuntime._();

  static AppSkin _skin = AppSkin.classic;
  static Brightness _brightness = Brightness.dark;

  static AppSkin get skin => _skin;
  static Brightness get brightness => _brightness;
  static bool get isDark => _brightness == Brightness.dark;

  static AppPalette get palette => AppPalette.ofSkin(_skin, _brightness);
  static SkinShape get shape => SkinShape.of(_skin);

  /// 切换皮肤 + 亮度。**必须在构建 ThemeData 之前调用**。
  ///
  /// 单版主题（克苏鲁 / 龙与地下城）会忽略传入的亮度，用它们各自的
  /// [AppSkin.fixedBrightness] —— 否则设置里残留的「亮色」会把暗色
  /// 主题的色板取错。
  static void use(AppSkin skin, Brightness brightness) {
    _skin = skin;
    _brightness = skin.fixedBrightness ?? brightness;
  }

  /// 旧接口：`Palette.use(p)` —— 由色板反推皮肤与亮度。
  static void usePalette(AppPalette p) {
    _skin = p.skin;
    _brightness = p.brightness;
  }

  /// 旧接口：`Palette.useBrightness(b)` —— **默认皮肤** + 该亮度。
  static void useClassic(Brightness b) {
    _skin = AppSkin.classic;
    _brightness = b;
  }
}
