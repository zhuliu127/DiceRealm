// ============================================================
// skin_geom.dart — 皮肤矢量装饰的公共几何件
// ============================================================
//
// ★ 2.51.5：圆角统一。房间里所有面板 / 按钮 / 席位卡 / 状态条 / 弹层头都是
//   **圆角**容器，而 2.51.4 及更早的矢量装饰在四个角上画的是**直角 L 形包角**
//   —— 叠在一起时同一个角上会同时出现「圆弧 + 直角」两套轮廓（用户
//   2026-12-05 真机反馈：「有些 UI 的边框又有圆角又有直角，是不是和以前的 UI
//   重叠冲突了」）。结论：**保留圆角**，把角上的装饰改成沿圆角走。
//
//   本文件只提供这一件事，四处画师（房间面板框 / 按钮底板 / 细长条 / 首页装饰）
//   共用，保证「圆角口径」只有一个真源。
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 沿 [rr] 的四个圆角各画一段加粗描边：每角 = 一段圆弧 + 弧两端各一段直线。
///
/// · 视觉上就是「把圆角描粗一点」，任何尺寸下都**不会出现直角**。
/// · [arm]：弧两端往直边延伸的长度，会被夹到「相邻两角不打架」的范围内。
/// · [paint]：必须是 `PaintingStyle.stroke`；线宽中心落在 [rr] 的路径上。
/// · 半径 < 0.5、或尺寸放不下两个角时**什么都不画**（与「任意尺寸都成立」一致）。
/// · 只认四角等半径的圆角矩形（本项目所有槽位都是等半径）。
void drawRoundedCornerAccents(
  Canvas canvas,
  RRect rr,
  double arm,
  Paint paint,
) {
  final Rect rect = rr.outerRect;
  final double r = rr.tlRadius.x;
  if (r < 0.5) return;
  final double room = (math.min(rect.width, rect.height) - r * 2) / 2;
  if (room <= 0) return;
  final double s = math.min(arm, room);

  // (cx, cy) = 角的顶点；sx / sy = ±1，指向矩形内部。
  //
  // 弧的起点恒在「水平边」上、终点恒在「竖直边」上，所以四个角的角度是：
  //   起点角 = -sy·π/2（上面的角从正上方起、下面的角从正下方起）
  //   扫过角 = -sx·sy·π/2（往矩形内部拐）
  void one(double cx, double cy, double sx, double sy) {
    final Path p = Path()
      ..moveTo(cx + sx * (r + s), cy)
      ..lineTo(cx + sx * r, cy)
      ..arcTo(
        Rect.fromCircle(center: Offset(cx + sx * r, cy + sy * r), radius: r),
        -sy * math.pi / 2,
        -sx * sy * math.pi / 2,
        false,
      )
      ..lineTo(cx, cy + sy * (r + s));
    canvas.drawPath(p, paint);
  }

  one(rect.left, rect.top, 1, 1);
  one(rect.right, rect.top, -1, 1);
  one(rect.left, rect.bottom, 1, -1);
  one(rect.right, rect.bottom, -1, -1);
}
