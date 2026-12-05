// ============================================================
// p23_room_skin_test.dart — 房间 / 游戏内 UI 的四主题皮肤（2.51.4）
//
// 守两件事：
//   ① **默认皮肤逐值不变** —— `RoomChrome` / `roomClassicImage` /
//      `roomThemedTexture` / `roomButtonPlatePainter` / `roomBannerArt`
//      在 classic 下必须与 2.50.1 的硬编码值完全一致（房间有 200+ 条
//      几何与取色断言，一个字节都不能漂）。
//   ② **主题皮肤零布局影响** —— 同样的槽位换皮后尺寸必须一模一样
//      （矢量纹样只画不改布局），且四套皮肤都能渲染不抛异常。
// ============================================================

import 'package:dice_realm/theme.dart';
import 'package:dice_realm/ui/art.dart';
import 'package:dice_realm/ui/room/room_skin.dart';
import 'package:dice_realm/ui/room/widgets/room_event_banner.dart'
    show RoomBannerItem, RoomEventBanner, RoomEventBannerKeys;
import 'package:dice_realm/ui/room/widgets/room_panel_kit.dart'
    show RoomButtonSkin, SectionBox;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const List<AppSkin> _kSkins = <AppSkin>[
  AppSkin.classic,
  AppSkin.coc,
  AppSkin.dnd,
];

void _use(AppSkin skin, Brightness b) => Palette.useSkin(skin, b);

/// 5 张事件横幅的经典资源（`Art` 是单一真源）。
const List<String> _kBannerArts = <String>[
  Art.e18BannerCombat,
  Art.e18BannerCombatEnd,
  Art.e18BannerDeath,
  Art.e18BannerMadness,
  Art.e18BannerRipped,
];

Widget _host(Widget child) => MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  tearDown(() => _use(AppSkin.classic, Brightness.dark));

  // ------------------------------------------------------------
  // RoomChrome
  // ------------------------------------------------------------
  group('RoomChrome：默认皮肤逐值不变', () {
    test('经典暗色 = 2.50.1 的 _TopbarInk 暗色值', () {
      _use(AppSkin.classic, Brightness.dark);
      final RoomChrome c = RoomChrome.of();
      expect(c.scrim, const Color(0xCC0B1119));
      expect(c.chip, const Color(0xE6101420));
      expect(c.chipEdge, const Color(0x59D4A94A));
      expect(c.ink, const Color(0xFFE8EEF7));
      expect(c.emphasis, const Color(0xFFF0C96A));
      expect(c.shade, const Color(0xFF000000));
      expect(c.imageOpacity, 0.20);
      expect(c.shadows.length, 2);
      expect(c.shadows.first.offset, const Offset(0.5, 0.5));
      expect(c.shadows.first.blurRadius, 1.2);
      expect(c.shadows.last.offset, const Offset(-0.4, -0.4));
      expect(c.shadows.last.blurRadius, 0.8);
    });

    test('经典亮色 = 2.50.1 的 _TopbarInk 亮色值', () {
      _use(AppSkin.classic, Brightness.light);
      final RoomChrome c = RoomChrome.of();
      expect(c.scrim, const Color(0xCCFFFCF5));
      expect(c.chip, const Color(0xE6FFFDF7));
      expect(c.chipEdge, const Color(0x806B5836));
      expect(c.ink, const Color(0xFF2C2240));
      expect(c.emphasis, const Color(0xFF8A6116));
      expect(c.shade, const Color(0xFFFFFFFF));
      expect(c.imageOpacity, 0.14);
    });

    test('主题皮肤从色板取色（coc 暗 / dnd 亮），不再用硬编码墨色', () {
      _use(AppSkin.coc, Brightness.dark);
      final RoomChrome coc = RoomChrome.of();
      expect(coc.ink, Palette.text);
      expect(coc.emphasis, Palette.goldStr);
      // 胶囊底色 = 色板 surface3 降不透明度（半透明才透得出底纹）
      expect(coc.chip, Palette.surface3.withValues(alpha: coc.chip.a));
      expect(coc.chip.a, lessThan(1.0));
      expect(coc.chipEdge, Palette.gold.withValues(alpha: coc.chipEdge.a));
      expect(coc.shade, const Color(0xFF000000));

      _use(AppSkin.dnd, Brightness.light);
      final RoomChrome dnd = RoomChrome.of();
      expect(dnd.ink, Palette.text);
      expect(dnd.emphasis, Palette.goldStr);
      expect(dnd.chip, Palette.surface2.withValues(alpha: dnd.chip.a));
      expect(dnd.shade, const Color(0xFFFFFFFF));
    });

    test('主题皮肤钉住亮度：dnd 即使传 dark 也走亮色色板', () {
      _use(AppSkin.dnd, Brightness.dark);
      expect(Palette.brightness, Brightness.light);
      expect(RoomChrome.of().shade, const Color(0xFFFFFFFF));
    });
  });

  // ------------------------------------------------------------
  // 底纹 / 底板 / 横幅取图的皮肤分派
  // ------------------------------------------------------------
  group('皮肤分派：经典贴原图，主题画矢量', () {
    test('roomClassicImage：经典返回 DecorationImage，主题返回 null', () {
      _use(AppSkin.classic, Brightness.dark);
      expect(roomClassicImage(Art.statusBar, 0.4), isNotNull);
      for (final AppSkin s in <AppSkin>[AppSkin.coc, AppSkin.dnd]) {
        _use(s, Brightness.dark);
        expect(roomClassicImage(Art.statusBar, 0.4), isNull, reason: '$s');
      }
    });

    test('roomThemedTexture：经典原样返回 child（同一实例）', () {
      _use(AppSkin.classic, Brightness.dark);
      const Widget child = SizedBox(width: 10, height: 10);
      expect(identical(roomThemedTexture(RoomBarKind.status, child), child),
          isTrue);
      _use(AppSkin.coc, Brightness.dark);
      expect(identical(roomThemedTexture(RoomBarKind.status, child), child),
          isFalse);
    });

    test('roomButtonPlatePainter：经典 null（不叠加任何画师）', () {
      _use(AppSkin.classic, Brightness.dark);
      expect(roomButtonPlatePainter(enabled: true), isNull);
      expect(roomButtonPlatePainter(enabled: false), isNull);
      for (final AppSkin s in <AppSkin>[AppSkin.coc, AppSkin.dnd]) {
        _use(s, Brightness.dark);
        expect(roomButtonPlatePainter(enabled: true), isNotNull, reason: '$s');
        expect(roomButtonPlatePainter(enabled: false), isNotNull, reason: '$s');
      }
    });

    test('roomBannerArt：经典原样，主题换 coc/dnd 专属图，未知路径不动', () {
      for (final String art in _kBannerArts) {
        _use(AppSkin.classic, Brightness.dark);
        expect(roomBannerArt(art), art);
        _use(AppSkin.coc, Brightness.dark);
        expect(roomBannerArt(art), startsWith('assets/images/coc/coc_event_'));
        _use(AppSkin.dnd, Brightness.light);
        expect(roomBannerArt(art), startsWith('assets/images/dnd/dnd_event_'));
      }
      for (final AppSkin s in _kSkins) {
        _use(s, Brightness.dark);
        expect(roomBannerArt('assets/images/unknown.png'),
            'assets/images/unknown.png');
      }
    });
  });

  // ------------------------------------------------------------
  // 零布局影响
  // ------------------------------------------------------------
  group('换皮不改布局', () {
    testWidgets('SectionBox / RoomButtonSkin / RoomTexture 四套皮肤尺寸一致',
        (WidgetTester tester) async {
      final Map<String, Size> sizes = <String, Size>{};
      for (final AppSkin s in _kSkins) {
        _use(s, Brightness.dark);
        await tester.pumpWidget(_host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SectionBox(
                key: const Key('box'),
                title: '面板',
                child: const SizedBox(width: 160, height: 60),
              ),
              RoomButtonSkin(
                key: const Key('btn'),
                enabled: true,
                child: const SizedBox(width: 48, height: 48),
              ),
              RoomTexture(
                key: const Key('tex'),
                asset: Art.topbar,
                opacity: 0.2,
                kind: RoomBarKind.topbar,
                child: const SizedBox(width: 200, height: 40),
              ),
            ],
          ),
        ));
        await tester.pumpAndSettle();
        sizes['${s.id}_box'] = tester.getSize(find.byKey(const Key('box')));
        sizes['${s.id}_btn'] = tester.getSize(find.byKey(const Key('btn')));
        sizes['${s.id}_tex'] = tester.getSize(find.byKey(const Key('tex')));
      }
      final Size box = sizes['classic_box']!;
      final Size btn = sizes['classic_btn']!;
      final Size tex = sizes['classic_tex']!;
      expect(box.width, greaterThan(160));
      expect(btn, const Size(48, 48));
      expect(tex, const Size(200, 40));
      for (final AppSkin s in <AppSkin>[AppSkin.coc, AppSkin.dnd]) {
        expect(sizes['${s.id}_box'], box, reason: '$s 面板尺寸漂了');
        expect(sizes['${s.id}_btn'], btn, reason: '$s 按钮尺寸漂了');
        expect(sizes['${s.id}_tex'], tex, reason: '$s 顶栏底纹尺寸漂了');
      }
    });
  });

  // ------------------------------------------------------------
  // 事件横幅
  // ------------------------------------------------------------
  group('事件横幅：四套皮肤都能渲染，16:9 不裁切', () {
    testWidgets('主图层比例恒为 16:9；遮罩 / 文字底衬按皮肤取色',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 450));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final AppSkin s in _kSkins) {
        _use(s, s == AppSkin.dnd ? Brightness.light : Brightness.dark);
        await tester.pumpWidget(_host(
          RoomEventBanner(
            banner: RoomBannerItem(
              1,
              '沈砚清 陷入临时疯狂',
              '症状将持续 3 轮',
              Art.e18BannerMadness,
              DateTime(2026),
            ),
          ),
        ));
        await tester.pumpAndSettle();

        final Size art = tester.getSize(find.byKey(RoomEventBannerKeys.art(1)));
        expect(art.width / art.height, closeTo(16 / 9, 0.01),
            reason: '$s 主图层被裁 / 变形');

        expect(find.byKey(RoomEventBannerKeys.title(1)), findsOneWidget);
        expect(find.byKey(RoomEventBannerKeys.subtitle(1)), findsOneWidget);

        final ColoredBox mask = tester.widget<ColoredBox>(
            find.byKey(RoomEventBannerKeys.mask(1)));
        if (s == AppSkin.classic) {
          expect(mask.color, RoomEventBanner.mask, reason: '默认皮肤遮罩变了');
        } else {
          expect(mask.color, isNot(RoomEventBanner.mask), reason: '$s');
          expect(mask.color.a, lessThan(1.0), reason: '遮罩必须半透明');
        }
      }
    });
  });
}
