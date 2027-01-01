// ============================================================
// widgets/gp_toolbar.dart — 块 11 / 12（两侧共用）工具栏壳（设计 §2.5 / T02-S2.4）
//
// 只做三件事：**缩放控件** + **快捷动作行** + **扩展插槽**。
//
// ★ 结构约束（不靠样式）：工具栏**不在**缩放容器（Transform.scale）里，
//   是它的**兄弟节点**；旧版 `transform:scale()` 会生成 containing block，
//   导致底部工具条跟着缩放/定位失效（room-ui.js:2683-2686），P5 保留此可见结果。
//
// ★ 跨任务编译边界：骰子条（T03）、KP 工具扩展（T04）、手绘板入口（T05）
//   一律经 [extensions] 插槽注入；[mainActions] 是**扁平进主 Wrap** 的动作插槽。
//
// ★ T-30 契约：凡挂 `RoomKeys.action(op)` 的按钮，`enabled` 必须恰好等于
//   `gate.can(op)`（P17 唯一例外：锁定态可叠 `!locked`，见 gp_dice_bar.dart）。
//
// ★ P10 第 2 期 B（用户口述「工具栏可以增加高度，让按钮显示全」）：
//   本组件不写死高度、不做横向滚动；高度由内容（Wrap 多行）撑开。
//
// ★ v2.51.13（需求 1，用户原话「让 KP 工具栏和玩家工具栏都可以收起，收起后
//   变为一个窄的工具条，再次点击可以展开」）：
//   · 新增 [GpToolbar.collapsible]：竖屏 / 手机横屏（`!dock`）为 true，
//     平板横屏固定网格（`dock`）为 false（横屏网格下工具栏本就为一整行，
//     收起无意义且会破坏网格高度）。
//   · 展开态：顶部一条 30dp 手柄（「收起工具条 ▾」）+ 原工具栏内容；
//     收起态：只剩这条 30dp 窄条（带缩放百分比，文案改「展开工具条 ▴」）。
//   · 手柄 key = [GpToolbarKeys.toggle] —— **绝不放进 quickRow**，避免破坏
//     `qa_236` 对 quickRow 内 DFS 顺序（zoomPercent → gpZoomReset → mainActions）
//     的断言；`collapsible == false`（平板横屏）时手柄完全不渲染，几何逐字不变。
// ============================================================

import 'package:flutter/material.dart';

import '../room_finish.dart';

import '../room_scope.dart';
import '../room_ui_local.dart';
import '../room_keys.dart';
import '../../art.dart';
import '../room_skin.dart';
import '../../../theme.dart' show Palette;
import 'room_button_size.dart'
    show RoomBtnSize, RoomTapTile, clampBtnText;
import 'room_panel_kit.dart' show RoomTap;

/// 工具栏内部的稳定 key（容器 key 由页面挂在槽位上，见 RoomKeys）。
class GpToolbarKeys {
  const GpToolbarKeys._();

  static const Key zoomPercent = ValueKey<String>('gpToolbar/zoomPercent');
  static const Key quickRow = ValueKey<String>('gpToolbar/quickRow');
  static const Key extensions = ValueKey<String>('gpToolbar/extensions');

  /// v2.51.13（需求 1）：收起 / 展开手柄（**不在** quickRow 内）。
  static const Key toggle = ValueKey<String>('gpToolbar/toggle');
}

/// 块 11：底部工具条（缩放 + 快捷动作 + 扩展插槽）。
class GpToolbar extends StatefulWidget {
  const GpToolbar({
    super.key,
    this.extensions = const <Widget>[],
    this.mainActions = const <Widget>[],
    this.locked = false,
    this.collapsible = false,
  });

  /// 扩展插槽：骰子条 / KP 工具扩展 / 手绘板入口……由 T03–T05 注入。
  final List<Widget> extensions;

  /// **主组**动作（与两个缩放控件同处第 1 行、同一个 `Wrap`）。
  ///
  /// ★ 为什么需要这个插槽：`extensions` 是**嵌套** Wrap，而骰子条窄档
  ///   `width: double.infinity` ⇒ 嵌套 Wrap 恒等于可用宽 ⇒ 扩展里的按钮
  ///   永远不可能与缩放按钮同处第 1 行。把「更多工具 / 对抗 / San」放这里
  ///   （扁平进主 Wrap）后，手机竖屏第 1 行才排得满。
  /// ★ 注入方：`room_game_page.dart#_buildToolbar`。
  final List<Widget> mainActions;

  /// 本人处于昏迷 / 疯狂 / 濒死 / 死亡等**锁定态**（由注入方计算后传入）。
  /// 本组件当前没有黑名单按钮（P-4 删「下一轮 / 转战斗」后只剩两个纯视图
  /// 缩放控件，属白名单），故内部不叠加 `!locked`；真正需锁的动作由
  /// 注入方的 `mainActions` 与 `GpDiceBar.locked` 负责。
  final bool locked;

  /// v2.51.13（需求 1）：是否允许收起为窄工具条。
  /// 竖屏 / 手机横屏（`!dock`）为 `true`；平板横屏固定网格（`dock`）为 `false`。
  final bool collapsible;

  @override
  State<GpToolbar> createState() => _GpToolbarState();
}

class _GpToolbarState extends State<GpToolbar> {
  /// 用户主动收起后为 true —— 只显示一条 30dp 窄条（带缩放百分比），
  /// 再点手柄即展开。默认展开。
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    final scope = RoomScope.of(context);
    // ★ 必须自己订阅本地态：RoomScope 只订阅会话；工具栏在缩放容器之外，
    //   不单独订阅就会「点缩放按钮后百分比数字不刷新」。
    return ListenableBuilder(
      listenable: scope.local,
      builder: (BuildContext _, Widget? _) => _bar(context, scope),
    );
  }

  /// 工具条本体（订阅之后才构建，保证读到的 zoom / 模式都是最新的）。
  Widget _bar(BuildContext context, RoomScope scope) {
    final local = scope.local;
    final theme = Theme.of(context);
    final bool collapsed = widget.collapsible && _collapsed;

    final Widget body;
    if (!widget.collapsible) {
      // 平板横屏固定网格（dock）：与旧版逐字一致 —— 直接返回可滚动内容，
      // 由页面 `ConstrainedBox` 限高、内容超出即滚动（不加任何手柄/Column，
      // 保持 p10_t3 / qa_236 的几何断言一字不动）。
      body = _content(context, local);
    } else if (collapsed) {
      // 收起态：只剩一条 30dp 窄条（带缩放百分比）。
      body = _handleRow(context, local, true);
    } else {
      // 展开态（竖屏 / 手机横屏）：手柄 + 可滚动内容。内容用 `Flexible`
      // 包住，极矮屏（如 320dp 高 × 2.0 字号）上由它吸收剩余高度并滚动，
      // **不会**把 Column 撑出 RenderFlex overflow。
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _handleRow(context, local, false),
          Flexible(child: _content(context, local)),
        ],
      );
    }

    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      elevation: 3,
      // 工具栏底纹（E16）：纯背景，不动按钮结构与任何 Key。
      child: DecoratedBox(
        decoration: RoomFinish.of(context)?.bar ?? BoxDecoration(
          // ★ 2.51.4：主题皮肤改画矢量底纹，经典皮肤仍贴原图。
          image: roomClassicImage(Art.toolbar, Palette.isDark ? 0.32 : 0.16),
        ),
        child: body,
      ),
    );
  }

  /// 工具栏内容（缩放 + 主组动作 + 扩展），高度由内容撑开，极矮屏兜底滚动。
  Widget _content(BuildContext context, RoomUiLocal local) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Wrap(
          key: GpToolbarKeys.quickRow,
          spacing: 4,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            // ---- 缩放（60 / 70 / 80 / 90 / 100 循环） ----
            // ★ P16：主组按钮统一 80×40（`RoomBtnSize.toolbarTile`）；
            //   定宽走 `RoomTapTile`，但 `100%` 内容宽 87>80，套紧约束
            //   会溢出 7dp ⇒ 缩放按钮只给 minSize + clampBtnText。
            clampBtnText(
              RoomTap(
                key: GpToolbarKeys.zoomPercent,
                icon: Icons.zoom_out_map,
                label: '${(local.zoom * 100).round()}%',
                hint: '点按切换缩放档位（60%–100%）',
                minSize: RoomBtnSize.toolbarTile,
                onTap: () => local.setZoom(_nextZoom(local.zoom) / 100),
              ),
            ),
            RoomTapTile(
              roomKey: RoomKeys.gpZoomReset,
              size: RoomBtnSize.toolbarTile,
              icon: Icons.center_focus_strong,
              hint: '重置缩放',
              onTap: () => local.setZoom(RoomUiLocal.zoomMax),
            ),
            // ---- 主组动作（P17 插槽）----
            ...widget.mainActions,
            // ---- 扩展插槽（骰子条 / 工具 / 手绘板入口）----
            Wrap(
              key: GpToolbarKeys.extensions,
              spacing: 4,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: widget.extensions,
            ),
          ],
        ),
      ),
    );
  }

  /// 收起 / 展开手柄：一条 30dp 窄条。展开时显示「收起工具条 ▾」；
  /// 收起后此窄条即「窄工具条」（带缩放百分比），文案「展开工具条 ▴」。
  Widget _handleRow(
    BuildContext context,
    RoomUiLocal local,
    bool collapsed,
  ) {
    final theme = Theme.of(context);
    return InkWell(
      key: GpToolbarKeys.toggle,
      onTap: () => setState(() => _collapsed = !_collapsed),
      child: SizedBox(
        height: 30,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              collapsed ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 18,
            ),
            const SizedBox(width: 4),
            Text(
              collapsed ? '展开工具条' : '收起工具条',
              style: theme.textTheme.labelSmall,
            ),
            if (collapsed) ...<Widget>[
              const SizedBox(width: 12),
              Text(
                '${(local.zoom * 100).round()}%',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 下一个缩放档位（百分数）。当前值不在档位上时回到最小档。
  static int _nextZoom(double zoom) {
    final percent = (zoom * 100).round();
    final steps = RoomUiLocal.zoomSteps;
    final i = steps.indexOf(percent);
    if (i < 0) return steps.first;
    return steps[(i + 1) % steps.length];
  }
}
