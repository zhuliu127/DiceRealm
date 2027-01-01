// 验证两种外层明暗主题下，CoC 房间背景均按屏幕方向取景。
// 外部主题和全局色板必须保持原值。仅房间内部采用深色主题。
import 'package:dice_realm/domain/room_types.dart' show kHostSeat;
import 'package:dice_realm/theme.dart' show Palette;
import 'package:dice_realm/ui/art.dart' show Art, ArtImage;
import 'package:dice_realm/ui/room/room_game_page.dart' show RoomGamePage;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart';

const _background = 'assets/images/coc/coc_game_bg_9x16.webp';

class _Case {
  const _Case(this.name, this.w, this.h, this.brightness);
  final String name;
  final double w, h;
  final Brightness brightness;
  bool get landscape => w > h;
}

const _kCases = [
  _Case('横屏平板 1280×800 / 暗色', 1280, 800, Brightness.dark),
  _Case('横屏小窗 780×320 / 暗色', 780, 320, Brightness.dark),
  _Case('横屏平板 1280×800 / 亮色', 1280, 800, Brightness.light),
  _Case('竖屏手机 360×640 / 暗色', 360, 640, Brightness.dark),
  _Case('竖屏平板 820×1180 / 亮色', 820, 1180, Brightness.light),
  _Case('横屏手机 1080×500 / 亮色', 1080, 500, Brightness.light),
];
Widget _app(RoomUiFixture f, String seat, Brightness b) {
  Palette.useBrightness(b);
  return MaterialApp(
    theme: b == Brightness.dark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true),
    home: f.scoped(seat, child: const RoomGamePage()),
  );
}

Future<void> _boot(
  WidgetTester tester, {
  required String seat,
  required double w,
  required double h,
  required Brightness brightness,
}) async {
  final RoomUiFixture f = RoomUiFixture();
  await f.boot(inGame: true); // 真实 action 开团 + 玩家带完整卡（同 p12）
  useRoomScreen(tester, w, h); // 内部 addTearDown 恢复 physicalSize / dpr
  await tester.pumpWidget(_app(f, seat, brightness));
  await tester.pump();
}

void main() {
  // Palette 是全局可变状态：每条用例起点一致，结束复位，不污染其它用例。
  setUp(() => Palette.useBrightness(Brightness.dark));
  tearDown(() => Palette.useBrightness(Brightness.dark));

  for (final _Case c in _kCases) {
    for (final String seat in <String>[kHostSeat, 'p1']) {
      final String who = seat == kHostSeat ? 'KP' : '玩家';
      const short = _background;

      testWidgets('$who · ${c.name} → 实际渲染 $short', (
        WidgetTester tester,
      ) async {
        // Arrange：显式设屏幕尺寸 + 皮肤，pump 真游戏页。
        await _boot(
          tester,
          seat: seat,
          w: c.w,
          h: c.h,
          brightness: c.brightness,
        );

        final BuildContext ctx = tester.element(
          find.byType(RoomGamePage).first,
        );
        final String tag = '${c.name} / $who';

        // 守卫 1：页面确实渲染出来了，且没抛异常（否则后续断言无意义）。
        expect(
          find.byType(RoomGamePage),
          findsOneWidget,
          reason: '$tag：游戏页没渲染出来，背景断言无意义',
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '$tag：游戏页渲染时抛异常（布局溢出会在这里冒出来）',
        );

        // 守卫 2：显式尺寸真的生效。默认视口 800×600 是横屏，若
        // useRoomScreen 没生效，竖屏用例会在这里先红，避免「竖屏分支被
        // 默认横屏掩盖、断言因别的原因偶然绿」的假绿。
        final Size mq = MediaQuery.of(ctx).size;
        expect(
          mq.width > mq.height,
          c.landscape,
          reason:
              '$tag：页面实际读到的 MediaQuery.size = '
              '${mq.width}×${mq.height}，方向与用例声明的 '
              '${c.landscape ? '横屏' : '竖屏'} 不符 —— '
              'useRoomScreen 没生效或默认 800×600 横屏没被覆盖',
        );

        // 守卫 3：全局色板和页面外层主题仍保持用户选择，
        // 若没切，下面断言测的其实是另一套皮肤。
        expect(
          Palette.brightness,
          c.brightness,
          reason:
              '$tag：全局色板没切到 ${c.brightness}，'
              '背景断言测的不是目标皮肤',
        );
        expect(
          Theme.of(ctx).brightness,
          c.brightness,
          reason: '$tag：MaterialApp theme 与目标皮肤不一致',
        );

        final bg = find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName == _background,
        );
        expect(bg, findsOneWidget, reason: tag);
        final image = tester.widget<Image>(bg);
        expect(image.fit, BoxFit.cover);
        expect(
          image.alignment,
          c.landscape ? const Alignment(0, -.3) : Alignment.center,
        );
        expect(tester.getSize(bg), mq);
        expect(Theme.of(tester.element(bg)).brightness, Brightness.dark);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is ArtImage &&
                    {
                      Art.gameBg,
                      Art.gameBgLight,
                      Art.gameBgLand,
                      Art.gameBgLandLight,
                    }.contains(w.path) ||
                w is Image &&
                    w.image is AssetImage &&
                    (w.image as AssetImage).assetName ==
                        'assets/images/dnd/dnd_game_bg_9x16.webp',
          ),
          findsNothing,
          reason: tag,
        );
      });
    }
  }
}
