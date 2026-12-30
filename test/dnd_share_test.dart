import 'dart:convert';
import 'dart:io';

import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/net/share_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('裸 IP 共用 /coc，保留自定义服务前缀，拒绝误填查询串或口令', () {
    expect(
      normalizeShareBase('203.0.113.10/coc/'),
      'http://203.0.113.10/coc',
    );
    expect(normalizeShareBase('203.0.113.10'), 'http://203.0.113.10/coc');
    expect(
      normalizeShareBase('https://example.org/game///'),
      'https://example.org/game',
    );
    expect(looksValidShareBase('https://name:pass@example.org/coc'), false);
    expect(looksValidShareBase('https://example.org/coc?x=1'), false);
  });
  test('D&D 分享法术、装备、全部六维与豁免，过滤本机标志和笔记，保留零 HP', () async {
    final c = generateOneDnd5e(
      forcedRaceId: 'human',
      forcedClassId: 'wizard',
      level: 5,
      rng: () => .4,
    );
    c.raw['characterName'] = '临时测试 <i>角色</i>';
    c.raw.addAll({
      'avatar': 'PRIVATE_AVATAR',
      'notes': 'PRIVATE_NOTE',
      'delToken': 'PRIVATE_TOKEN',
      '_dndLoot': {'PRIVATE_ROOM': 1},
    });
    asMap(c.raw['dnd5e']).addAll({
      'spells': ['fireball'],
      'spellbook': ['fireball', 'shield'],
      'secret': 'PRIVATE_SECRET',
    });
    c.raw['armors'] = [
      {'name': '皮甲', 'baseAc': 11, 'note': 'PRIVATE_ARMOR'},
    ];
    c.status.addAll({'currentHP': 0, '_private': 'PRIVATE_HP'});
    c.background['backstory'] = '测试传记';
    final before = jsonEncode(c.raw);
    final body = buildSharePayload(c, sharedAt: 42);
    expect(jsonEncode(c.raw), before);
    expect(jsonEncode(body), isNot(contains('PRIVATE_')));
    final data = asMap(body['data']), details = asMap(data['dnd5e']);
    expect(data['ruleSystemId'], 'dnd5e');
    expect(asMap(data['status'])['currentHP'], 0);
    expect(asMap(data['attributes']), hasLength(6));
    expect(asMap(asMap(data['derivedStats'])['savingThrows']), hasLength(6));
    expect(asList(data['skills']), hasLength(18));
    expect(asMap(asList(data['armors']).first)['name'], '皮甲');
    expect(
      asList(details['spells']).map(asMap).where((e) => e['name'] == '火球术'),
      hasLength(1),
    );
    expect(asList(details['features']), isNotEmpty);
    expect(data.containsKey('mythos'), isFalse);
    expect(asMap(data['background'])['backstory'], '测试传记');
    expect(jsonEncode(data['items']), contains('火球术'));
    expect(utf8.encode(jsonEncode(body)).length, lessThan(512 * 1024));
    final path = Platform.environment['DICE_SHARE_FIXTURE'];
    if (path != null) {
      await File(path).writeAsString(jsonEncode(data));
    }
  });
}
