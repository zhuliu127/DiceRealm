// ============================================================
// p22_apk_verify_test.dart — 「检查更新」下载包的完整性自检 + 规则卡跟随主题
//
// 背景（2.51.1）：v2.51.0 的 Release 资产因为上传方式（multipart 包裹）
// 多出 229 字节，用户下载后调起安装器只看到「解析包时出现问题」。
// 这里锁两件事：
//   1. 头/尾魔数判定是纯函数，能识别「不是 zip」「缺 EOCD」两种坏包；
//   2. 规则选择页的三张卡面在四套主题下各取各的图，不许回落到默认图。
// ============================================================

import 'package:dice_realm/net/app_update_client.dart';
import 'package:dice_realm/theme.dart';
import 'package:dice_realm/ui/art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('APK 完整性自检', () {
    test('正常的 zip/APK 头被认出来', () {
      expect(
        HttpAppUpdateClient.looksLikeApkHead(
          <int>[0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0x00, 0x00],
        ),
        isTrue,
      );
    });

    test('不是 zip 的内容一律判坏', () {
      // multipart 包裹后的开头
      expect(
        HttpAppUpdateClient.looksLikeApkHead(
          <int>[0x2D, 0x2D, 0x2D, 0x2D, 0x64, 0x69, 0x63, 0x65],
        ),
        isFalse,
      );
      expect(HttpAppUpdateClient.looksLikeApkHead(<int>[0x50, 0x4B]), isFalse);
      expect(HttpAppUpdateClient.looksLikeApkHead(<int>[]), isFalse);
    });

    test('尾段能找到 EOCD（PK\\x05\\x06）', () {
      final List<int> tail = <int>[...List<int>.filled(100, 0), 0x50, 0x4B, 0x05,
        0x06, 0, 0, 0, 0];
      expect(HttpAppUpdateClient.looksLikeApkEnd(tail), isTrue);
    });

    test('被截断的包（没有目录尾）判坏', () {
      expect(
        HttpAppUpdateClient.looksLikeApkEnd(<int>[...List<int>.filled(500, 7)]),
        isFalse,
      );
      expect(HttpAppUpdateClient.looksLikeApkEnd(<int>[]), isFalse);
    });
  });

  group('规则选择页的三张卡面跟随主题', () {
    test('默认主题：暗/亮各用原图', () {
      Palette.useSkin(AppSkin.classic, Brightness.dark);
      expect(Art.ruleCardFor('coc7', Brightness.dark), Art.ruleCardCoc7);
      expect(Art.ruleCardFor('coc7', Brightness.light), Art.ruleCardCoc7Light);
      expect(Art.ruleCardFor('dnd5e', Brightness.dark), Art.ruleCardDnd5e);
      expect(Art.ruleCardFor('custom', Brightness.light), Art.ruleCardCustomLight);
    });

    test('克苏鲁主题：三张卡都取主题版（且亮度被钉死）', () {
      Palette.useSkin(AppSkin.coc, Brightness.dark);
      expect(Art.ruleCardFor('coc7', Brightness.dark), Art.cocRuleCardCoc7);
      expect(Art.ruleCardFor('coc7', Brightness.light), Art.cocRuleCardCoc7);
      expect(Art.ruleCardFor('dnd5e', Brightness.dark), Art.cocRuleCardDnd5e);
      expect(Art.ruleCardFor('custom', Brightness.dark), Art.cocRuleCardCustom);
    });

    test('龙与地下城主题：三张卡都取主题版', () {
      Palette.useSkin(AppSkin.dnd, Brightness.light);
      expect(Art.ruleCardFor('coc7', Brightness.light), Art.dndRuleCardCoc7);
      expect(Art.ruleCardFor('dnd5e', Brightness.light), Art.dndRuleCardDnd5e);
      expect(Art.ruleCardFor('custom', Brightness.light), Art.dndRuleCardCustom);
    });

    test('未登记的规则 id 回退到通用卡面，不空屏', () {
      Palette.useSkin(AppSkin.coc, Brightness.dark);
      expect(Art.ruleCardFor('nope', Brightness.dark), Art.cardFaceFor(Brightness.dark));
    });
  });
}
