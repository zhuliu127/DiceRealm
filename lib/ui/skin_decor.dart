// ============================================================
// skin_decor.dart — 非默认皮肤的矢量装饰（无位图、无文字）
// ============================================================
//
// ★ 存在理由：主题皮肤里「小控件 / 需要拉伸的槽位」不许用位图 —— 位图换肤要重画
//   一套素材，而且位图拉伸会变形、小图上 AI 生图会留脏像素；矢量装饰只要换色板
//   就能跟着主题走。
// ★ 2.51.0：墨纸 / 星穹 两套已下线，换成「克苏鲁的呼唤」（固定暗色）与
//   「龙与地下城」（固定亮色）。
// ★ 三条铁律（改之前先读）：
//   1. 绝不画文字 / 字形 / 符号（含印章上的字）—— 文案由 App 渲染。
//   2. 低对比：纹样 alpha 不超过 0.35、边框线不超过 0.5，不许大面积饱和色块。
//   3. 任意尺寸都成立：短边 < 40px 退化成「底色 + 细边线 + 极少量点」，
//      宽或高 < 8px 直接不画。
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../skin.dart';
import 'skin_geom.dart';

/// 装饰槽位的矢量替代品：与 ArtImage 一样的外部尺寸语义。
class SkinDecorBox extends StatelessWidget {
  const SkinDecorBox({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.opacity,
    this.alignment = Alignment.center,
  });

  /// 原位图路径。这里只当 seed 用：同一槽位每次进页面图案都一样，换槽位图案
  /// 就换 —— 否则所有横幅会长成一个样。
  final String path;

  final double? width;
  final double? height;
  final double? opacity;

  /// 决定「视觉重心」落在哪一角：印章 / 星芒的位置、渐变的亮端。位图时代它选的
  /// 是裁切位置；矢量没有可裁的东西，就改成选重心。
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    // 皮肤状态在 SkinRuntime 里，不能读 Theme.of(context)：装饰槽位可能挂在
    // ThemeData 之外，读 Theme 会拿到上一套皮肤。
    final _SkinDecorPainter painter = _SkinDecorPainter(
      seed: _seedOfPath(path),
      skin: SkinRuntime.skin,
      palette: SkinRuntime.palette,
      anchor: alignment,
      backdrop: false,
    );

    // LayoutBuilder 只读约束、从不给父级加约束，所以两种调用方式下外部布局都与
    // 原来放位图时一致。
    Widget box = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final Size biggest = c.biggest;
        // 无界约束（放进 Column / ListView）时给不出尺寸：CustomPaint 不接受无限
        // size，硬填会触发 RenderCustomPaint 断言，所以退化成不画。
        final bool bounded = biggest.width.isFinite && biggest.height.isFinite;
        return CustomPaint(painter: painter, size: bounded ? biggest : Size.zero);
      },
    );

    // 给了尺寸就按尺寸来（与 ArtImage(width:, height:) 语义对齐）；只给一个维度时
    // 另一维跟随父级，要比例请两个都给。
    if (width != null || height != null) {
      box = SizedBox(width: width, height: height, child: box);
    }
    if (opacity != null) box = Opacity(opacity: opacity!, child: box);
    return box;
  }
}

/// 全屏背景（非默认皮肤用）。取代 AppBackground 里的位图背景 + 渐变。
class SkinBackdrop extends StatelessWidget {
  const SkinBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // ★ 为什么是 CustomPaint(child:) 而不是 Stack + Positioned.fill：Stack 的非定位
    //   子节点拿到的是松约束，会把 child 的布局改掉（房间那 200+ 条几何断言会整片
    //   红）。CustomPaint 把原约束原样透给 child、自己按 child 的尺寸画 —— 约束零
    //   改动，背景也正好铺满 child。代价：child 必须自己铺满（和原 AppBackground 一样）。
    return CustomPaint(
      painter: _SkinDecorPainter(
        seed: _seedOfPath('skin-backdrop'),
        skin: SkinRuntime.skin,
        palette: SkinRuntime.palette,
        anchor: Alignment.center,
        backdrop: true,
      ),
      child: child,
    );
  }
}

/// 位图插画的双色调染色滤镜（非默认皮肤下给"有语义的插画"用）。
class SkinDuotone {
  const SkinDuotone._();

  /// 返回一个把灰度映射到「暗色到亮色」双色调的 ColorFilter。
  static ColorFilter filterFor(AppSkin skin, AppPalette palette) {
    // classic 必须原样不染色：返回单位矩阵，调用方不用为默认皮肤分支。
    if (skin == AppSkin.classic) {
      return const ColorFilter.matrix(<double>[
        1, 0, 0, 0, 0, 0, 1, 0, 0, 0,
        0, 0, 1, 0, 0, 0, 0, 0, 1, 0,
      ]);
    }

    final (Color shadow, Color light) = _pairFor(skin, palette);
    // out = dark + (light - dark) * lum，lum = 0.2126R + 0.7152G + 0.0722B。
    // ★ 第 5 列是归一化 0~1 的平移量（不是 0~255）：写成 255 会把整张图顶成纯白。
    //   alpha 行原样保留（最后一行 0,0,0,1,0）。
    final double dr = light.r - shadow.r;
    final double dg = light.g - shadow.g;
    final double db = light.b - shadow.b;
    return ColorFilter.matrix(<double>[
      dr * 0.2126, dr * 0.7152, dr * 0.0722, 0, shadow.r,
      dg * 0.2126, dg * 0.7152, dg * 0.0722, 0, shadow.g,
      db * 0.2126, db * 0.7152, db * 0.0722, 0, shadow.b,
      0, 0, 0, 1, 0,
    ]);
  }

  /// (暗部色, 亮部色)。
  ///
  /// · 克苏鲁：深渊青黑 → 做旧象牙（插画读成「雾里的旧照片」）。
  /// · 龙与地下城：深棕皮革 → 亮羊皮纸（插画读成「印在羊皮纸上的插图」）。
  ///
  /// 都用传入的 `palette` 而不是 `SkinRuntime`：调用方可能正拿着另一套色板。
  static (Color, Color) _pairFor(AppSkin skin, AppPalette palette) {
    switch (skin) {
      case AppSkin.coc:
        return (const Color(0xFF07100F), const Color(0xFFEDE3C8));
      case AppSkin.dnd:
        return (const Color(0xFF3A2418), const Color(0xFFFBF3E2));
      case AppSkin.classic:
        // classic 走单位矩阵，不会到这里；给个安全值防止断言。
        return (palette.bg, palette.surface);
    }
  }
}

/// 确定性伪随机：同一个 seed 永远出同一串数。
/// ★ 自己写 LCG（常量与 parchment.dart 同一组）而不用 `math.Random(seed)`：`Random`
///   的序列不保证跨 SDK 版本一致；装饰图案一旦「每次进页面都变」会被当成 bug 报上来。
class _Lcg {
  _Lcg(int seed) : _state = (seed & 0x7fffffff) | 1;
  int _state;

  /// 下一个 [0,1) 的数。
  double next() {
    _state = (_state * 1664525 + 1013904223) & 0x7fffffff;
    return _state / 0x7fffffff;
  }

  /// [a,b) 区间内的数。
  double span(double a, double b) => a + (b - a) * next();
}

/// 路径到 seed。同一槽位（同一路径）图案稳定，不同槽位图案不同。
int _seedOfPath(String path) {
  int h = 7;
  for (int i = 0; i < path.length; i++) {
    // 乘数取小值：h * 31 远小于 2^53，Web（JS double）上也是精确的。
    h = (h * 31 + path.codeUnitAt(i)) % 2147483647;
  }
  return h;
}

/// 三套皮肤共用的矢量装饰画笔。
/// ★ 性能约定：元素数量按面积封顶（点不超过 60、线段不超过 40），全是 O(n) 单层
///   循环，且不在 paint 里分配列表 —— 星点位置用纯函数按格子重算，星座连线不必
///   先把点存起来。
class _SkinDecorPainter extends CustomPainter {
  const _SkinDecorPainter({
    required this.seed,
    required this.skin,
    required this.palette,
    required this.anchor,
    required this.backdrop,
  });

  final int seed;
  final AppSkin skin;
  final AppPalette palette;
  final Alignment anchor;

  /// true = 全屏背景：只画底纹，且每点面积更大（密度更低，内容要压在上面）。
  final bool backdrop;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    // ★ 宽或高 < 8px 直接不画：这么小的槽位里任何纹样都会糊成一团脏色。
    if (!w.isFinite || !h.isFinite || w < 8 || h < 8) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (skin) {
      case AppSkin.classic:
        _paintClassic(canvas, size);
      case AppSkin.coc:
        _paintCoc(canvas, size);
      case AppSkin.dnd:
        _paintDnd(canvas, size);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SkinDecorPainter old) =>
      old.seed != seed || old.skin != skin || old.palette != palette || old.anchor != anchor || old.backdrop != backdrop;

  /// 元素预算：按面积给并封顶 60（硬上限，再大就成噪点）。全屏背景的「每点面积」
  /// 是槽位的 4 倍多，所以同样面积下密度明显更低。
  int _budget(Size size) {
    final double perPoint = backdrop ? 12000 : 2800;
    return (size.width * size.height / perPoint).floor().clamp(0, 60);
  }

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  /// 重心落在哪一角（正负 1）。居中对齐时按传统落在右下。
  Offset get _corner =>
      Offset(anchor.x == 0 ? 1.0 : anchor.x.sign, anchor.y == 0 ? 1.0 : anchor.y.sign);

  /// 铺底：两色之间的柔和渐变，亮端跟着重心走 —— 换对齐方式时光感也跟着换。
  void _fillGradient(Canvas canvas, Size size, Color a, Color b) {
    final Rect rect = Offset.zero & size;
    final Offset c = _corner;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(c.dx, c.dy),
          end: Alignment(-c.dx, -c.dy),
          colors: <Color>[a, b],
        ).createShader(rect),
    );
  }

  /// 全屏底：先铺 bg，再叠径向 + 线性两层柔和渐变（alpha 0.5~0.9），免得底色死板。
  void _fillBackdropBase(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Offset c = _corner;
    canvas.drawRect(rect, Paint()..color = palette.bg);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(c.dx * 0.5, c.dy * 0.6),
          radius: 1.15,
          colors: <Color>[palette.bgGradA.withValues(alpha: 0.9), palette.bgGradB.withValues(alpha: 0.5)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[palette.bgGradA.withValues(alpha: 0.55), palette.bg.withValues(alpha: 0.85)],
        ).createShader(rect),
    );
  }

  /// 极小槽位（短边 < 40px）退化：底色 + 一条细边线 + 极少量点（纹样挤在小条里只会变成脏色）。
  void _paintTiny(Canvas canvas, Size size, Color line, Color dot) {
    final double w = size.width;
    final double h = size.height;
    final double rad =
        math.min(SkinShape.of(skin).radiusSm, math.min(w, h) * 0.18);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(0.5, 0.5, w - 1, h - 1), Radius.circular(rad)),
      _stroke(line, 1),
    );
    final _Lcg r = _Lcg(seed);
    final Paint p = Paint()..color = dot;
    for (int i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(r.span(2, w - 2), r.span(2, h - 2)), 0.9, p);
    }
  }

  /// 默认皮肤的纯矢量简版。调用方不会在 classic 下用它，但必须能画不崩。
  void _paintClassic(Canvas canvas, Size size) {
    if (backdrop) {
      _fillBackdropBase(canvas, size);
      return;
    }
    _fillGradient(canvas, size, palette.bgGradA, palette.bgGradB);
    final double inset = (math.min(size.width, size.height) * 0.05).clamp(3.0, 6.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(inset, inset, size.width - inset, size.height - inset),
        Radius.circular(
            math.min(SkinShape.of(skin).radiusSm, size.shortestSide * 0.18)),
      ),
      _stroke(palette.gold.withValues(alpha: 0.4), 1),
    );
  }

  // ==========================================================
  // 克苏鲁的呼唤（固定暗色）
  //
  // 视觉语言：做旧黄铜双线框 + 黄铜包角/铆钉 + 偏心「眼」戒环 + 底雾带。
  // ★ 绝不画对角线十字（会被读成「图片加载失败」），也绝不画任何字形 ——
  //   克苏鲁的「符号」一律用纯几何（圆环 / 弧 / 点）表达。
  // ==========================================================
  void _paintCoc(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double short = math.min(w, h);
    final Color brass = palette.gold;

    if (backdrop) {
      _fillBackdropBase(canvas, size);
      _cocFog(canvas, size);
      _cocRings(canvas, size, brass);
      return;
    }

    // 底：surface → bg 的柔和渐变（旧纸压进暗处）。
    _fillGradient(canvas, size, palette.surface, palette.bg);
    if (short < 40) {
      _paintTiny(canvas, size, brass.withValues(alpha: 0.42), brass.withValues(alpha: 0.22));
      return;
    }

    // 1. 双线黄铜内框（做旧金属框，两道细线相距 2.5px）。
    //    ★ 2.51.5：框线改圆角 —— 槽位多在圆角卡片里，方框会与卡片圆角打架。
    final double inset = (short * 0.05).clamp(3.0, 7.0);
    final Rect frame = Rect.fromLTRB(inset, inset, w - inset, h - inset);
    final double rad = math.min(SkinShape.of(skin).radiusSm, short * 0.18);
    final RRect frameRr =
        RRect.fromRectAndRadius(frame, Radius.circular(rad));
    canvas.drawRRect(frameRr, _stroke(brass.withValues(alpha: 0.36), 1));
    final Rect inner = frame.deflate(2.5);
    if (inner.width > 10 && inner.height > 10) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            inner, Radius.circular(math.max(1.0, rad - 2.5))),
        _stroke(brass.withValues(alpha: 0.16), 1),
      );
    }

    // 2. 四角加粗：沿圆角走（2.51.5 起不再画直角 L 形包角 / 铆钉）。
    drawRoundedCornerAccents(canvas, frameRr, (short * 0.12).clamp(6.0, 22.0),
        _stroke(brass.withValues(alpha: 0.5), 1.3));

    // 3. 偏心「眼」纹：两层戒环 + 一颗瞳孔点，落在重心一侧（避开左侧叠的标题）。
    final Offset c = _corner;
    _cocEye(
      canvas,
      Offset(c.dx > 0 ? w * 0.74 : w * 0.26, h * 0.5),
      (short * 0.2).clamp(6.0, 46.0),
      brass,
    );

    // 4. 底雾带：贴着内框底部的两条淡雾线（不做对角线）。
    final _Lcg r = _Lcg(seed ^ 0x2c8f11);
    for (int i = 0; i < 2; i++) {
      final double y = frame.bottom - 6 - i * 5 - r.span(0, 2);
      final double pad = frame.left + 10 + r.span(0, 8);
      canvas.drawLine(
        Offset(pad, y),
        Offset(frame.right - 10 - r.span(0, 8), y + r.span(-1.2, 1.2)),
        _stroke(palette.teal.withValues(alpha: 0.14), 1),
      );
    }
  }

  /// 偏心「眼」：外戒环 + 内戒环 + 弧状上眼睑 + 瞳孔点。纯几何，无字形。
  void _cocEye(Canvas canvas, Offset center, double radius, Color brass) {
    if (radius < 4) return;
    canvas.drawCircle(center, radius,
        _stroke(brass.withValues(alpha: 0.16), 1));
    canvas.drawCircle(center, radius * 0.62,
        _stroke(brass.withValues(alpha: 0.1), 1));
    // 上眼睑弧 + 下眼睑弧（两段 40° 左右的弧，读起来像「睁开的眼」）。
    final Rect r = Rect.fromCircle(center: center, radius: radius * 0.82);
    canvas.drawArc(r, math.pi * 1.12, math.pi * 0.76, false,
        _stroke(brass.withValues(alpha: 0.22), 1.2));
    canvas.drawArc(r, math.pi * 0.12, math.pi * 0.76, false,
        _stroke(brass.withValues(alpha: 0.12), 1));
    canvas.drawCircle(center, math.max(1.2, radius * 0.1),
        Paint()..color = palette.arcane.withValues(alpha: 0.28));
  }

  /// 全屏底纹：雾带（横向柔光条）。
  void _cocFog(Canvas canvas, Size size) {
    final int n = math.min(_budget(size), 12);
    final _Lcg r = _Lcg(seed ^ 0x2c8f11);
    for (int i = 0; i < n; i++) {
      final double y = r.span(0, size.height);
      final double x0 = r.span(-0.15, 0.45) * size.width;
      final double len = r.span(0.3, 0.7) * size.width;
      canvas.drawLine(
        Offset(x0, y),
        Offset(x0 + len, y + r.span(-6, 6)),
        _stroke(palette.teal.withValues(alpha: 0.05), r.span(3, 9)),
      );
    }
  }

  /// 全屏底纹：两段极大的偏心戒环（像从海底抬头看到的巨大同心圆）。
  void _cocRings(Canvas canvas, Size size, Color brass) {
    final _Lcg r = _Lcg(seed ^ 0x1e3d7b);
    final double base = math.min(size.width, size.height);
    final Offset center =
        Offset(size.width * r.span(0.3, 0.7), size.height * r.span(0.25, 0.65));
    for (int i = 0; i < 2; i++) {
      final double rad = base * r.span(0.6, 1.25);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: rad),
        r.span(0, math.pi * 2),
        r.span(0.9, 2.2),
        false,
        _stroke(brass.withValues(alpha: i == 0 ? 0.13 : 0.08), 1),
      );
    }
  }

  // ==========================================================
  // 龙与地下城（固定亮色）
  //
  // 视觉语言：圆角鎏金外框 + 皮革内线 + 四角金包角 + 底部龙鳞纹带 +
  //           中央极淡压印菱形（羊皮纸上的火漆压痕）。
  // ==========================================================
  void _paintDnd(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double short = math.min(w, h);
    final Color gold = palette.gold;
    final Color leather = palette.textMute;

    if (backdrop) {
      _fillBackdropBase(canvas, size);
      _dndLattice(canvas, size, leather);
      return;
    }

    _fillGradient(canvas, size, palette.surface, palette.bg);
    if (short < 40) {
      _paintTiny(canvas, size, gold.withValues(alpha: 0.45),
          leather.withValues(alpha: 0.25));
      return;
    }

    final double inset = (short * 0.05).clamp(3.0, 7.0);
    final Rect frame = Rect.fromLTRB(inset, inset, w - inset, h - inset);
    final double rad = math.min(SkinShape.of(skin).radiusSm, short * 0.18);
    // 1. 鎏金圆角外框 + 皮革色内线（书页边缘）。
    canvas.drawRRect(
      RRect.fromRectAndRadius(frame, Radius.circular(rad)),
      _stroke(gold.withValues(alpha: 0.4), 1.4),
    );
    final Rect inner = frame.deflate(3);
    if (inner.width > 10 && inner.height > 10) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner, Radius.circular(math.max(1.0, rad - 2))),
        _stroke(leather.withValues(alpha: 0.3), 1),
      );
    }

    // 2. 四角金包角：沿圆角加粗（2.51.5 起不再画直角短 L 线 —— 羊皮纸不钉钉，
    //    也不画直角）。
    drawRoundedCornerAccents(
      canvas,
      RRect.fromRectAndRadius(
          frame.deflate(5), Radius.circular(math.max(1.0, rad - 5))),
      (short * 0.1).clamp(5.0, 16.0),
      _stroke(gold.withValues(alpha: 0.55), 1.2),
    );

    // 3. 底部龙鳞纹带：一排向上拱的鳞片弧。
    final double bandH = (short * 0.1).clamp(5.0, 18.0);
    final Rect band = Rect.fromLTRB(
        frame.left + 8, frame.bottom - bandH - 3, frame.right - 8, frame.bottom - 3);
    if (band.width > 12 && band.height > 4) {
      _dndScales(canvas, band, gold.withValues(alpha: 0.24));
    }

    // 4. 中央压印菱形（火漆印的几何读法，alpha 极低，不挡正文）。
    final Offset c = _corner;
    final Offset d = Offset(c.dx > 0 ? w * 0.76 : w * 0.24, h * 0.5);
    final double dr = (short * 0.16).clamp(4.0, 34.0);
    final Path dia = Path()
      ..moveTo(d.dx, d.dy - dr)
      ..lineTo(d.dx + dr * 0.72, d.dy)
      ..lineTo(d.dx, d.dy + dr)
      ..lineTo(d.dx - dr * 0.72, d.dy)
      ..close();
    canvas.drawPath(dia, _stroke(gold.withValues(alpha: 0.14), 1));
    canvas.drawPath(
      dia,
      Paint()..color = palette.danger.withValues(alpha: 0.05),
    );
  }

  /// 龙鳞纹：一排向上拱的弧（鳞片），条数按宽度自适应且封顶 24 段。
  void _dndScales(Canvas canvas, Rect band, Color color) {
    final int n = (band.width / (band.height * 1.6)).floor().clamp(2, 24);
    final double step = band.width / n;
    final Paint p = _stroke(color, 1);
    for (int i = 0; i < n; i++) {
      final double x = band.left + i * step;
      canvas.drawArc(
        Rect.fromLTWH(x, band.top, step, band.height * 1.4),
        math.pi,
        math.pi,
        false,
        p,
      );
    }
  }

  /// 全屏底纹：斜向菱格（皮革压纹）。只画两族平行线，段数封顶 26。
  void _dndLattice(Canvas canvas, Size size, Color leather) {
    final int n = math.min(_budget(size), 13).clamp(1, 13);
    final double step = size.width / n;
    final Paint p = _stroke(leather.withValues(alpha: 0.045), 1);
    for (int i = 0; i < n; i++) {
      final double x = i * step;
      canvas.drawLine(Offset(x, 0), Offset(x - size.height * 0.5, size.height), p);
      canvas.drawLine(Offset(x, 0), Offset(x + size.height * 0.5, size.height), p);
    }
    // 上下各一条「皮革包边」的横向暗带，给全屏底一点分界。
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, math.max(2.0, size.height * 0.012)),
      Paint()..color = leather.withValues(alpha: 0.10),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - math.max(2.0, size.height * 0.012),
          size.width, math.max(2.0, size.height * 0.012)),
      Paint()..color = leather.withValues(alpha: 0.10),
    );
  }
}
