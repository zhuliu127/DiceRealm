import 'dart:convert';
import 'dart:typed_data';

import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/room_model.dart';
import 'package:dice_realm/domain/room_model_prep.dart';
import 'package:dice_realm/domain/room_prep.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/domain/dnd5e/room/sheet_codec.dart';
import 'package:dice_realm/domain/dnd5e/room/hit_points.dart';
import 'package:dice_realm/domain/dnd5e/room/commands.dart';
import 'package:dice_realm/repo/avatar_store.dart';
import 'package:dice_realm/repo/avatar_thumb.dart';
import 'package:dice_realm/repo/room_save_store.dart';
import 'package:dice_realm/repo/prep_pack_reader.dart';
import 'package:dice_realm/ui/room/dnd5e/table.dart';
import 'package:dice_realm/ui/room/room_boot.dart';
import 'package:dice_realm/ui/room/room_scope.dart';
import 'package:dice_realm/ui/room/room_prep_source.dart';
import 'package:dice_realm/ui/widgets/avatar_cropper.dart';
import 'package:dice_realm/ui/widgets/avatar_picker.dart';
import 'package:dice_realm/ui/create/dnd5e/step_dnd5e_basics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'room_prep_import_test.dart' show png, zipped, jsonBytes;
import 'dnd_room_stage_test.dart'
    show card, approve, send, table, binding, state;

Map<String, Object?> doc({bool image = false}) => {
  'format': 'wudeng.prep',
  'version': 1,
  'system': 'dnd5e',
  'id': 'tower',
  'title': '回声塔',
  'edition': 'tower-1',
  'items': [
    {
      'id': 'fight',
      'type': 'combat',
      'name': '断桥交锋',
      'desc': '传来铁链声',
      'sceneIds': ['gate'],
      'actorIds': ['h', 'p', 'absent'],
      'secret': '幕后黑手',
    },
    {'id': 'gate', 'type': 'scene', 'name': '东门', 'privateOnly': true},
    {
      'id': 'g',
      'type': 'npc',
      'name': '向导',
      'hp': 0,
      'maxHP': 8,
      'secret': '不应进入主持档',
    },
    {'id': 'p', 'type': 'player', 'name': '外部玩家'},
    {'id': 'secret', 'type': 'keeper', 'name': '机密资料'},
    {
      'id': 'h',
      'type': 'monster',
      'name': '石像鬼',
      'hp': 7,
      'maxHP': 13,
      'tempHP': 2,
      'dex': 9,
      'str': 16,
      'speed': 25,
      'sceneIds': ['gate'],
      'ac': 17,
      'armor': 90,
      'checks': {'敏捷豁免': 3},
      'resist5': '毒素；寒冷',
      'immune5': '火焰',
      'weak5': '雷鸣',
      'immuneCond5': '中毒',
      'attack5': '爪击|+4|1d6 + 2|挥砍|近战\n石子｜3｜1d4｜钝击｜远程\n喷吐|5|特殊|酸蚀',
    },
  ],
  if (image)
    'images': [
      {
        'id': 'm',
        'mime': 'image/png',
        'name': '东门平面图',
        'links': ['gate'],
      },
    ],
};

Future<RoomPrepDraft> draft({bool image = false}) async {
  final data = image
      ? zipped(doc(image: true), {'media/m': await png(60, 40)})
      : jsonBytes(doc());
  return prepareRoomPrep(decodePrepPack(data, system: 'dnd5e'));
}

void attach(RoomHost h) {
  for (final s in ['a', 'b', 'watch']) {
    h.attachPeer({
      'seat': s,
      'cid': 'device-$s',
      'nickname': '勇者$s',
      'role': s == 'watch' ? 'spectator' : 'player',
    });
  }
}

Unit action(
  RoomHost h,
  String mode,
  List<Unit> units, {
  List<String> ids = const [],
}) => {
  'move': 'prep',
  'mode': mode,
  'revision': state(h)['revision'],
  'units': units,
  'shared': true,
  'ids': ids,
};

class _Pick implements AvatarPickerPort {
  @override
  Future<Uint8List?> pickImageBytes({
    String? title,
    int maxBytes = 4000,
  }) async => Uint8List(4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('D&D 先于单位的遭遇、真实 PNG 关联、跨格式去重、主持档恢复和隔离', () async {
    final h = table();
    attach(h);
    final a = await draft();
    final b = await draft(image: true);
    expect(() => h.importPrep('b', a), throwsFormatException);
    expect(h.importPrep('host', a), (
      npcs: 1,
      monsters: 1,
      images: 0,
      encounters: 1,
      duplicates: 0,
    ));
    expect(h.importPrep('host', b), (
      npcs: 0,
      monsters: 0,
      images: 1,
      encounters: 0,
      duplicates: 3,
    ));
    expect(h.importPrep('host', b).duplicates, 4);
    final event = b.encounters.single;
    expect(event.actorIds, [b.units.last.id]);
    expect(event.unresolved, 1);
    expect(event.scenes, ['东门']);
    expect(b.assets.single.links, event.sceneIds);
    expect(h.localAssets.single['revealed'], false);
    expect(h.localActors.first['hp'], 0);
    final saved = h.savePayload();
    for (final word in ['外部玩家', '机密资料', '幕后黑手', '不应进入主持档']) {
      expect(saved, isNot(contains(word)));
    }
    final restored = restoreHost(saved)!;
    expect(restored.localEncounters, h.localEncounters);
    expect(restored.localAssets, h.localAssets);
    expect(restored.localActors, h.localActors);
    for (final s in ['a', 'watch']) {
      final text = jsonEncode(h.syncFor(s).toJson());
      for (final word in [
        '断桥交锋',
        '石像鬼',
        '回声塔',
        '东门平面图',
        'data:image',
        '传来铁链声',
      ]) {
        expect(text, isNot(contains(word)));
      }
    }
  });
  test('候场按模板部署，部分越界整批拒绝，已关闭房间不可操作', () async {
    final h = table();
    attach(h);
    final d = await draft();
    h.importPrep('host', d);
    final pick = {'id': d.units.last.id, 'count': 1};
    void deploy(String seat, List<Unit> units) =>
        send(h, seat, 'dnd.combat', action(h, 'reserve', units));
    deploy('a', [pick]);
    deploy('watch', [pick]);
    deploy('host', [
      pick,
      {'id': 'unknown', 'count': 1},
    ]);
    deploy('host', [
      pick,
      {'id': d.units.first.id, 'count': 30},
    ]);
    deploy('host', [
      {...pick, 'hp': 99, 'maxHp': 3},
    ]);
    expect(asMap(state(h)['actors']), isEmpty);
    deploy('host', [
      {...pick, 'initiative': 0, 'hp': 12, 'ac': 20},
    ]);
    final actor = asMap(asMap(state(h)['actors']).values.single);
    expect(actor['hp'], 12);
    expect(asMap(actor['stats'])['initiative'], 0);
    expect(asMap(actor['stats'])['ac'], 20);
    expect(h.localActors.last['hp'], 7);
    expect(state(h)['encounter'], isNull);
    state(h)['phase'] = 'closed';
    expect(() => h.importPrep('host', d), throwsFormatException);
  });
  test('复数部署、房间 PC 先攻、增援不切换回合、重放幂等与隐蔽性', () async {
    final h = table();
    attach(h);
    approve(h, 'a');
    send(h, 'host', 'dnd.start');
    final d = await draft();
    h.importPrep('host', d);
    final id = d.units.last.id;
    final pick = {'id': id, 'count': 2};
    final pc = binding(h, 'a')['actorId'] as String;
    final args = action(h, 'start', [pick], ids: [pc]);
    final cmd = dndCommand(h.state, 'host', 'dnd.combat', args);
    final plans = h.intent('host', {'op': 'act', 'p': cmd});
    final seq = h.log.seq;
    h.intent('host', {'op': 'act', 'p': cmd});
    expect(h.log.seq, seq);
    final npcs = asMap(state(h)['actors']).values
        .map(asMap)
        .where((a) => a['npc'] == true)
        .toList();
    expect(npcs.map((a) => a['name']), ['石像鬼', '石像鬼 2']);
    final monster = npcs.first;
    expect(monster['initiative'], npcs.last['initiative']);
    expect(asMap(monster['stats'])['initiative'], -1);
    expect(asMap(monster['stats'])['ac'], 17);
    expect(monster['hp'], 7);
    expect(monster['tempHp'], 2);
    expect(monster['resist'], '毒素、寒冷');
    expect(monster['immune'], '火焰');
    expect(monster['vulnerable'], '雷鸣');
    expect(monster['saves'], contains('敏捷+3'));
    expect(monster['note'], contains('喷吐'));
    expect(attackOptions(monster).first['dice'], '1d6+2');
    expect(attackOptions(monster).last['ranged'], true);
    final enc = asMap(state(h)['encounter']);
    expect(asList(enc['order']), hasLength(3));
    for (final s in ['b', 'watch']) {
      expect(jsonEncode(h.syncFor(s).toJson()), isNot(contains('石像鬼')));
    }
    expect(plans, isNotEmpty);
    send(
      h,
      'host',
      'dnd.combat',
      action(h, 'join', [
        {...pick, 'hidden': false},
      ]),
    );
    final joined = asMap(state(h)['encounter']);
    expect(joined['active'], enc['active']);
    expect(joined['turn'], enc['turn']);
    expect(asList(joined['order']), hasLength(5));
    final pl = jsonEncode(h.syncFor('b').toJson());
    expect(pl, contains('石像鬼 3'));
    expect(pl, isNot(contains('石像鬼 2')));
    expect(pl, isNot(contains('喷吐')));
    expect(pl, isNot(contains('断桥交锋')));
    send(h, 'host', 'dnd.combat', args);
    expect(asMap(state(h)['actors']), hasLength(5));
    final resume = restoreHost(h.savePayload())!;
    expect(asMap(state(resume)['encounter']), joined);
    expect(resume.localEncounters.single['name'], '断桥交锋');
  });
  test('裁切后绑卡缩略图仅审卡通过才公开，解绑换卡不残留', () async {
    final h = table();
    attach(h);
    final src = await png(200, 130);
    final crop =
        AvatarCropController(
            viewportSide: 120,
            imageWidth: 200,
            imageHeight: 130,
          )
          ..zoomBy(2)
          ..panBy(const Offset(20, 0));
    final data = await cropSquareToPng(src, crop);
    final uri = await encodeAvatarThumb(data!);
    expect(dndThumbnail(uri), uri);
    expect(uri, isNotEmpty);
    expect(
      dndThumbnail('data:image/png;base64,${base64Encode(data)}'),
      isEmpty,
    );
    expect(dndThumbnail('avatars/private.png'), isEmpty);
    expect(dndThumbnail('data:image/png;base64,not-an-image'), isEmpty);
    final actorCard = card('abc')..['avatar'] = uri;
    send(h, 'a', 'dnd.bind', {'card': actorCard});
    String view(String seat) => jsonEncode(h.syncFor(seat).toJson());
    expect(view('a'), contains(uri));
    expect(view('b'), isNot(contains(uri)));
    expect(view('watch'), isNot(contains(uri)));
    send(h, 'host', 'dnd.review', {
      'seat': 'a',
      'submission': binding(h, 'a')['submission'],
      'approve': true,
      'ackIssues': true,
    });
    expect(view('watch'), contains(uri));
    expect(view('b'), contains(uri));
    send(h, 'a', 'dnd.bind', {'card': card('next')});
    expect(view('b'), isNot(contains(uri)));
    expect(view('a'), isNot(contains(uri)));
  });
  testWidgets('D&D 新卡首屏选图、替换和取消圆形裁切', (t) async {
    final c = generateOneDnd5e(
      forcedRaceId: 'human',
      forcedClassId: 'rogue',
      level: 5,
      rng: () => 0.4,
    );
    final pick = avatarPicker, crop = avatarCropper, save = avatarImageImporter;
    addTearDown(() {
      avatarPicker = pick;
      avatarCropper = crop;
      avatarImageImporter = save;
    });
    avatarPicker = _Pick();
    avatarCropper = (_, bytes) async => bytes;
    avatarImageImporter = (bytes, id) async => 'avatars/${id}_new.png';
    await pumpApp(
      t,
      home: Scaffold(
        body: StepDnd5eBasics(draft: c, onChanged: () {}),
      ),
    );
    final button = find.byKey(const Key('dnd_avatar_pick'));
    expect(button.hitTestable(), findsOneWidget);
    await t.tap(button);
    await t.pumpAndSettle();
    final path = c.raw['avatar'];
    expect(path, endsWith('_new.png'));
    expect(dndCardPayload(c).containsKey('avatar'), false);
    avatarCropper = (_, bytes) async => null;
    await t.tap(button);
    await t.pumpAndSettle();
    expect(c.raw['avatar'], path);
    await t.tap(find.byKey(const Key('dnd_avatar_clear')));
    await t.pumpAndSettle();
    expect(c.raw['avatar'], '');
  });
  testWidgets('窄屏 DM 预览并部署，玩家不显示入口', (t) async {
    final boot = await bootLocalRoom(
      code: 'ABCDEF',
      name: '测试',
      nickname: 'DM',
      rules: 'dnd5e',
      practice: true,
      saveStore: InMemoryRoomSaveStore(),
    );
    addTearDown(boot.dispose);
    preparePractice(boot.session);
    approve(boot.host, 'a');
    send(boot.host, 'host', 'dnd.start');
    await boot.controller.importPrep(await draft());
    await pumpApp(
      t,
      home: Scaffold(
        body: RoomScope(
          session: boot.session,
          local: boot.local,
          controller: boot.controller,
          child: const DndTable(),
        ),
      ),
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(340, 690);
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    final entry = find.byKey(const Key('dnd.prep'));
    await tap(find.byKey(const Key('view.a')));
    expect(entry, findsNothing);
    await tap(find.byKey(const Key('view.host')));
    await tap(entry);
    expect(find.text('断桥交锋'), findsOneWidget);
    await tap(find.text('部署遭遇'));
    await tap(find.byTooltip('增加数量').first);
    await tap(find.byKey(const Key('prep.battle')));
    expect(asList(asMap(state(boot.host)['encounter'])['order']), hasLength(3));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
