// ============================================================
// widgets/ra_mod_confirm.dart — 玩家掷骰前的「奖励 / 惩罚骰」确认
//
// 需求（v2.51.13，用户原话）：玩家在底部工具栏选了 N 个奖励骰 / M 个惩罚骰
// 后，该奖惩**对所有投骰操作生效**。为避免「误选后忘记清空」导致连续几次
// 投骰都带错奖惩骰，在玩家点按骰子 / 检定按钮真正投骰前弹一次确认：
// 若为误选，可取消本次操作（并可顺手把奖惩骰归零）。
//
// ★ 只读 + 只弹一次确认：默认不改任何本地态；只有玩家点「清空奖惩骰并取消」
//   才把 bonus / penalty 归零（复用 `RoomUiLocal.setBonus/setPenalty(0)`）。
// ★ 项目门禁「零裸 showDialog」→ 走统一入口 `showRoomSheet`。
// ★ 玩家没有任何奖惩骰时直接放行（不弹窗）；KP / 旁观者不弹（调用方自行跳过）。
// ============================================================

import 'package:flutter/material.dart';

import '../room_scope.dart';
import '../sheets/room_sheet.dart' show showRoomSheet;
import 'room_panel_kit.dart' show RoomTap;

/// 确认弹层按钮 key（供测试稳定命中）。
class RaModConfirmKeys {
  const RaModConfirmKeys._();

  static const Key cont = ValueKey<String>('raModConfirm/continue');
  static const Key cancel = ValueKey<String>('raModConfirm/cancel');
  static const Key clear = ValueKey<String>('raModConfirm/clear');
}

/// 若当前工具栏带着奖励骰或惩罚骰，投骰前弹确认。
///
/// 返回 `true` 表示「继续投骰」；`false` 表示「取消本次操作」（不改奖惩骰，
/// 除非玩家点了「清空奖惩骰并取消」）。无奖惩骰时直接返回 `true`（不弹窗）。
Future<bool> confirmRaModsForRoll(BuildContext context) async {
  final RoomScope scope = RoomScope.read(context);
  final local = scope.local;
  if (local.bonus <= 0 && local.penalty <= 0) return true;
  final parts = <String>[
    if (local.bonus > 0) '${local.bonus} 个奖励骰',
    if (local.penalty > 0) '${local.penalty} 个惩罚骰',
  ].join(' + ');
  final bool? ok = await showRoomSheet<bool>(
    context: context,
    title: '奖励 / 惩罚骰确认',
    body: (BuildContext _) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        '本次掷骰将带 $parts（来自底部工具栏已选项）。\n'
        '确认继续投骰？若为误选，可取消本次操作，或清空奖惩骰后再掷。',
        style: const TextStyle(fontSize: 13, height: 1.5),
      ),
    ),
    actions: <Widget>[
      RoomTap(
        key: RaModConfirmKeys.cont,
        label: '继续投骰',
        hint: '带着当前已选的奖惩骰继续',
        onTap: () => Navigator.of(context).pop<bool>(true),
      ),
      RoomTap(
        key: RaModConfirmKeys.cancel,
        label: '取消本次投骰',
        hint: '撤回本次操作，保留已选奖惩骰',
        onTap: () => Navigator.of(context).pop<bool>(false),
      ),
      RoomTap(
        key: RaModConfirmKeys.clear,
        label: '清空奖惩骰并取消',
        hint: '把奖励骰 / 惩罚骰归零，然后取消本次投骰',
        onTap: () {
          local.setBonus(0);
          local.setPenalty(0);
          Navigator.of(context).pop<bool>(false);
        },
      ),
    ],
  );
  return ok ?? false;
}
