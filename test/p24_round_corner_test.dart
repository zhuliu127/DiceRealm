// ============================================================
// p24_round_corner_test.dart — 圆角统一（2.51.5）
// ============================================================
//
// 用户 2026-12-05 真机反馈：「有些 UI 的边框又有圆角又有直角，是不是和以前的
// UI 重叠冲突了。保留圆角就挺好」。
//
// 根因：面板框 / 按钮底板 / 席位卡 / 状态条 / 弹层头的矢量装饰在四个角上画的是
// **直角 L 形包角**（以及顶到角上的直线高光 / 发丝线），叠在圆角容器上时同一个
// 角会同时出现「圆弧 + 直角」两套轮廓。
//
// 本文件用**像素**守这件事（不看代码、只看画出来的结果），两个探测器：
//
//   A. `_outside` —— 圆角矩形之外不许有像素。抓「装饰顶到容器直角上」
//      （旧发丝线 / 旧按钮角标就是这种）。
//   B. `_cornerL` —— 圆角区内不许出现**直角顶点**：对每个被画到的像素取
//      「横向连续长度」与「纵向连续长度」的较小值，四角取最大。实测圆弧上这个
//      值是 4（弧端切线接近水平/垂直的那一小段），直角 L 形包角的顶点上它是臂长
//      （实测 ≥6）。所以阈值取 5：圆弧过、直角包角挂。
//      旧包角内缩 4.5px、卡片圆角 12px —— 顶点离圆弧只差 1.4px，**A 抓不到**
//      （见「探测器自检」里对旧形状 `expect(_outside, 0)` 的显式记录），只有 B 能抓。
//
//   ① 探测器自检 —— 故意画一个旧式直角包角，断言 B 抓得到、A 抓不到（防空测试）；
//   ② 公共几何件 / 面板框 / 按钮底板 / 圆角底纹槽位在 coc / dnd 下同时过 A 和 B；
//   ③ 四个角**必须**都画到了（不许靠「什么都不画」蒙混过关）。
// ============================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dice_realm/theme.dart';
import 'package:dice_realm/ui/room/room_skin.dart';
import 'package:dice_realm/ui/skin_geom.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const List<AppSkin> _kThemed = <AppSkin>[AppSkin.coc, AppSkin.dnd];

void _use(AppSkin skin, Brightness b) => Palette.useSkin(skin, b);

Brightness _brightnessOf(AppSkin s) =>
    s == AppSkin.dnd ? Brightness.light : Brightness.dark;

/// 把 [child] 按 [size] 画进一张 1:1 离屏位图，返回 RGBA 字节。
Future<Uint8List> _shot(WidgetTester tester, Widget child, Size size) async {
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      // 关掉 DEBUG 角标：它是 WidgetsApp 自己的 CustomPaint，会混进「找装饰画师」
      // 的候选里。
      debugShowCheckedModeBanner: false,
      home: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(width: size.width, height: size.height, child: child),
        ),
      ),
    ),
  );
  await tester.pump();
  final RenderRepaintBoundary b =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  // 注意：toImage / toByteData 必须整段包在同一个 runAsync 里，出了 runAsync 再
  // await 会让 widget 测试永远挂住（fake async 区里等不到引擎回调）。
  final Uint8List? out = await tester.runAsync(() async {
    final ui.Image img = await b.toImage();
    final ByteData? data =
        await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final Uint8List bytes = data!.buffer.asUint8List();
    img.dispose();
    return bytes;
  });
  await tester.pump();
  return out!;
}

/// 只把 [tree] 里那一层**矢量装饰画师**单独画出来（底纹渐变是 DecoratedBox 画的，
/// 混在一起时整片填充会让探测器 B 失效，所以要隔离）。
Future<Uint8List> _decoShot(WidgetTester tester, Widget tree, Size size) async {
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: tree),
      ),
    ),
  );
  await tester.pump();
  final List<CustomPaint> candidates = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .where((CustomPaint c) => c.painter != null)
      .toList();
  expect(candidates, hasLength(1),
      reason: '矢量装饰画师不止一个，隔离不可靠：'
          '${candidates.map((CustomPaint c) => c.painter.runtimeType).toList()}');
  return _shot(
      tester, CustomPaint(painter: candidates.first.painter, size: size), size);
}

/// 像素中心是否落在「圆角矩形 [rect]/[radius] 外扩 [tol]」以内。
bool _inside(Offset p, Rect rect, double radius, double tol) {
  final Rect e = rect.inflate(tol);
  final double r = radius + tol;
  if (!e.contains(p)) return false;
  final double cx = p.dx.clamp(e.left + r, e.right - r);
  final double cy = p.dy.clamp(e.top + r, e.bottom - r);
  final double dx = p.dx - cx;
  final double dy = p.dy - cy;
  return dx * dx + dy * dy <= r * r;
}

/// 探测器 A：画在圆角矩形之外（外扩 [tol] 之外）的像素数。
int _outside(Uint8List rgba, Size size, Rect rect, double radius,
    {double tol = 1.5}) {
  final int w = size.width.round();
  final int h = size.height.round();
  int bad = 0;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      if (rgba[(y * w + x) * 4 + 3] == 0) continue;
      if (!_inside(Offset(x + 0.5, y + 0.5), rect, radius, tol)) bad++;
    }
  }
  return bad;
}

/// 探测器 B：四个圆角区内「直角顶点」的最大强度。
///
/// 对圆角区内每个被画到的像素，取它的横向连续长度与纵向连续长度的较小值；
/// 圆弧上这个值只有 2 左右，直角 L 形包角的顶点上它是臂长。
int _cornerL(Uint8List rgba, Size size, Rect rect, double radius) {
  final int w = size.width.round();
  final int h = size.height.round();
  bool on(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && rgba[(y * w + x) * 4 + 3] != 0;
  final double s = math.max(2.0, radius - 1.0);
  final List<Rect> boxes = <Rect>[
    Rect.fromLTWH(rect.left, rect.top, s, s),
    Rect.fromLTWH(rect.right - s, rect.top, s, s),
    Rect.fromLTWH(rect.left, rect.bottom - s, s, s),
    Rect.fromLTWH(rect.right - s, rect.bottom - s, s, s),
  ];
  int best = 0;
  for (final Rect box in boxes) {
    for (int y = box.top.floor(); y < box.bottom.ceil(); y++) {
      for (int x = box.left.floor(); x < box.right.ceil(); x++) {
        if (!on(x, y)) continue;
        int hRun = 1;
        for (int i = x - 1; i >= 0 && on(i, y); i--) {
          hRun++;
        }
        for (int i = x + 1; i < w && on(i, y); i++) {
          hRun++;
        }
        int vRun = 1;
        for (int j = y - 1; j >= 0 && on(x, j); j--) {
          vRun++;
        }
        for (int j = y + 1; j < h && on(x, j); j++) {
          vRun++;
        }
        final int m = math.min(hRun, vRun);
        if (m > best) best = m;
      }
    }
  }
  return best;
}

/// [region] 内被画到的像素数（默认整张）。
int _painted(Uint8List rgba, Size size, {Rect? region}) {
  final int w = size.width.round();
  final int h = size.height.round();
  final Rect r = region ?? Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
  int n = 0;
  for (int y = r.top.floor(); y < r.bottom.ceil() && y < h; y++) {
    for (int x = r.left.floor(); x < r.right.ceil() && x < w; x++) {
      if (x < 0 || y < 0) continue;
      if (rgba[(y * w + x) * 4 + 3] != 0) n++;
    }
  }
  return n;
}

/// 四个角各取一个 [side] 见方的小块，断言每块都画到了东西。
void _expectFourCornersPainted(Uint8List rgba, Size size, double side,
    {int min = 3}) {
  final double w = size.width;
  final double h = size.height;
  final Map<String, Rect> boxes = <String, Rect>{
    'TL': Rect.fromLTWH(0, 0, side, side),
    'TR': Rect.fromLTWH(w - side, 0, side, side),
    'BL': Rect.fromLTWH(0, h - side, side, side),
    'BR': Rect.fromLTWH(w - side, h - side, side, side),
  };
  boxes.forEach((String name, Rect box) {
    expect(_painted(rgba, size, region: box), greaterThanOrEqualTo(min),
        reason: '$name 角上什么都没画（装饰被整体跳过了）');
  });
}

void main() {
  tearDown(() => _use(AppSkin.classic, Brightness.dark));

  // ------------------------------------------------------------
  // ① 探测器自检（防空测试）
  // ------------------------------------------------------------
  group('探测器自检（防空测试）', () {
    testWidgets('旧式直角 L 形包角：探测器 B 抓得到、探测器 A 抓不到',
        (WidgetTester tester) async {
      const Size size = Size(200, 120);
      const double radius = 12;
      final Uint8List rgba = await _shot(
        tester,
        CustomPaint(
          size: size,
          painter: _LegacySquareBrackets(size: size, radius: radius),
        ),
        size,
      );
      // 旧包角内缩 4.5px，整根都在圆角矩形**以内** —— 只查「越界」是查不出来的。
      expect(_outside(rgba, size, Offset.zero & size, radius), 0,
          reason: '前提变了：旧包角现在会越界，那 A 单独就够用');
      // 直角顶点必须被抓到，否则后面所有 `_cornerL <= 3` 都是空断言。
      expect(_cornerL(rgba, size, Offset.zero & size, radius),
          greaterThanOrEqualTo(6),
          reason: '探测器 B 抓不到直角包角 —— 后面所有圆角断言都是空断言');
    });
  });

  // ------------------------------------------------------------
  // ② 公共几何件
  // ------------------------------------------------------------
  group('drawRoundedCornerAccents', () {
    testWidgets('四角都画到、不越界、无直角顶点', (WidgetTester tester) async {
      const Size size = Size(200, 120);
      const Rect rect = Rect.fromLTWH(10, 10, 180, 100);
      const double radius = 12;
      final Uint8List rgba = await _shot(
        tester,
        CustomPaint(
          size: size,
          painter: _AccentPainter(rect: rect, radius: radius, arm: 7),
        ),
        size,
      );
      expect(_outside(rgba, size, rect, radius), 0, reason: '圆角之外有像素');
      expect(_cornerL(rgba, size, rect, radius), lessThanOrEqualTo(5),
          reason: '角上还有直角顶点');
      _expectFourCornersPainted(rgba, size, 26);
    });

    testWidgets('半径为 0（直角槽位）时什么都不画', (WidgetTester tester) async {
      const Size size = Size(120, 40);
      final Uint8List rgba = await _shot(
        tester,
        CustomPaint(
          size: size,
          painter: _AccentPainter(
              rect: const Rect.fromLTWH(4, 4, 112, 32), radius: 0, arm: 7),
        ),
        size,
      );
      expect(_painted(rgba, size), 0);
    });

    testWidgets('极小尺寸（放不下两个角）时什么都不画', (WidgetTester tester) async {
      const Size size = Size(20, 20);
      final Uint8List rgba = await _shot(
        tester,
        CustomPaint(
          size: size,
          painter: _AccentPainter(
              rect: const Rect.fromLTWH(2, 2, 16, 16), radius: 12, arm: 7),
        ),
        size,
      );
      expect(_painted(rgba, size), 0);
    });
  });

  // ------------------------------------------------------------
  // ③ 面板框（SectionBox 的圆角 Card 里那一层）
  // ------------------------------------------------------------
  group('RoomPanelFrame：圆角之外无像素、无直角顶点', () {
    for (final AppSkin s in _kThemed) {
      testWidgets('$s 面板框', (WidgetTester tester) async {
        _use(s, _brightnessOf(s));
        const Size size = Size(220, 130);
        const double radius = 12; // RoomTheme.panelRadius
        final Uint8List rgba = await _shot(
          tester,
          const RoomPanelFrame(insidePadding: 10, radius: radius),
          size,
        );
        // 画师的外框：内缩 3.5、圆角 radius - 3.5。
        const Rect outer = Rect.fromLTWH(3.5, 3.5, 220 - 7, 130 - 7);
        expect(_outside(rgba, size, outer, radius - 3.5), 0,
            reason: '$s 面板框在圆角之外画了东西');
        expect(_cornerL(rgba, size, outer, radius - 3.5), lessThanOrEqualTo(5),
            reason: '$s 面板框角上还有直角顶点（直角包角没清干净）');
        _expectFourCornersPainted(rgba, size, 20);
      });
    }
  });

  // ------------------------------------------------------------
  // ④ 按钮底板
  // ------------------------------------------------------------
  group('roomButtonPlatePainter：圆角之外无像素', () {
    for (final AppSkin s in _kThemed) {
      for (final bool enabled in <bool>[true, false]) {
        testWidgets('$s 底板 enabled=$enabled', (WidgetTester tester) async {
          _use(s, _brightnessOf(s));
          const Size size = Size(140, 48);
          final CustomPainter p = roomButtonPlatePainter(enabled: enabled)!;
          final Uint8List rgba =
              await _shot(tester, CustomPaint(painter: p, size: size), size);
          final double rad = SkinRuntime.shape.radiusMd - 2.5;
          const Rect r = Rect.fromLTWH(2.5, 2.5, 140 - 5, 48 - 5);
          expect(_outside(rgba, size, r, rad), 0,
              reason: '$s 按钮底板在圆角之外画了东西');
          _expectFourCornersPainted(rgba, size, 14, min: 2);
        });
      }
    }
  });

  // ------------------------------------------------------------
  // ⑤ 圆角底纹槽位（状态条 8 / 席位卡 Radii.md / 弹层头 10）
  // ------------------------------------------------------------
  group('roomThemedTexture：圆角槽位', () {
    final Map<String, (RoomBarKind, double)> slots =
        <String, (RoomBarKind, double)>{
      'status(8)': (RoomBarKind.status, 8),
      'seat(Radii.md)': (RoomBarKind.seat, 11),
      'sheet(10)': (RoomBarKind.sheet, 10),
      'dice(8)': (RoomBarKind.dice, 8),
      'toolbar(8)': (RoomBarKind.toolbar, 8),
    };
    for (final AppSkin s in _kThemed) {
      for (final MapEntry<String, (RoomBarKind, double)> e in slots.entries) {
        testWidgets('$s ${e.key}', (WidgetTester tester) async {
          _use(s, _brightnessOf(s));
          const Size size = Size(260, 56);
          final double radius = e.value.$2;
          final Widget tree = roomThemedTexture(
            e.value.$1,
            const SizedBox.expand(),
            borderRadius: BorderRadius.circular(radius),
          );
          // A：整块（渐变底 + 装饰）不许越出圆角。
          final Uint8List whole = await _shot(tester, tree, size);
          expect(_outside(whole, size, Offset.zero & size, radius), 0,
              reason: '$s ${e.key} 槽位在圆角之外画了东西');
          // B：只看矢量装饰层，角上不许有直角顶点。
          final Uint8List deco = await _decoShot(tester, tree, size);
          expect(_cornerL(deco, size, Offset.zero & size, radius),
              lessThanOrEqualTo(5),
              reason: '$s ${e.key} 装饰层角上还有直角顶点');
        });
      }
    }

    testWidgets('顶栏（直角槽位）仍然铺满整条：发丝线顶到两端',
        (WidgetTester tester) async {
      _use(AppSkin.coc, Brightness.dark);
      const Size size = Size(260, 56);
      final Uint8List rgba = await _shot(
        tester,
        roomThemedTexture(RoomBarKind.topbar, const SizedBox.expand()),
        size,
      );
      // 直角槽位没有圆角可收：四角必须照旧画满（否则就是「为了不越界把纹样砍了」）。
      expect(_painted(rgba, size, region: const Rect.fromLTWH(0, 0, 4, 4)),
          greaterThan(0));
    });
  });
}

/// 旧实现（2.51.4 及更早）：四角直角 L 形包角，内缩 4.5px。**只给探测器自检用**，
/// 不进产品。
class _LegacySquareBrackets extends CustomPainter {
  const _LegacySquareBrackets({required this.size, required this.radius});

  final Size size;
  final double radius;

  @override
  void paint(Canvas canvas, Size s) {
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFFFCC66)
      ..strokeWidth = 1.6
      ..isAntiAlias = true;
    const double e = 4.5;
    const double arm = 7;
    void one(double cx, double cy, double sx, double sy) {
      canvas.drawLine(Offset(cx, cy), Offset(cx + sx * arm, cy), p);
      canvas.drawLine(Offset(cx, cy), Offset(cx, cy + sy * arm), p);
    }

    one(e, e, 1, 1);
    one(size.width - e, e, -1, 1);
    one(e, size.height - e, 1, -1);
    one(size.width - e, size.height - e, -1, -1);
  }

  @override
  bool shouldRepaint(_LegacySquareBrackets old) => false;
}

/// 直接把公共几何件画出来（测它自己）。
class _AccentPainter extends CustomPainter {
  const _AccentPainter({
    required this.rect,
    required this.radius,
    required this.arm,
  });

  final Rect rect;
  final double radius;
  final double arm;

  @override
  void paint(Canvas canvas, Size size) {
    drawRoundedCornerAccents(
      canvas,
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      arm,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFFFFCC66)
        ..strokeWidth = 1.6
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_AccentPainter old) => false;
}
