// ============================================================
// p22_skin_test.dart — 2.51.0 四套主题（默认暗 / 默认亮 / 克苏鲁 / 龙与地下城）
//
// 这一批最容易「看起来做了、其实没生效」的几件事，各用硬断言守住：
//
//   ① 默认主题**逐值不变**：`AppPalette.dark/light` 与 `SkinShape.classic`
//      的旧值被 p16 / qa_236 逐字断言，这里再钉一遍 —— 换主题不许顺手改老值。
//   ② 换主题真的生效：设置里点了「克苏鲁的呼唤」，`MaterialApp.theme` 的
//      scaffold 底色与某个叶子 Text 的颜色都必须变成 coc 色板的值
//      （只断言 settings 里的字符串是不够的，见 p7 的注释）。
//   ③ 单版主题的亮度被钉住：克苏鲁恒暗、龙与地下城恒亮，设置里残留的
//      旧亮度值不许把它们取成另一套色板。
//   ④ 美术槽位真的换了画法：主题位图直接贴图（不参与矢量替代 / 双色调）；
//      没配主题图的小控件 / 长条改画矢量；场景插画走双色调。
//   ⑤ 首页四个入口的文字在主题下**由 App 渲染**（主题图里没有字），
//      默认主题绝不叠字（字烧在位图里）。
// ============================================================

import 'dart:math' as math;

import 'package:dice_realm/repo/settings_repo.dart';
import 'package:dice_realm/theme.dart';
import 'package:dice_realm/ui/art.dart';
import 'package:dice_realm/ui/home_page.dart';
import 'package:dice_realm/ui/skin_decor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// 每个用例前后把全局门面复位成「默认主题 · 暗色」，避免顺序依赖。
void _resetPalette() => Palette.useBrightness(Brightness.dark);

double _lum(Color c) {
  double ch(double v) {
    final double s = v / 255;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch(c.r * 255) + 0.7152 * ch(c.g * 255) + 0.0722 * ch(c.b * 255);
}

double _contrast(Color fg, Color bg) {
  final double a = _lum(fg);
  final double b = _lum(bg);
  final double hi = a > b ? a : b;
  final double lo = a > b ? b : a;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  setUp(_resetPalette);
  tearDown(_resetPalette);

  group('主题枚举与色板', () {
    test('三套主题 = 4 套色板，id 稳定、未知值回退默认', () {
      expect(AppSkin.values.length, 3);
      expect(AppPalette.all.length, 4);
      expect(AppSkin.fromId('classic'), AppSkin.classic);
      expect(AppSkin.fromId('coc'), AppSkin.coc);
      expect(AppSkin.fromId('dnd'), AppSkin.dnd);
      // ★ 2.50.1 的墨纸 / 星穹已下线：老 settings.json 里的残留值必须
      //   回退默认主题，不许崩、也不许把用户丢到一个不存在的主题上。
      expect(AppSkin.fromId('ink'), AppSkin.classic);
      expect(AppSkin.fromId('astral'), AppSkin.classic);
      expect(AppSkin.fromId('nope'), AppSkin.classic);
      expect(AppSkin.fromId(null), AppSkin.classic);
      expect(AppSkin.fromId(42), AppSkin.classic);

      expect(AppSkin.classic.id, 'classic');
      expect(AppSkin.coc.id, 'coc');
      expect(AppSkin.dnd.id, 'dnd');
    });

    test('单版主题的固定亮度：克苏鲁恒暗、龙与地下城恒亮、默认跟随设置', () {
      expect(AppSkin.classic.fixedBrightness, isNull);
      expect(AppSkin.coc.fixedBrightness, Brightness.dark);
      expect(AppSkin.dnd.fixedBrightness, Brightness.light);
      // 每套主题都得有显示名与一句风味副标题（设置页直接用）。
      for (final AppSkin s in AppSkin.values) {
        expect(s.label, isNotEmpty);
        expect(s.tagline, isNotEmpty);
      }
    });

    test('ofSkin：默认主题按亮度取，单版主题忽略亮度', () {
      expect(AppPalette.ofSkin(AppSkin.classic, Brightness.dark), AppPalette.dark);
      expect(
          AppPalette.ofSkin(AppSkin.classic, Brightness.light), AppPalette.light);
      // 传反的亮度必须被忽略 —— 否则「设置里残留 light」会把克苏鲁取成亮色板。
      expect(AppPalette.ofSkin(AppSkin.coc, Brightness.light), AppPalette.coc);
      expect(AppPalette.ofSkin(AppSkin.coc, Brightness.dark), AppPalette.coc);
      expect(AppPalette.ofSkin(AppSkin.dnd, Brightness.dark), AppPalette.dnd);
      expect(AppPalette.ofSkin(AppSkin.dnd, Brightness.light), AppPalette.dnd);
      expect(AppPalette.coc.brightness, Brightness.dark);
      expect(AppPalette.dnd.brightness, Brightness.light);
      expect(AppPalette.coc.skin, AppSkin.coc);
      expect(AppPalette.dnd.skin, AppSkin.dnd);
    });

    test('SkinRuntime.use 把单版主题的亮度钉住', () {
      SkinRuntime.use(AppSkin.coc, Brightness.light);
      expect(SkinRuntime.brightness, Brightness.dark);
      expect(SkinRuntime.palette, AppPalette.coc);

      SkinRuntime.use(AppSkin.dnd, Brightness.dark);
      expect(SkinRuntime.brightness, Brightness.light);
      expect(SkinRuntime.palette, AppPalette.dnd);

      SkinRuntime.use(AppSkin.classic, Brightness.light);
      expect(SkinRuntime.brightness, Brightness.light);
      _resetPalette();
    });

    test('默认主题色值逐值不变（老用户零视觉差异）', () {
      expect(AppPalette.dark.bg, const Color(0xFF0B1119));
      expect(AppPalette.dark.surface, const Color(0xFF161F2E));
      expect(AppPalette.dark.text, const Color(0xFFE8EEF7));
      expect(AppPalette.light.surface, const Color(0xFFFFFCF5));
      expect(AppPalette.light.text, const Color(0xFF2C2240));
      expect(AppPalette.light.bg, const Color(0xFFF7F1E4));
      // 形状也逐值不变。
      expect(SkinShape.classic.radiusSm, 9);
      expect(SkinShape.classic.radiusMd, 14);
      expect(SkinShape.classic.radiusLg, 20);
      expect(SkinShape.classic.titleFontFamily, isNull);
    });

    test('形状：克苏鲁小圆角、龙与地下城中圆角、都用衬线标题', () {
      expect(SkinShape.of(AppSkin.coc).radiusSm, 4);
      expect(SkinShape.of(AppSkin.coc).radiusMd, 8);
      expect(SkinShape.of(AppSkin.dnd).radiusSm, 7);
      expect(SkinShape.of(AppSkin.dnd).radiusMd, 11);
      // 主题卡片形状必须和默认主题分得开（否则「换了主题看不出」）。
      expect(
        SkinShape.of(AppSkin.coc).radiusMd,
        lessThan(SkinShape.of(AppSkin.classic).radiusMd),
      );
      expect(
        SkinShape.of(AppSkin.dnd).radiusMd,
        lessThan(SkinShape.of(AppSkin.classic).radiusMd),
      );
      expect(
        SkinShape.of(AppSkin.coc).radiusMd,
        lessThan(SkinShape.of(AppSkin.dnd).radiusMd),
      );
      expect(SkinShape.of(AppSkin.coc).titleFontFamily, 'serif');
      expect(SkinShape.of(AppSkin.dnd).titleFontFamily, 'serif');
    });

    test('四套色板的正文 / 次要文字对比度都过 WCAG AA', () {
      for (final AppPalette p in AppPalette.all) {
        expect(
          _contrast(p.text, p.bg),
          greaterThanOrEqualTo(4.5),
          reason: '${p.skin}/${p.brightness} 正文对比度不足',
        );
        expect(
          _contrast(p.text, p.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${p.skin}/${p.brightness} 正文压卡片对比度不足',
        );
        expect(
          _contrast(p.textDim, p.surface),
          greaterThanOrEqualTo(4.0),
          reason: '${p.skin}/${p.brightness} 次要文字对比度不足',
        );
        // 强调色文字（goldStr）要求更宽松：≥3.0 即可读。
        expect(
          _contrast(p.goldStr, p.surface),
          greaterThanOrEqualTo(3.0),
          reason: '${p.skin}/${p.brightness} 强调色文字对比度不足',
        );
      }
    });
  });

  group('设置项持久化', () {
    test('uiSkin 默认 classic；写入后读回；下线旧值回退默认', () async {
      final MemorySettingsStorage storage = MemorySettingsStorage();
      final SettingsRepo repo = SettingsRepo(storage: storage);
      await repo.load();
      expect(repo.uiSkin, 'classic');

      repo.uiSkin = 'dnd';
      await repo.save();

      final SettingsRepo again = SettingsRepo(storage: storage);
      await again.load();
      expect(again.uiSkin, 'dnd');
      expect(AppSkin.fromId(again.uiSkin), AppSkin.dnd);

      // 2.50.1 的墨纸 / 星穹写进过 settings.json，升级后必须静默回退默认主题。
      again.uiSkin = 'ink';
      expect(AppSkin.fromId(again.uiSkin), AppSkin.classic);
      again.uiSkin = 'astral';
      expect(AppSkin.fromId(again.uiSkin), AppSkin.classic);
    });
  });

  group('设置页 · 四套主题入口', () {
    testWidgets('四个主题入口都在，默认主题的两个旧 key 保持可用', (tester) async {
      final SettingsRepo settings = await newMemorySettings();
      await pumpApp(tester, settings: settings);
      _resetPalette();

      await tester.tap(find.byKey(const Key('home_menu')));
      await tester.pumpAndSettle();
      await tapKey(tester, 'menu_settings');

      for (final String k in <String>[
        'settings_theme_dark',
        'settings_theme_light',
        'settings_skin_coc',
        'settings_skin_dnd',
      ]) {
        final Finder f = find.byKey(Key(k));
        await tester.scrollUntilVisible(f, 200,
            scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        expect(f, findsOneWidget, reason: '缺少主题入口 $k');
      }
      expect(find.text('外观 · 主题'), findsOneWidget);
      expect(find.textContaining('克苏鲁的呼唤'), findsWidgets);
      expect(find.textContaining('龙与地下城'), findsWidgets);
    });

    testWidgets('点「克苏鲁的呼唤」→ 主题与叶子节点真的换色、值落库', (tester) async {
      final SettingsRepo settings = await newMemorySettings();
      await pumpApp(tester, settings: settings);
      _resetPalette();

      await tester.tap(find.byKey(const Key('home_menu')));
      await tester.pumpAndSettle();
      await tapKey(tester, 'menu_settings');

      final Finder opt = find.byKey(const Key('settings_skin_coc'));
      await tester.scrollUntilVisible(opt, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(opt);
      await tester.pumpAndSettle();

      expect(settings.uiSkin, 'coc');
      // 单版主题把亮度也钉成暗色，写库的值必须与生效值一致。
      expect(settings.isDarkTheme, isTrue);

      final MaterialApp app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme!.scaffoldBackgroundColor, AppPalette.coc.bg);

      // 叶子节点也要跟着换（只存了设置值是不够的）。
      expect(Palette.gold, AppPalette.coc.gold);
      expect(Palette.text, AppPalette.coc.text);
      // 设置页里的小标题是一枚真实叶子 Text，颜色必须跟着主题走。
      final Text hint =
          tester.widget<Text>(find.text('克苏鲁的呼唤 · 黄铜 · 深渊雾（固定暗色）'));
      expect(hint.style!.color, AppPalette.coc.textDim);
    });

    testWidgets('点「龙与地下城」→ 固定亮色生效，能切回默认暗色', (tester) async {
      final SettingsRepo settings = await newMemorySettings();
      await pumpApp(tester, settings: settings);
      _resetPalette();

      await tester.tap(find.byKey(const Key('home_menu')));
      await tester.pumpAndSettle();
      await tapKey(tester, 'menu_settings');

      final Finder dnd = find.byKey(const Key('settings_skin_dnd'));
      await tester.scrollUntilVisible(dnd, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(dnd);
      await tester.pumpAndSettle();

      expect(settings.uiSkin, 'dnd');
      expect(settings.isDarkTheme, isFalse);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!
            .scaffoldBackgroundColor,
        AppPalette.dnd.bg,
      );

      // 切回默认主题（旧 key 仍要能用）。
      final Finder classic = find.byKey(const Key('settings_theme_dark'));
      await tester.scrollUntilVisible(classic, -200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(classic);
      await tester.pumpAndSettle();

      expect(settings.uiSkin, 'classic');
      expect(settings.isDarkTheme, isTrue);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!
            .scaffoldBackgroundColor,
        AppPalette.dark.bg,
      );
    });
  });

  group('美术槽位跟随主题', () {
    test('主题位图：克苏鲁 / 龙与地下城各取自己的图，默认主题逐值不变', () {
      _resetPalette();
      expect(Art.appBgFor(Brightness.dark), Art.appBg);
      expect(Art.appBgFor(Brightness.light), Art.appBgLight);
      expect(Art.cardFaceFor(Brightness.dark), Art.cardFace);
      expect(Art.banner(Art.bannerRoom, Art.bannerRoomLight, Brightness.dark),
          Art.bannerRoom);

      Palette.useSkin(AppSkin.coc, Brightness.dark);
      expect(Art.appBgFor(Brightness.dark), Art.cocBg);
      expect(Art.cardFaceFor(Brightness.dark), Art.cocCardFace);
      expect(Art.wizardHeaderFor(Brightness.dark), Art.cocWizardHeader);
      expect(Art.roomEntryHeaderFor(Brightness.dark), Art.cocRoomEntry);
      expect(Art.lobbyHeaderFor(Brightness.dark), Art.cocLobbyHeader);
      expect(Art.banner(Art.bannerRoom, Art.bannerRoomLight, Brightness.dark),
          Art.cocBannerRoom);
      expect(Art.banner(Art.bannerAi, Art.bannerAiLight, Brightness.light),
          Art.cocBannerAi);
      expect(Art.homeBannerCardsFor(Brightness.dark), Art.cocBannerCards);
      expect(Art.emptyCardsFor(Brightness.dark), Art.cocEmpty);
      // 横屏也用主题背景（主题只有 9:16 一版，靠 cover 裁切）。
      expect(Art.gameBgFor(Brightness.dark, landscape: true), Art.cocGameBg);

      Palette.useSkin(AppSkin.dnd, Brightness.light);
      expect(Art.appBgFor(Brightness.light), Art.dndBg);
      expect(Art.cardFaceFor(Brightness.light), Art.dndCardFace);
      expect(Art.banner(Art.bannerWizard, Art.bannerWizardLight, Brightness.light),
          Art.dndBannerWizard);
      expect(Art.sectionAdventureFor(Brightness.light), Art.dndSection);
      _resetPalette();
    });

    test('artDecoration：主题位图直接贴图；小控件/长条走矢量；场景走双色调', () {
      _resetPalette();
      expect(artDecoration(Art.appBgFor(Brightness.dark)), isNotNull);

      Palette.useSkin(AppSkin.coc, Brightness.dark);
      // 主题位图 = keep：直接贴图，不参与矢量替代。
      expect(artDecoration(Art.appBgFor(Brightness.dark)), isNotNull);
      expect(artDecoration(Art.bannerRoom), isNotNull);
      // 没有主题位图的小控件 / 需要拉伸的长条 → 交给矢量装饰。
      expect(artDecoration(Art.panelFrameFor(Brightness.dark)), isNull);
      expect(artDecoration(Art.sheetHeaderFor(Brightness.dark)), isNull);
      expect(artDecoration(Art.topbar), isNull);
      expect(artDecoration(Art.diceBar), isNull);
      // 场景插画：位图还在，但带双色调（图不重出，只按主题染色）。
      final DecorationImage? stage = artDecoration(Art.stageDefault);
      expect(stage, isNotNull);
      expect(stage!.colorFilter, isNotNull);
      // 规则选择页的规则卡保持原位图（用户明确要求这一处保留规则风格）。
      expect(artDecoration(Art.ruleCardFor('coc7', Brightness.dark)), isNotNull);
      _resetPalette();
      expect(artDecoration(Art.stageDefault)!.colorFilter, isNull);
    });

    test('frameLineColorFor：默认主题两个固定金值不变，主题皮肤用强调色', () {
      _resetPalette();
      expect(Art.frameLineColorFor(Brightness.dark), Art.panelLineDark);
      expect(Art.frameLineColorFor(Brightness.light), Art.panelLineLight);

      Palette.useSkin(AppSkin.coc, Brightness.dark);
      expect(Art.frameLineColorFor(Brightness.dark), AppPalette.coc.gold);

      Palette.useSkin(AppSkin.dnd, Brightness.light);
      expect(Art.frameLineColorFor(Brightness.light), AppPalette.dnd.gold);
      _resetPalette();
    });

    testWidgets('ArtImage：主题皮肤下长条与小件画矢量装饰，插画染色', (tester) async {
      _resetPalette();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                ArtImage(Art.sheetHeaderFor(Brightness.dark)),
                ArtImage(Art.stateErrorFor(Brightness.dark)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SkinDecorBox), findsNothing);
      expect(find.byType(ColorFiltered), findsNothing);

      Palette.useSkin(AppSkin.dnd, Brightness.light);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                ArtImage(Art.sheetHeaderFor(Brightness.light)),
                ArtImage(Art.stateErrorFor(Brightness.light)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SkinDecorBox), findsOneWidget);
      expect(find.byType(ColorFiltered), findsOneWidget);
      _resetPalette();
    });

    testWidgets('SkinDecorBox：两套主题在各种槽位尺寸下都能画、不抛异常', (tester) async {
      for (final AppSkin skin in <AppSkin>[AppSkin.coc, AppSkin.dnd]) {
        Palette.useSkin(
            skin, skin.fixedBrightness ?? Brightness.dark);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    // 正常长条、正方形、极小条、超窄条 —— 都要能画。
                    SkinDecorBox(path: 'x-long', height: 120),
                    SkinDecorBox(path: 'x-big', width: 300, height: 400),
                    SkinDecorBox(path: 'x-tiny', width: 60, height: 20),
                    SkinDecorBox(path: 'x-thin', width: 400, height: 6),
                    SkinDecorBox(path: 'x-zero', width: 0, height: 0),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(SkinDecorBox), findsNWidgets(5));
      }
      _resetPalette();
    });
  });

  group('首页四个入口的文字：主题下由 App 渲染，默认主题绝不叠字', () {
    const List<String> titles = <String>[
      '跑团房间',
      'AI 车卡',
      '一键出卡',
      '按流程车卡',
    ];

    Future<void> pumpHome(WidgetTester tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
        await wrapWithScopes(const MaterialApp(home: HomePage())),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('默认主题：四个字都不该有 Text（字烧在位图里，叠了会重影）',
        (tester) async {
      _resetPalette();
      await pumpHome(tester);
      for (final String t in titles) {
        expect(
          find.text(t),
          findsNothing,
          reason: '默认主题位图自带「$t」，不能再叠一层文字',
        );
      }
    });

    for (final AppSkin skin in <AppSkin>[AppSkin.coc, AppSkin.dnd]) {
      testWidgets('$skin 主题：四个字都由 App 渲染出来', (tester) async {
        Palette.useSkin(skin, skin.fixedBrightness ?? Brightness.dark);
        await pumpHome(tester);
        for (final String t in titles) {
          expect(
            find.text(t),
            findsWidgets,
            reason: '「$t」必须由 App 渲染（主题图里没有字）',
          );
        }
        _resetPalette();
      });
    }
  });
}
