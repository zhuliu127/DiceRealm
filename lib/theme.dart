// ============================================================
// theme.dart — 双皮肤（暗色「深渊」/ 亮色「羊皮卷」）+ 金色强调
//
// 取色源自老产品的 CSS 变量（coc7th-card-app/web/css/app.css 的 `:root`），
// 只取调色板，**不搬布局体系** —— 老页面是一整套 flex + sticky 的 Web 布局，
// Flutter 里照搬会寸步难行。这里只保留「描边 + 金线 + 衬线标题」的观感。
//
// ★ 双皮肤的实现方式（改之前务必读懂）
//   `Palette.xxx` 在 lib/ 里有 500+ 处静态引用。若把它改成
//   `Theme.of(context).extension<...>()`，等于全库重写一遍，风险远超收益。
//   所以这里保留 **`Palette.xxx` 的调用写法完全不变**，只把字段从
//   `static const` 换成读当前 [AppPalette] 的 getter：
//
//       Palette.bg  →  _current.bg
//
//   切换皮肤 = [Palette.use] 换掉 `_current`，再让 MaterialApp 换 ThemeData。
//   ThemeData 变化会让每个 `Scaffold`（它依赖 `Theme.of`）重建，其整棵子树
//   随之重新 build，`Palette.xxx` 自然取到新值。
//
//   ⚠️ 前提：**换 `_current` 必须发生在构建 ThemeData 之前**（见 [buildTheme]），
//   否则这一帧会新皮肤配旧色，出现一闪而过的错色。
// ============================================================

import 'package:flutter/material.dart';

import 'skin.dart';
import 'ui/art.dart';
import 'ui/skin_decor.dart';

// ★ 色板 / 皮肤枚举 / 形状 / 当前皮肤状态都已移到 `skin.dart`（纯数据，
//   `ui/art.dart` 也要读它，放这里会循环 import）。这里原样再导出一次，
//   全库 500+ 处 `Palette.xxx` 与各处 `AppPalette.dark` 的写法一行不用改。
export 'skin.dart' show AppPalette, AppSkin, SkinRuntime, SkinShape;

/// 调色板门面：**调用写法与旧版完全一致**（`Palette.gold` 等），
/// 只是取值来自当前皮肤。这样 500+ 处引用一行都不用改。
class Palette {
  const Palette._();

  static AppPalette get current => SkinRuntime.palette;
  static Brightness get brightness => SkinRuntime.brightness;
  static bool get isDark => SkinRuntime.isDark;

  /// 当前皮肤风格（默认 / 墨纸 / 星穹）与形状参数。
  static AppSkin get skin => SkinRuntime.skin;
  static SkinShape get shape => SkinRuntime.shape;

  /// 切换当前皮肤。**必须在构建 ThemeData 之前调用**。
  static void use(AppPalette p) => SkinRuntime.usePalette(p);

  /// 旧接口：**默认皮肤** + 该亮度（`buildTheme(b)` 与大量测试依赖这个语义）。
  static void useBrightness(Brightness b) => SkinRuntime.useClassic(b);

  /// 新接口：切到某套皮肤 + 亮度。
  static void useSkin(AppSkin skin, Brightness b) =>
      SkinRuntime.use(skin, b);

  static Color get bg => SkinRuntime.palette.bg;
  static Color get bgGradA => SkinRuntime.palette.bgGradA;
  static Color get bgGradB => SkinRuntime.palette.bgGradB;
  static Color get surface => SkinRuntime.palette.surface;
  static Color get surface2 => SkinRuntime.palette.surface2;
  static Color get surface3 => SkinRuntime.palette.surface3;

  static Color get border => SkinRuntime.palette.border;
  static Color get borderStr => SkinRuntime.palette.borderStr;

  static Color get text => SkinRuntime.palette.text;
  static Color get textDim => SkinRuntime.palette.textDim;
  static Color get textMute => SkinRuntime.palette.textMute;

  static Color get gold => SkinRuntime.palette.gold;
  static Color get goldSoft => SkinRuntime.palette.goldSoft;
  static Color get goldStr => SkinRuntime.palette.goldStr;

  static Color get teal => SkinRuntime.palette.teal;
  static Color get tealSoft => SkinRuntime.palette.tealSoft;
  static Color get danger => SkinRuntime.palette.danger;
  static Color get dangerSoft => SkinRuntime.palette.dangerSoft;
  static Color get success => SkinRuntime.palette.success;
  static Color get successSoft => SkinRuntime.palette.successSoft;
  static Color get arcane => SkinRuntime.palette.arcane;
  static Color get arcaneSoft => SkinRuntime.palette.arcaneSoft;

  static Color get onGold => SkinRuntime.palette.onGold;
  static Color get onTeal => SkinRuntime.palette.onTeal;
}

/// 圆角 / 间距（与 CSS 的 --radius 族一致）。
///
/// ★ 2.51.0 起跟随皮肤：默认皮肤仍是 9 / 14 / 20（逐值不变），
///   墨纸是 3 / 5 / 8（直角），星穹是 12 / 18 / 26（大圆角）。
///   因为不再是编译期常量，**凡是 `const` 里用到 Radii 的地方都要去掉 const**
///   （analyze 会逐个报出来）。
class Radii {
  const Radii._();
  static double get sm => SkinRuntime.shape.radiusSm;
  static double get md => SkinRuntime.shape.radiusMd;
  static double get lg => SkinRuntime.shape.radiusLg;
}

/// 衬线字族：中文优先思源宋体 / 宋体，退回系统衬线
const String serifFamily = 'serif';

TextTheme _textTheme() {
  // 标题用衬线（老产品的「克苏鲁」味全在衬线上），正文用系统无衬线。
  // 这里不能是 const：颜色来自当前皮肤。
  //
  // ★ 2.51.0：标题字族 / 字距跟随皮肤形状 —— 默认皮肤 `titleFontFamily` 为 null
  //   （即**与旧版逐字相同**，不引入任何字体变化，避免动到按字宽实测的
  //   `qa_245_title_fit_test` / `p21b_banner_title_fit_test`）；
  //   墨纸走系统无衬线 + 略宽字距，星穹走衬线 + 更宽字距。
  final SkinShape shape = SkinRuntime.shape;
  final String? titleFont = shape.titleFontFamily;
  final double titleSpacing = shape.titleLetterSpacing;
  return TextTheme(
    displaySmall: TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w600,
      color: Palette.text,
      fontFamily: titleFont,
      letterSpacing: 2 + titleSpacing,
    ),
    headlineMedium: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      color: Palette.text,
      fontFamily: titleFont,
      letterSpacing: 1 + titleSpacing,
    ),
    headlineSmall: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: Palette.text,
      fontFamily: titleFont,
      letterSpacing: titleSpacing,
    ),
    titleLarge: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      color: Palette.text,
      fontFamily: titleFont,
      letterSpacing: titleSpacing,
    ),
    titleMedium: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: Palette.text,
      fontFamily: titleFont,
      letterSpacing: titleSpacing,
    ),
    bodyLarge: TextStyle(fontSize: 15, height: 1.5, color: Palette.text),
    bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: Palette.textDim),
    bodySmall: TextStyle(fontSize: 12.5, height: 1.45, color: Palette.textMute),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Palette.text,
    ),
  );
}

/// 按**当前皮肤**构建 ThemeData。
///
/// 调用方（[DiceRealmApp]）必须先把 `Palette.use(...)` 设好；
/// 这里再保险地按 [brightness] 同步一次，杜绝「皮肤与色板不同步」。
ThemeData buildTheme([Brightness? brightness]) {
  if (brightness != null) Palette.useBrightness(brightness);

  final bool dark = Palette.isDark;
  final base = dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);

  final scheme = ColorScheme(
    brightness: Palette.brightness,
    primary: Palette.gold,
    onPrimary: Palette.onGold,
    secondary: Palette.teal,
    onSecondary: Palette.onTeal,
    // ★ P8 修复：原先只给了 secondary / onSecondary，Material 3 的
    //   ChoiceChip / FilterChip / SegmentedButton **用的是
    //   secondaryContainer / onSecondaryContainer**，缺省时框架自己从
    //   secondary 派生出一对「亮青底 + 浅青字」，两者明度接近 →
    //   选中项几乎看不清（用户截图实证：暗色、亮色都一样糊）。
    //   这里显式改成**金色系**：淡金底 + 高对比金字，和整体美术一致，
    //   而不是把青色硬调深 —— 换色比调明度更不容易再翻车。
    secondaryContainer: Palette.gold.withValues(alpha: 0.22),
    onSecondaryContainer: Palette.goldStr,
    surface: Palette.surface,
    onSurface: Palette.text,
    error: Palette.danger,
    onError: Colors.white,
    outline: Palette.borderStr,
  );

  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.bg,
    canvasColor: Palette.bg,
    dividerColor: Palette.border,
    textTheme: _textTheme(),
    appBarTheme: AppBarTheme(
      backgroundColor: Palette.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Palette.text,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: Palette.text,
        letterSpacing: 1.5,
      ),
    ),
    cardTheme: CardThemeData(
      // ★ P16 C-1：栏位背景加 85% 不透明度（alpha 0xD9），让房间背景图透出。
      //   一处覆盖所有 Card；Palette.surface 会跟随亮/暗皮肤自动切换。
      //   用 withValues 而非 withOpacity（新版已弃用）：alpha 0.85 量化成
      //   8-bit 即 0xD9（217），RGB 保持 Palette.surface 原值不变。
      color: Palette.surface.withValues(alpha: 0.85),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(color: Palette.border),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.surface2,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: TextStyle(color: Palette.textMute, fontSize: 14),
      labelStyle: TextStyle(color: Palette.textDim, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: Palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: Palette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: Palette.gold, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: Palette.danger),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.gold,
        foregroundColor: Palette.onGold,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.textDim,
        side: BorderSide(color: Palette.borderStr),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Palette.gold),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Palette.gold,
      foregroundColor: Palette.onGold,
      elevation: 3,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Palette.surface3,
      contentTextStyle: TextStyle(color: Palette.text, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(color: Palette.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Palette.surface,
      surfaceTintColor: Colors.transparent,
      // ★ 2.51.0：Radii 跟随皮肤后不再是编译期常量，这里的 const 必须去掉
      //   （默认皮肤 radiusLg 仍是 20，观感逐值不变）。
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Palette.surface2,
      // 选中态：淡金底 + 加粗金字（见 ColorScheme 里 secondaryContainer 的注释）。
      // 之前这里没写 selectedColor / secondaryLabelStyle，Material 就会用
      // 框架派生的「亮青底 + 浅青字」，选中项几乎看不清。
      selectedColor: Palette.gold.withValues(alpha: 0.22),
      disabledColor: Palette.surface2,
      side: BorderSide(color: Palette.border),
      labelStyle: TextStyle(color: Palette.textDim, fontSize: 13),
      secondaryLabelStyle: TextStyle(
        color: Palette.goldStr,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      // v3.0.6：所有文字选项（ChoiceChip / FilterChip）选中时只用底色区分，不显示勾。
      showCheckmark: false,
      checkmarkColor: Palette.goldStr,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Palette.gold),
    sliderTheme: SliderThemeData(
      activeTrackColor: Palette.gold,
      inactiveTrackColor: Palette.surface3,
      thumbColor: Palette.goldStr,
    ),
  );
}

/// 兼容旧调用名（`app.dart` 曾直接用 `buildDarkTheme()`）。
@Deprecated('改用 buildTheme()：颜色现在跟随当前皮肤')
ThemeData buildDarkTheme() => buildTheme(Brightness.dark);

/// 页面背景：美术底图（当前皮肤一套）+ 渐变叠层。
///
/// 为什么还要叠渐变：
///   · 深色底图中央本就「几乎纯暗」，但列表文字压在星点上仍会发花；
///   · 浅色底图若不压一层更亮的中央，密集表单会显得脏。
///   · 底图缺失时页面退化成纯渐变，观感与旧版一致，不会露出突兀的纯色。
class AppBackground extends StatelessWidget {
   const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool dark = Palette.isDark;

    // ★ 2.51.0：克苏鲁 / 龙与地下城各有整屏底图（9:16，横屏靠 cover 裁切），
    //   所以主题皮肤也走「位图 + 色板驱动的压暗渐变」这一套；上面那层渐变的
    //   颜色全部来自色板，主题换掉就自动换成该主题的压暗色。
    //   只有「连主题底图都没有」的皮肤才退回皮肤专属矢量背景（SkinBackdrop）。
    //   默认皮肤（classic）保持旧路径**逐字不变**，确保既有观感零变化。
    final DecorationImage? bgImage =
        artDecoration(Art.appBgFor(Palette.brightness), fit: BoxFit.cover);
    if (bgImage == null) {
      return ColoredBox(
        color: Palette.bg,
        child: SkinBackdrop(child: child),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.bg,
        image: bgImage,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.1),
            radius: 1.4,
            colors: dark
                ? <Color>[
                    Palette.bgGradB.withValues(alpha: 0.42),
                    Palette.bgGradA.withValues(alpha: 0.74),
                    Palette.bg.withValues(alpha: 0.92),
                  ]
                : <Color>[
                    // 亮色：顶部让底图的星云淡彩透出，中下部用底色压稠，
                    // 保证密排正文的对比度不被花纹削弱。
                    Palette.bgGradA.withValues(alpha: 0.50),
                    Palette.bg.withValues(alpha: 0.82),
                    Palette.bg.withValues(alpha: 0.95),
                  ],
            stops: const <double>[0, 0.45, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}
