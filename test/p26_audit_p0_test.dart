// ============================================================
// test/p26_audit_p0_test.dart — 2.51.8 审计 P0 回归
//
// 覆盖：
//   P0-01a 客户端 hello 的 role 不能提权（kp → player）、host 座位不得进花名册
//   P0-01b GET /state?seat=host / 花名册外座位必须 403
//   P0-02  adoptSave 之后回退到存档点之前必须拒绝（不得清空整局）
//   P0-03  角色卡坏档必须改名留档并抛错，不能被当成空库
// ============================================================

import 'dart:convert' show jsonDecode, utf8;
import 'dart:io' show Directory, File, HttpClient;

import 'package:dice_realm/domain/js_compat.dart' show asList, asMap, jsStr;
import 'package:dice_realm/domain/room_model_rollback.dart';
import 'package:dice_realm/domain/room_model_save.dart';
import 'package:dice_realm/net/lan_server.dart';
import 'package:dice_realm/repo/character_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/room_ui_harness.dart';

Future<(int, Map<String, Object?>)> _get(int port, String path) async {
  final HttpClient c = HttpClient();
  try {
    final req = await c.getUrl(Uri.parse('http://127.0.0.1:$port$path'));
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);
    return (
      res.statusCode,
      decoded is Map ? Map<String, Object?>.from(decoded) : <String, Object?>{},
    );
  } finally {
    c.close(force: true);
  }
}

void main() {
  group('审计 P0-01 role 提权', () {
    test('hello 自称 kp 只能落成 player', () {
      final f = RoomUiFixture()..bootSync();
      final r = f.host.attachPeer(<String, Object?>{
        'seat': 'p9',
        'role': 'kp',
        'nickname': '伪 KP',
        'at': 1,
      });
      expect(r.rejected, isFalse);
      final mem = f.host.roster.get('p9');
      expect(mem, isNotNull);
      expect(jsStr(mem!['role']), 'player', reason: '客户端 role 不得提权');
    });

    test('host 座位不允许 attach', () {
      final f = RoomUiFixture()..bootSync();
      final r = f.host.attachPeer(<String, Object?>{'seat': 'host', 'role': 'kp'});
      expect(r.rejected, isTrue);
      expect(f.host.roster.get('host'), isNull);
    });

    test('旁观者身份仍保留（合法角色不被误降级）', () {
      final f = RoomUiFixture()..bootSync();
      final r = f.host.attachPeer(<String, Object?>{
        'seat': 'sp9',
        'role': 'spectator',
        'at': 1,
      });
      expect(r.rejected, isFalse);
      expect(jsStr(f.host.roster.get('sp9')!['role']), 'spectator');
    });
  });

  group('审计 P0-01b /state 无鉴权', () {
    test('seat=host 与花名册外座位 403，正常玩家座位仍 200', () async {
      final f = RoomUiFixture()..bootSync(inGame: true);
      final LanServer server = LanServer(host: f.host, port: 0);
      addTearDown(() async => server.stop());
      await server.start();

      final (int hostStatus, Map<String, Object?> hostBody) =
          await _get(server.boundPort, '/state?seat=host');
      expect(hostStatus, 403, reason: 'KP 全量视图绝不能走无鉴权 HTTP');
      expect(hostBody['error'], 'FORBIDDEN_SEAT');

      final (int ghostStatus, _) =
          await _get(server.boundPort, '/state?seat=ghost');
      expect(ghostStatus, 403);

      final (int p1Status, Map<String, Object?> p1Body) =
          await _get(server.boundPort, '/state?seat=p1');
      expect(p1Status, 200);
      expect(p1Body['k'], 'sync');
    });
  });

  group('审计 P0-02 adoptSave 后回退', () {
    test('回退到存档点之前不改变状态、不丢存档', () {
      final f = RoomUiFixture()..bootSync(inGame: true);
      final save = f.host.save();
      final int saveSeq = save['seq']! as int;
      expect(saveSeq, greaterThan(0), reason: '夹具应已产生事件，才有可回退点');
      final String code = jsStr(asMap(save['meta'])['code']);

      f.host.adoptSave(save);
      final before = f.host.log.seq;
      final r = f.host.rollback(1);

      expect(r.dropped, 0, reason: '存档之前的日志不存在，不允许撤销');
      expect(f.host.log.seq, before);
      expect(jsStr(asMap(f.host.state['meta'])['code']), code,
          reason: '绝不能变成空房');
      expect(asList(f.host.state['members']), isNotEmpty);
    });

    test('存档之后新增事件仍可正常回退到存档点', () {
      final f = RoomUiFixture()..bootSync(inGame: true);
      final save = f.host.save();
      f.host.adoptSave(save);
      final int base = f.host.log.seq;
      // 存档后产生一条新事件
      f.kpSession.hostAction('scene.mode', <String, Object?>{'mode': 'combat'});
      final int after = f.host.log.seq;
      expect(after, greaterThan(base));

      final r = f.host.rollback(after);
      expect(r.dropped, greaterThan(0));
      expect(f.host.log.seq, base, reason: '应回到存档点');
    });
  });

  group('审计 P0-03 角色卡坏档', () {
    test('坏 JSON 会被改名留档，而不是当成空库后覆盖', () async {
      final dir = Directory.systemTemp.createTempSync('p26_char_corrupt_');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final file = File('${dir.path}/characters.json')
        ..writeAsStringSync('{"format":"dice-realm.characters","cards":{oops');

      final storage = JsonFileStorage(directory: dir);
      await expectLater(storage.load(), throwsA(isA<FormatException>()));

      expect(file.existsSync(), isFalse, reason: '坏档必须移走，后续保存不能覆盖它');
      final backups = dir
          .listSync()
          .whereType<File>()
          .where((x) => x.path.contains('.corrupt-'))
          .toList();
      expect(backups, hasLength(1));
      expect(backups.single.readAsStringSync(), contains('oops'),
          reason: '原始字节必须完整保留');
    });

    test('顶层不是对象的 JSON 同样留档', () async {
      final dir = Directory.systemTemp.createTempSync('p26_char_corrupt2_');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final file = File('${dir.path}/characters.json')..writeAsStringSync('[1,2,3]');
      final storage = JsonFileStorage(directory: dir);
      await expectLater(storage.load(), throwsA(isA<FormatException>()));
      expect(file.existsSync(), isFalse);
    });
  });
}
