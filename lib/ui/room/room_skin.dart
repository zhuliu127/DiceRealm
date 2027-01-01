// ============================================================
// room_skin.dart — 房间 / 游戏内 UI 的主题化外观层
// ============================================================
//
// ★ 存在理由：房间里的「功能栏位 / 按钮 / 标题栏 / 席位卡 / 弹层头」在默认
//   皮肤下是 2.50.1 起就有的位图底纹（`Art.topbar` / `Art.panelFrameFor` /
//   `Art.btnPlateFor` …）。这些槽位有两个特征：
//     ① 全是「细长条 / 小方块」，位图拉伸会变形、AI 生图在小尺寸上会留脏像素；
//     ② 换主题时如果继续贴经典位图，黄铜金线会和克苏鲁的青黑、龙与地下城的
//        羊皮纸打架。
//   所以非默认皮肤一律改画**矢量**（色板驱动、任意尺寸成立、无文字）。
//
// ★ 三条铁律（改之前先读）：
//   1. **零布局影响**：本文件所有 API 要么返回 `Decoration`（`DecorationImage`
//      / 渐变，只绘制不占尺寸），要么是 `Positioned.fill` + `IgnorePointer`
//      垫在内容下面的 `CustomPaint`。房间 UI 有 200+ 条几何断言，任何一个
//      padding / border / size 都不能动 —— 边框一律走 `foregroundDecoration`
//      或画师，不走 `BoxDecoration.border`。
//   2. **默认皮肤逐像素不变**：`AppSkin.classic` 下本文件必须退化成「什么都不
//      改」，把原来的位图原样交回去（`RoomTexture` / `RoomPanelFrame` /
//      `RoomButtonPlate` 在 classic 下都返回 null 或原 widget）。
//   3. **不画文字 / 字形 / 符号**（含对角线十字 —— 会被读成「图片加载失败」）。
//      低对比：纹样 alpha ≤ 0.35、线框 alpha ≤ 0.5。
//
// ★ 皮肤状态在 `SkinRuntime` 里（不是 `Theme.of(context)`）：房间里有大量
//   widget 挂在 `ThemeData` 之外（弹层壳、画师层），读 Theme 会拿到上一套皮肤。
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../skin.dart';
import 'room_finish.dart';
import '../art.dart';
import '../skin_geom.dart';

// ------------------------------------------------------------
// 顶栏 / 胶囊文字的「墨色组」
// ------------------------------------------------------------

/// 顶栏与其上胶囊的配色组（原 `gp_topbar.dart#_TopbarInk`，按皮肤分派）。
///
/// ★ 默认皮肤逐值保留 2.50.1 的两套常量（暗 / 亮），房间顶栏的既有颜色断言
///   依赖它们；克苏鲁 / 龙与地下城从各自色板派生，保证与首页同一套颜色。
class RoomChrome {
  const RoomChrome._({
    required this.scrim,
    required this.chip,
    required this.chipEdge,
    required this.ink,
    required this.emphasis,
    required this.shade,
    required this.imageOpacity,
  });

  /// 头图下面那层半透明底衬（把底纹压成背景而不是前景）。
  final Color scrim;

  /// 单条信息的胶囊底色 / 描边色。
  final Color chip;
  final Color chipEdge;

  /// 正文色 / 强调色（房间名）。
  final Color ink;
  final Color emphasis;

  /// 文字阴影色（做「描边」观感，不与底纹糊在一起）。
  final Color shade;

  /// 经典位图底纹的不透明度（主题皮肤不贴图，仅占位）。
  final double imageOpacity;

  /// 文字阴影列表（描边感：亮色皮肤用浅色外发光，暗色皮肤用深色外发光）。
  /// ★ 与 2.50.1 的 `_TopbarInk.shadows` 逐值一致。
  List<Shadow> get shadows => <Shadow>[
        Shadow(offset: const Offset(0.5, 0.5), blurRadius: 1.2, color: shade),
        Shadow(offset: const Offset(-0.4, -0.4), blurRadius: 0.8, color: shade),
      ];

  /// 按当前皮肤取墨色组。
  static RoomChrome of([BuildContext? context]) {
    final finish = context == null ? null : RoomFinish.of(context);
    if (finish != null) {
      return RoomChrome._(scrim: finish.night, chip: finish.well,
        chipEdge: finish.line, ink: finish.ink, emphasis: finish.metal,
        shade: Colors.black, imageOpacity: 0);
    }
    switch (SkinRuntime.skin) {
      case AppSkin.classic:
        return SkinRuntime.isDark ? _classicDark : _classicLight;
      case AppSkin.coc:
        return _fromPalette(
          scrimAlpha: 0.86,
          chipAlpha: 0.92,
          edgeAlpha: 0.40,
        );
      case AppSkin.dnd:
        return _fromPalette(
          scrimAlpha: 0.90,
          chipAlpha: 0.94,
          edgeAlpha: 0.50,
        );
    }
  }

  /// 主题皮肤：从当前色板派生（不引入任何新色相）。
  static RoomChrome _fromPalette({
    required double scrimAlpha,
    required double chipAlpha,
    required double edgeAlpha,
  }) {
    final AppPalette p = SkinRuntime.palette;
    return RoomChrome._(
      scrim: p.bg.withValues(alpha: scrimAlpha),
      // 胶囊要比底衬再亮/暗一档才看得出边界：暗色皮肤用 surface3，
      // 亮色皮肤用 surface2（比 surface 深一档）。
      chip: (p.brightness == Brightness.dark ? p.surface3 : p.surface2)
          .withValues(alpha: chipAlpha),
      chipEdge: p.gold.withValues(alpha: edgeAlpha),
      ink: p.text,
      emphasis: p.goldStr,
      shade: p.brightness == Brightness.dark
          ? const Color(0xFF000000)
          : const Color(0xFFFFFFFF),
      imageOpacity: 0,
    );
  }

  /// 2.50.1 的暗色常量（逐值不动）。
  static const RoomChrome _classicDark = RoomChrome._(
    scrim: Color(0xCC0B1119),
    chip: Color(0xE6101420),
    chipEdge: Color(0x59D4A94A),
    ink: Color(0xFFE8EEF7),
    emphasis: Color(0xFFF0C96A),
    shade: Color(0xFF000000),
    imageOpacity: 0.20,
  );

  /// 2.50.1 的亮色常量（逐值不动）。
  static const RoomChrome _classicLight = RoomChrome._(
    scrim: Color(0xCCFFFCF5),
    chip: Color(0xE6FFFDF7),
    chipEdge: Color(0x806B5836),
    ink: Color(0xFF2C2240),
    emphasis: Color(0xFF8A6116),
    shade: Color(0xFFFFFFFF),
    imageOpacity: 0.14,
  );
}

// ------------------------------------------------------------
// 细长条 / 小卡片的底纹槽
// ------------------------------------------------------------

/// 底纹槽的种类：决定主题皮肤画哪种矢量纹样（经典皮肤不看这个）。
enum RoomBarKind {
  /// 房间顶栏（房间名 / 房间号 / 连接态）。
  topbar,

  /// 请求 / 状态条（同意 / 拒绝卡片）。
  status,

  /// 掷骰条（9 个骰式按钮）。
  dice,

  /// KP 工具栏（缩放 / 重置 / 更多工具）。
  toolbar,

  /// 席位卡（玩家行）。
  seat,

  /// 弹层头部（18 个弹层共用一张头图）。
  sheet,
}

/// 底纹槽：经典皮肤贴原位图，主题皮肤画矢量。
///
/// ★ 零布局影响：外层 `DecoratedBox` 的 `image` / `gradient` 只绘制、不占尺寸；
///   内层 `Stack` 以**非定位**子级（[child]）定尺寸，`Positioned.fill` 的画师
///   只是画在内容下面 —— 房间的几何断言逐条不变。
class RoomTexture extends StatelessWidget {
  const RoomTexture({
    super.key,
    required this.asset,
    required this.opacity,
    required this.kind,
    required this.child,
    this.color,
    this.borderRadius,
  });

  /// 经典皮肤的位图路径（`Art.topbar` 等）。
  final String asset;

  /// 经典位图的不透明度（暗 / 亮各一，由调用方按 `Palette.isDark` 给）。
  final double opacity;

  final RoomBarKind kind;

  final Widget child;

  /// 底衬色（顶栏用它压住底纹；其余槽位传 null 保持透明）。
  final Color? color;

  /// 圆角（画师的纹样要跟着圆角收边；null = 直角）。
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final finish = RoomFinish.of(context);
    if (finish != null) {
      return DecoratedBox(decoration: finish.bar.copyWith(borderRadius: borderRadius), child: child);
    }
    if (SkinRuntime.skin == AppSkin.classic) {
      // ★ 经典皮肤走 `artDecoration`：与 2.50.1 逐字一致（含 illustration 的
      //   双色调与 decor 槽位返回 null 的老口径），本类不做任何改动。
      return DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: borderRadius,
          image: artDecoration(asset, fit: BoxFit.cover, opacity: opacity),
        ),
        child: child,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        gradient: _themedBase(),
        borderRadius: borderRadius,
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _RoomBarPainter(
                  kind: kind,
                  skin: SkinRuntime.skin,
                  palette: SkinRuntime.palette,
                  radius: borderRadius?.topLeft.x ?? 0,
                ),
                size: Size.infinite,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }

  /// 主题底色：一条极淡的纵向渐变，让细长条与卡片底色分得开。
  LinearGradient _themedBase() {
    final AppPalette p = SkinRuntime.palette;
    final bool dark = p.brightness == Brightness.dark;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        (dark ? p.surface3 : p.surface2).withValues(alpha: dark ? 0.55 : 0.70),
        (dark ? p.surface : p.surface3).withValues(alpha: dark ? 0.35 : 0.55),
      ],
    );
  }
}

/// 经典皮肤下的位图底纹（主题皮肤返回 null）。
///
/// ★ 给「底纹和边框写在同一个 `BoxDecoration` 里」的槽位用（状态条 / 骰条 /
///   工具栏 / 席位卡）：这些槽位的 `border` / `borderRadius` / `padding` 一律
///   不动，只把 `image` 换成「经典贴图 / 主题 null」，主题的矢量纹样由
///   [roomThemedTexture] 垫在内容下面。
DecorationImage? roomClassicImage(String asset, double opacity) {
  if (SkinRuntime.skin != AppSkin.classic) return null;
  return DecorationImage(
    image: AssetImage(asset),
    fit: BoxFit.cover,
    opacity: opacity,
    onError: (Object e, StackTrace? s) {},
  );
}

/// 主题皮肤下的矢量底纹层；经典皮肤**原样返回 [child]**（零布局影响）。
///
/// ★ `Stack` 以非定位的 [child] 定尺寸，`Positioned.fill` 的画师只绘制。
Widget roomThemedTexture(
  RoomBarKind kind,
  Widget child, {
  BorderRadius? borderRadius,
  RoomFinish? finish,
}) {
  if (finish != null || SkinRuntime.skin == AppSkin.classic) return child;
  final AppPalette p = SkinRuntime.palette;
  final bool dark = p.brightness == Brightness.dark;
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: borderRadius,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          (dark ? p.surface3 : p.surface2)
              .withValues(alpha: dark ? 0.55 : 0.70),
          (dark ? p.surface : p.surface3)
              .withValues(alpha: dark ? 0.35 : 0.55),
        ],
      ),
    ),
    child: Stack(
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _RoomBarPainter(
                kind: kind,
                skin: SkinRuntime.skin,
                palette: p,
                radius: borderRadius?.topLeft.x ?? 0,
              ),
              size: Size.infinite,
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

// ------------------------------------------------------------
// 面板（SectionBox）边框
// ------------------------------------------------------------

/// 栏位卡片的装饰边框：经典皮肤走原来的九宫格位图（由调用方自己画），
/// 主题皮肤走这里的矢量画师。
///
/// ★ 画师只画在 `insidePadding` 环以内（SectionBox 的 `Padding(all: 10)`），
///   绝不压到标题 / 输入框 / 按钮 —— 这是 P18c 定下的硬约束。
class RoomPanelFrame extends StatelessWidget {
  const RoomPanelFrame({
    super.key,
    required this.insidePadding,
    required this.radius,
  });

  /// 卡片内容的内边距（SectionBox 传 10）。
  final double insidePadding;

  /// 卡片圆角（SectionBox 传 `RoomTheme.panelRadius`）。
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RoomFramePainter(
        skin: SkinRuntime.skin,
        palette: SkinRuntime.palette,
        insidePadding: insidePadding,
        radius: radius,
      ),
      size: Size.infinite,
    );
  }
}

// ------------------------------------------------------------
// 按钮底板（RoomButtonSkin）
// ------------------------------------------------------------

/// 按钮底板的主题纹样：经典皮肤返回 null（调用方继续贴 `Art.btnPlateFor`），
/// 主题皮肤返回矢量画师。
CustomPainter? roomButtonPlatePainter({required bool enabled}) {
  if (SkinRuntime.skin == AppSkin.classic) return null;
  return _RoomPlatePainter(
    skin: SkinRuntime.skin,
    palette: SkinRuntime.palette,
    enabled: enabled,
  );
}

// ============================================================
// 画师
// ============================================================

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..color = color
  ..strokeWidth = width
  ..isAntiAlias = true;

/// 面板边框画师（主题皮肤专用）。
class _RoomFramePainter extends CustomPainter {
  const _RoomFramePainter({
    required this.skin,
    required this.palette,
    required this.insidePadding,
    required this.radius,
  });

  final AppSkin skin;
  final AppPalette palette;
  final double insidePadding;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 8 || size.height < 8) return;
    final double pad = insidePadding;
    final double outerInset = 3.5;
    final double innerInset = 7.0;
    final double r = math.max(2.0, radius - outerInset);

    final RRect outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(outerInset, outerInset, size.width - outerInset * 2,
          size.height - outerInset * 2),
      Radius.circular(r),
    );
    final RRect inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(innerInset, innerInset, size.width - innerInset * 2,
          size.height - innerInset * 2),
      Radius.circular(math.max(2.0, r - (innerInset - outerInset))),
    );

    // ★ 2.51.5：四角装饰改成**沿 [outer] 自己的圆角加粗**。以前这里画的是直角
    //   L 形包角，叠在圆角 Card 上时同一个角会同时出现「圆弧 + 直角」两套轮廓
    //   （用户 2026-12-05 真机反馈）。臂长收在 padding 环内（pad - 3）。
    final double arm = math.max(0.0, math.min(7.0, pad - 3.0));
    switch (skin) {
      case AppSkin.coc:
        // 做旧黄铜双线 + 四角加粗（贴合圆角）。
        canvas.drawRRect(outer, _stroke(palette.gold.withValues(alpha: 0.42), 1.1));
        canvas.drawRRect(inner, _stroke(palette.gold.withValues(alpha: 0.16), 0.8));
        drawRoundedCornerAccents(canvas, outer, arm,
            _stroke(palette.gold.withValues(alpha: 0.55), 1.6));
        break;
      case AppSkin.dnd:
        // 鎏金外框 + 皮革内线 + 四角加粗（贴合圆角）。
        canvas.drawRRect(outer, _stroke(palette.gold.withValues(alpha: 0.50), 1.3));
        canvas.drawRRect(
            inner, _stroke(palette.textMute.withValues(alpha: 0.28), 0.8));
        drawRoundedCornerAccents(canvas, outer, arm,
            _stroke(palette.gold.withValues(alpha: 0.55), 1.6));
        break;
      case AppSkin.classic:
        // 经典皮肤不会走到这里（调用方分支），画了也不影响。
        break;
    }
  }

  @override
  bool shouldRepaint(_RoomFramePainter old) =>
      old.skin != skin ||
      old.palette != palette ||
      old.insidePadding != insidePadding ||
      old.radius != radius;
}

/// 按钮底板画师（主题皮肤专用）。
class _RoomPlatePainter extends CustomPainter {
  const _RoomPlatePainter({
    required this.skin,
    required this.palette,
    required this.enabled,
  });

  final AppSkin skin;
  final AppPalette palette;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 10 || size.height < 10) return;
    final double k = enabled ? 1.0 : 0.35;
    final double inset = 2.5;
    final double rad = math.max(2.0, SkinRuntime.shape.radiusMd - inset);
    final RRect r = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2),
      Radius.circular(rad),
    );

    switch (skin) {
      case AppSkin.coc:
        // 内圈黄铜细线 + 顶部一线极淡高光 + 四角加粗（贴合圆角）。
        canvas.drawRRect(
          r,
          _stroke(palette.gold.withValues(alpha: 0.34 * k), 0.9),
        );
        _sheen(canvas, size, r, rad,
            Rect.fromLTWH(inset + rad, inset + 1.2,
                size.width - (inset + rad) * 2, 1.2),
            palette.text.withValues(alpha: 0.07 * k));
        drawRoundedCornerAccents(canvas, r, 3.0,
            _stroke(palette.gold.withValues(alpha: 0.45 * k), 1.4));
        break;
      case AppSkin.dnd:
        // 内圈鎏金细线 + 底部一线皮革压痕 + 四角加粗（贴合圆角）。
        canvas.drawRRect(
          r,
          _stroke(palette.gold.withValues(alpha: 0.40 * k), 0.9),
        );
        _sheen(canvas, size, r, rad,
            Rect.fromLTWH(inset + rad, size.height - inset - 2.4,
                size.width - (inset + rad) * 2, 1.2),
            palette.textMute.withValues(alpha: 0.10 * k));
        drawRoundedCornerAccents(canvas, r, 3.0,
            _stroke(palette.gold.withValues(alpha: 0.55 * k), 1.4));
        break;
      case AppSkin.classic:
        break;
    }
  }

  /// 直线高光 / 压痕：两端收在圆弧起点之后（[rad]），并夹在 [r] 以内 ——
  /// ★ 2.51.5：以前这道直线顶到角上，会在圆角按钮上画出一段直角。
  void _sheen(Canvas canvas, Size size, RRect r, double rad, Rect band,
      Color color) {
    if (band.width <= 2 || band.height <= 0) return;
    canvas.save();
    canvas.clipRRect(r, doAntiAlias: true);
    canvas.drawRect(band, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RoomPlatePainter old) =>
      old.skin != skin || old.palette != palette || old.enabled != enabled;
}

/// 细长条 / 席位卡的底纹画师（主题皮肤专用）。
class _RoomBarPainter extends CustomPainter {
  const _RoomBarPainter({
    required this.kind,
    required this.skin,
    required this.palette,
    this.radius = 0,
  });

  final RoomBarKind kind;
  final AppSkin skin;
  final AppPalette palette;

  /// 槽位容器的圆角（0 = 直角槽位，如房间顶栏）。
  ///
  /// ★ 2.51.5：圆角槽位（状态条 8 / 席位卡 `Radii.md` / 弹层头 10）里，一切
  ///   直线纹样都要收在圆角以内，否则会在圆角容器上露出直角。
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    if (w < 8 || h < 8) return;
    final bool dark = palette.brightness == Brightness.dark;
    final Color accent = palette.gold;

    canvas.save();
    if (radius > 0) {
      canvas.clipRRect(
        RRect.fromRectAndRadius(
            Offset.zero & size, Radius.circular(radius)),
        doAntiAlias: true,
      );
    }

    // 上下两条发丝线：把细长条「框」起来（alpha ≤ 0.45）。
    // 两端收到圆弧起点之后，圆角槽位上才不会画出直角。
    final double lineInset = math.max(0.0, math.min(radius, w / 2));
    canvas.drawLine(
      Offset(lineInset, 0.5),
      Offset(w - lineInset, 0.5),
      _stroke(accent.withValues(alpha: dark ? 0.34 : 0.42), 1),
    );
    canvas.drawLine(
      Offset(lineInset, h - 0.5),
      Offset(w - lineInset, h - 0.5),
      _stroke(accent.withValues(alpha: dark ? 0.16 : 0.22), 1),
    );

    switch (skin) {
      case AppSkin.coc:
        _cocOrnament(canvas, size);
        break;
      case AppSkin.dnd:
        _dndOrnament(canvas, size);
        break;
      case AppSkin.classic:
        break;
    }
    canvas.restore();
  }

  /// 克苏鲁：底部一排「符文刻度」（纯短线，不是字形）+ 右侧一枚偏心眼纹。
  void _cocOrnament(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    // 刻度：贴着底线的一排短竖线，间距 14px，高 3px，alpha 0.16。
    final Paint tick = _stroke(palette.teal.withValues(alpha: 0.16), 1);
    final double x0 = math.max(10, radius);
    for (double x = x0; x < w - x0; x += 14) {
      canvas.drawLine(Offset(x, h - 2.5), Offset(x, h - 5.5), tick);
    }
    // 偏心眼：只在够宽的条上画，且 alpha 极低（≤ 0.16），不与胶囊文字打架。
    if (kind == RoomBarKind.topbar && w > 320 && h > 26) {
      _eye(canvas, Offset(w * 0.5, h * 0.5), math.min(h * 0.34, 12));
    }
    if (kind == RoomBarKind.seat) {
      // 席位卡：四角加粗（沿卡片圆角，收在 8px 内边距里）。
      _seatAccents(canvas, size, palette.gold.withValues(alpha: 0.4));
    }
    if (kind == RoomBarKind.sheet) {
      // 弹层头：左侧一道竖向黄铜压线（标题在左，纹样不压字）。
      canvas.drawLine(
        Offset(3.5, 5),
        Offset(3.5, h - 5),
        _stroke(palette.gold.withValues(alpha: 0.40), 1.4),
      );
    }
  }

  /// 龙与地下城：极淡菱格 + 底部龙鳞弧带 + 右侧小菱形。
  void _dndOrnament(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Color leather = palette.textMute;
    // 菱格：alpha 0.05，只在够高的条上画。
    if (h > 24) {
      final Paint p = _stroke(leather.withValues(alpha: 0.05), 1);
      const double step = 18;
      for (double x = -h; x < w + h; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x + h, h), p);
        canvas.drawLine(Offset(x + h, 0), Offset(x, h), p);
      }
    }
    // 龙鳞弧带：贴底的一排小弧。
    final Paint arc = _stroke(palette.gold.withValues(alpha: 0.20), 1);
    const double r = 5;
    final double x0 = math.max(6, radius);
    for (double x = x0; x < w - x0; x += r * 2) {
      canvas.drawArc(
        Rect.fromLTWH(x, h - r - 1.5, r * 2, r * 2),
        math.pi,
        math.pi,
        false,
        arc,
      );
    }
    if (kind == RoomBarKind.topbar && w > 320 && h > 26) {
      _diamond(canvas, Offset(w * 0.5, h * 0.5), math.min(h * 0.3, 9));
    }
    if (kind == RoomBarKind.seat) {
      _seatAccents(canvas, size, palette.gold.withValues(alpha: 0.45));
    }
    if (kind == RoomBarKind.sheet) {
      // 弹层头：左侧一道竖向鎏金压线。
      canvas.drawLine(
        Offset(3.5, 5),
        Offset(3.5, h - 5),
        _stroke(palette.gold.withValues(alpha: 0.48), 1.4),
      );
    }
  }

  void _eye(Canvas canvas, Offset c, double radius) {
    if (radius < 4) return;
    final Color brass = palette.gold;
    canvas.drawCircle(c, radius, _stroke(brass.withValues(alpha: 0.16), 1));
    canvas.drawCircle(c, radius * 0.6, _stroke(brass.withValues(alpha: 0.10), 1));
    final Rect r = Rect.fromCircle(center: c, radius: radius * 0.82);
    canvas.drawArc(r, math.pi * 1.12, math.pi * 0.76, false,
        _stroke(brass.withValues(alpha: 0.20), 1.1));
    canvas.drawArc(r, math.pi * 0.12, math.pi * 0.76, false,
        _stroke(brass.withValues(alpha: 0.12), 1));
    canvas.drawCircle(c, math.max(1.1, radius * 0.12),
        Paint()..color = palette.arcane.withValues(alpha: 0.24));
  }

  void _diamond(Canvas canvas, Offset c, double r) {
    if (r < 3) return;
    final Path path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r * 0.72, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r * 0.72, c.dy)
      ..close();
    canvas.drawPath(path, _stroke(palette.gold.withValues(alpha: 0.24), 1));
    canvas.drawPath(path, Paint()..color = palette.gold.withValues(alpha: 0.06));
  }

  /// 席位卡四角加粗：沿卡片圆角走（2.51.5 起不再画直角包角）。
  void _seatAccents(Canvas canvas, Size size, Color color) {
    const double e = 3.5;
    if (size.width <= e * 2 + 4 || size.height <= e * 2 + 4) return;
    final RRect rr = RRect.fromRectAndRadius(
      Rect.fromLTWH(e, e, size.width - e * 2, size.height - e * 2),
      Radius.circular(math.max(2.0, radius - e)),
    );
    drawRoundedCornerAccents(canvas, rr, 6.0, _stroke(color, 1.4));
  }

  @override
  bool shouldRepaint(_RoomBarPainter old) =>
      old.kind != kind ||
      old.skin != skin ||
      old.palette != palette ||
      old.radius != radius;
}

/// 关键事件横幅（`Art.e18Banner*`）在主题皮肤下的取图。
///
/// 5 张 16:9 事件底图是**插画**（不是拉伸的小控件），主题皮肤下按主题重新
/// 取图；没有主题图时回退经典图，由 `ArtImage` 保持原样。
String roomBannerArt(String classicAsset) => Art.eventBannerFor(classicAsset);
