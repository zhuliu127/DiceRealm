import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/room_model.dart';
import 'package:dice_realm/domain/room_rule_module.dart';
import 'package:dice_realm/domain/js_compat.dart';
import 'package:dice_realm/domain/dnd5e/room/magic.dart';
import 'package:dice_realm/domain/dnd5e/room/commands.dart';
import 'package:dice_realm/domain/dnd5e/room/hit_points.dart';
import 'package:dice_realm/domain/dnd5e/room/roster_sync.dart';
import 'package:dice_realm/domain/dnd5e/room/sheet_codec.dart';
import 'package:dice_realm/domain/dnd5e/dnd5e_gen.dart';
import 'package:dice_realm/repo/character_repo.dart';

import 'dnd_room_stage_test.dart' show state, approve, binding, send;

class _Storage extends MemoryStorage {
  bool fail = false;
  @override
  Future<void> save(Map<String, Unit> cards) async {
    if (fail) throw Exception('write failed');
    return super.save(cards);
  }
}

void main() {
  late RoomHost h;
  late String a, b, c;
  Unit unit(String id) => asMap(asMap(state(h)['actors'])[id]);
  Unit pending() => asMap(state(h)['combatPending']);
  Unit spell() => asMap(state(h)['spell']);
  Unit view(String s) => asMap(h.syncFor(s).state['dnd']);
  Unit args(String move, Unit values) => {
    'revision': state(h)['revision'],
    'move': move,
    'pendingId': pending()['id'],
    'spellId': spell()['id'],
    ...values,
  };
  void run(
    String move,
    Unit values, {
    String seat = 'host',
    bool ok = true,
    bool combat = false,
  }) {
    final rev = jsNum(state(h)['revision']);
    send(h, seat, combat ? 'dnd.combat' : 'dnd.adventure', args(move, values));
    expect(
      state(h)['revision'],
      rev + (ok ? 1 : 0),
      reason: '$move $seat $values',
    );
  }

  void start() => run('start', {
    'ids': [a, b, c],
    'initiative': {a: 20, b: 15, c: 10},
  }, combat: true);
  Unit cast(String id, String target, {String pool = 'spell.1'}) => {
    'actor': a,
    'spell': id,
    'targets': [target],
    'pool': pool,
  };
  setUp(() {
    h = RoomHost(
      RoomHostOptions(
        meta: RoomModule.create('dnd5e', {
          'code': 'ABCDEF',
          'allowSpectate': true,
          'maxPlayers': 6,
        }),
        rng: () => .5,
      ),
    );
    for (final s in ['a', 'b', 'c', 'watch']) {
      h.attachPeer({
        'seat': s,
        'nickname': '玩家$s',
        'cid': 'dev$s',
        'role': s == 'watch' ? 'spectator' : 'player',
      });
      if (s != 'watch') approve(h, s);
    }
    send(h, 'host', 'dnd.start');
    String id(String s) => jsStr(binding(h, s)['actorId']);
    a = id('a');
    b = id('b');
    c = id('c');
    for (final id in [a, b, c]) {
      final u = unit(id);
      u.addAll({
        'lifeState': 'active',
        'hp': 60,
        'maxHp': 80,
        'limit': 4,
        'weapons': [
          {'name': '匕首', 'damage': '1d4 穿刺', 'attackBonus': 6, 'finesse': true},
        ],
      });
      asMap(u['stats']).addAll({
        'ac': 13,
        'spellSaveDC': 15,
        'spellAttackBonus': 6,
        'proficiencyBonus': 3,
        'savingThrows': {'dex': 0, 'con': 0},
      });
      buildOf(u).addAll({
        'classId': 'sorcerer',
        'cantrips': ['fire_bolt'],
        'spells': [
          'shield',
          'fireball',
          'healing_word',
          'cure_wounds',
          'bless',
        ],
      });
      asMap(u['pools']).addAll({
        'spell.1': {'remaining': 4, 'max': 4},
        'spell.3': {'remaining': 2, 'max': 2},
      });
    }
  });
  test('A07 护盾术在扣血前处理，重复命令不再消耗，回合开始到期', () {
    start();
    run('attack', {'actor': a, 'target': b, 'weapon': 0}, combat: true);
    expect(asMap(pending()['roll'])['total'], 17);
    expect(asMap(view('b')['combatPending'])['shieldWindow'], true);
    expect(asMap(view('c')['combatPending'])['shieldWindow'], null);
    run('apply', {}, combat: true, ok: false);
    final cmd = dndCommand(
      h.syncFor('b').state,
      'b',
      'dnd.adventure',
      args('shield', {'actor': b, 'pool': 'spell.1'}),
    );
    for (int i = 0; i < 2; i++) {
      h.intent('b', {'op': 'act', 'p': cmd});
    }
    expect(pending(), isEmpty);
    expect(unit(b)['hp'], 60);
    expect(unit(b)['shield'], true);
    expect(unit(b)['reaction'], false);
    expect(left(unit(b), 'spell.1'), 3);
    run('next', {'actor': a}, combat: true);
    expect(unit(b)['shield'], null);
  });
  test('A09 A14 火球术共享 29 点，代答去重，主持档保留骰面与待答者', () {
    run('cast', {
      ...cast('fireball', b, pool: 'spell.3'),
      'targets': [a, b, c],
    }, seat: 'a');
    expect(asList(asMap(spell()['roll'])['rolls']), hasLength(8));
    asMap(spell()['roll'])['raw'] = 29;
    run('save', {'actor': a, 'manual': 2});
    run('save', {'actor': b, 'manual': 17});
    run('save', {'actor': b}, seat: 'b', ok: false);
    expect(asList(asMap(view('c')['spell'])['targets']), [c]);
    expect(asMap(view('watch')['spell']), {'waiting': true});
    expect(asMap(view('a')['spell'])['dc'], isNull);
    final prev = jsonEncode(spell());
    h = restoreHost(h.save())!;
    expect(jsonEncode(spell()), prev);
    run('settle', {}, ok: false);
    run('save', {'actor': c, 'manual': 20});
    run('settle', {
      'overrides': {
        c: {'resist': true},
      },
    });
    expect(
      [
        for (final id in [a, b, c]) unit(id)['hp'],
      ],
      [31, 46, 53],
    );
    expect(left(unit(a), 'spell.3'), 1);
    run('settle', {}, ok: false);
  });
  test('A10 受伤逐来源豁免，临时 HP 不降低 DC，失败解除关联', () {
    unit(a)['tempHp'] = 30;
    run('cast', cast('bless', b), seat: 'a');
    expect(
      asMap(asMap(asMap(view('a')['actors'])[a])['focus'])['targets'],
      null,
    );
    for (final amount in [9, 25]) {
      run('harm', {
        'target': a,
        'amount': amount,
        'damageType': '火焰',
        'reason': '陷阱',
      }, combat: true);
      run('apply', {}, combat: true);
      expect(asMap(state(h)['focusChecks'])[a], amount == 9 ? 10 : 12);
      run('focusSave', {'actor': a, 'manual': 11});
      expect(
        blessing(asMap(state(h)['actors']), unit(b), () => 0),
        amount == 9 ? 1 : 0,
      );
    }
    expect(unit(a)['hp'], 56);
  });
  test('A12 生命骰、短休、长休与契约位', () {
    asMap(asMap(unit(a)['pools'])['hitDice'])['remaining'] = 1;
    asMap(unit(a)['pools'])['pact.3'] = {'max': 2, 'remaining': 0};
    spend(unit(a), 'spell.1');
    run('startRest', {
      'ids': [a],
      'confirmed': true,
      'long': false,
    });
    run('finishRest', {});
    expect(left(unit(a), 'pact.3'), 2);
    expect(left(unit(a), 'spell.1'), 3);
    run('startRest', {
      'ids': [a],
      'confirmed': true,
      'long': true,
    });
    run('finishRest', {});
    expect(left(unit(a), 'hitDice'), 3);
    expect(unit(a)['hp'], 80);
    unit(a)['hp'] = 15;
    run('startRest', {
      'ids': [a],
      'confirmed': true,
      'long': false,
    });
    run('die', {'actor': a}, seat: 'a');
    expect(left(unit(a), 'hitDice'), 2);
    expect(jsNum(unit(a)['hp']), greaterThan(15));
  });
  for (final bonusFirst in [true, false]) {
    test('附赠施法限制双向 $bonusFirst', () {
      start();
      run(
        'cast',
        cast(bonusFirst ? 'healing_word' : 'cure_wounds', b),
        seat: 'a',
      );
      run(
        'cast',
        cast(!bonusFirst ? 'healing_word' : 'cure_wounds', b),
        seat: 'a',
        ok: false,
      );
      expect(left(unit(a), 'spell.1'), 3);
      expect(unit(b)['hp'], bonusFirst ? 66 : 68);
      if (bonusFirst) {
        run('cast', cast('fire_bolt', c), seat: 'a');
        expect(
          asList(asMap(asList(pending()['parts']).first)['rolls']),
          hasLength(2),
        );
      }
    });
  }
  test('战士动作如潮与游荡者偷袭', () {
    buildOf(unit(a))['classId'] = 'fighter';
    buildOf(unit(b))['classId'] = 'rogue';
    buildOf(unit(c))['spells'] = [];
    start();
    run('action', {'actor': a, 'action': '疾走'}, combat: true);
    run('surge', {'actor': a}, seat: 'a');
    expect(asMap(state(h)['encounter'])['action'], true);
    run('surge', {'actor': a}, seat: 'a', ok: false);
    run('next', {'actor': a}, combat: true);
    run('attack', {'actor': b, 'target': c, 'weapon': 0}, combat: true);
    run('sneak', {});
    run('sneak', {}, ok: false);
    expect(
      asList(asMap(asList(pending()['parts']).last)['rolls']),
      hasLength(3),
    );
  });
  test('准备型法术审批、重复来源、奖励归属', () {
    buildOf(unit(a))['classId'] = 'wizard';
    run('cast', cast('bless', b), seat: 'a', ok: false);
    run('prepare', {
      'actor': a,
      'ids': ['bless'],
    }, seat: 'a');
    run('approveSpells', {'actor': a, 'accept': true});
    run('cast', cast('bless', b), seat: 'a');
    for (final s in ['甲', '乙']) {
      run('status', {'actor': a, 'name': '失能', 'note': s, 'rounds': 2});
    }
    expect(unit(a)['focus'], isNull);
    run('removeStatus', {
      'actor': a,
      'effect': asMap(unit(a)['effects']).keys.first,
    });
    expect(conscious(unit(a)), false);
    run('clock', {'rounds': 2});
    expect(conscious(unit(a)), true);
    run('reward', {'actor': b, 'type': 'item', 'name': '水晶', 'amount': 2});
    final val = {
      'actor': b,
      'gift': asMap(unit(b)['gift'])['id'],
      'accept': true,
    };
    run('take', val, seat: 'c', ok: false);
    run('take', val, seat: 'b');
    run('take', val, seat: 'b', ok: false);
    expect(asMap(unit(b)['loot'])['水晶'], 2);
    final use = {'actor': b, 'kind': 'loot', 'key': '水晶', 'amount': 2};
    run('consume', use, seat: 'b');
    run('consume', use, seat: 'b', ok: false);
    expect(asMap(unit(b)['loot'])['水晶'], 0);
    expect(asMap(unit(b)['lootIssued'])['水晶'], 2);
  });
  test('预备法术先扣位，执行只用反应，失能中断', () {
    start();
    run('cast', {
      ...cast('cure_wounds', b),
      'readySpell': true,
      'trigger': '同伴受伤',
    }, seat: 'a');
    expect(left(unit(a), 'spell.1'), 3);
    expect(unit(b)['hp'], 60);
    run('next', {'actor': a}, combat: true);
    run('react', {'actor': a, 'prepared': true}, combat: true);
    run('respond', {'actor': a}, seat: 'a', combat: true);
    expect(unit(b)['hp'], 68);
    expect(unit(a)['reaction'], false);
    expect(left(unit(a), 'spell.1'), 3);
    expect(unit(a)['focus'], null);
    run('next', {'actor': b}, combat: true);
    run('next', {'actor': c}, combat: true);
    run('cast', {
      ...cast('fire_bolt', b),
      'readySpell': true,
      'trigger': '靠近',
    }, seat: 'a');
    run('status', {'actor': a, 'name': '失能', 'note': '昏迷'});
    expect(unit(a)['prepared'], isNull);
    expect(unit(a)['readiedSpell'], isNull);
  });
  test('飞弹模板给目标反应窗口，护盾术免伤', () {
    start();
    run('cast', {
      ...cast('manual', b),
      'base': 1,
      'mode': '固定伤害',
      'damageType': '力场',
      'dice': '1d4+1',
      'name': '魔法飞弹',
      'saveTemplate': true,
    });
    expect(asMap(view('b')['spell'])['missileReactions'], [b]);
    run('settle', {}, ok: false);
    run('missile', {'actor': b, 'pool': 'spell.1'}, seat: 'b');
    run('settle', {});
    expect(unit(b)['hp'], 60);
    expect(left(unit(b), 'spell.1'), 3);
    expect(asMap(state(h)['templates']), contains('魔法飞弹'));
  });
  test('火球术补选隐藏怪物与误伤者，同帧多人应答不互斥', () {
    run('npc', {
      'name': '隐秘守卫',
      'hidden': true,
      'maxHp': 40,
      'ac': 13,
      'initiative': 0,
      'weapon': '长弓',
      'hit': 3,
      'dice': '1d8',
      'damageType': '穿刺',
    }, combat: true);
    final n = asMap(state(h)['actors']).keys.last;
    run('cast', cast('fireball', b, pool: 'spell.3'), seat: 'a');
    run('scope', {
      'ids': [b, c, n],
    });
    expect(jsonEncode(view('b')), isNot(contains('隐秘守卫')));
    final rev = state(h)['revision'];
    run('save', {'actor': b}, seat: 'b');
    run('save', {'actor': c, 'revision': rev}, seat: 'c');
    run('scope', {
      'ids': [n],
    }, ok: false);
    run('save', {'actor': n, 'manual': 20});
    run('settle', {});
    expect(unit(n)['hp'], 24);
    expect(jsonEncode(view('c')), isNot(contains('隐秘守卫')));
  });
  test('钟楼遭遇 · 四人三怪、暗骰、掉线续答、短休与再次读档', () {
    h.attachPeer({
      'seat': 'd',
      'nickname': '游荡者',
      'cid': 'devd',
      'role': 'player',
    });
    approve(h, 'd');
    final rogue = jsStr(binding(h, 'd')['actorId']);
    unit(rogue).addAll({'lifeState': 'active', 'hp': 18});
    buildOf(unit(a))['classId'] = 'wizard';
    unit(a)['preparedSpells'] = ['fireball', 'shield'];
    buildOf(unit(b))['classId'] = 'fighter';
    buildOf(unit(c))['classId'] = 'cleric';
    send(h, 'host', 'dnd.check.request', {
      'seat': 'd',
      'kind': 'skill',
      'key': 'perception',
      'dc': 14,
      'visibility': 'dm',
    });
    expect(asList(state(h)['history']), hasLength(1));
    send(h, 'host', 'dnd.clue', {'seat': 'd', 'text': '门后有两种脚步声'});
    expect(jsonEncode(view('d')), contains('门后有两种脚步声'));
    expect(asMap(state(h)['requests']), isEmpty);
    expect(asList(view('a')['history']), isEmpty);
    String guard(String name, bool hidden) {
      run('npc', {
        'name': name,
        'hidden': hidden,
        'maxHp': 40,
        'ac': 13,
        'initiative': 1,
        'weapon': '矛',
        'hit': 6,
        'dice': '1d6',
        'damageType': '穿刺',
      }, combat: true);
      return asMap(state(h)['actors']).keys.last;
    }

    final x = guard('守卫甲', false),
        y = guard('守卫乙', false),
        z = guard('楼梯暗弩', true);
    final order = [x, a, b, rogue, c, y, z];
    run('start', {
      'ids': order,
      'initiative': {for (int i = 0; i < order.length; i++) order[i]: 20 - i},
    }, combat: true);
    expect(jsonEncode(view('a')), isNot(contains('楼梯暗弩')));
    run('attack', {'actor': x, 'target': a, 'weapon': 0}, combat: true);
    run('shield', {'actor': a, 'pool': 'spell.1'}, seat: 'a');
    expect(unit(a)['hp'], 60);
    run('next', {'actor': x}, combat: true);
    run('cast', {
      ...cast('fireball', x, pool: 'spell.3'),
      'targets': [x, y],
    }, seat: 'a');
    run('scope', {
      'ids': [x, y, b],
    });
    run('save', {'actor': x, 'manual': 1});
    run('save', {'actor': y, 'manual': 20});
    final fixed = jsonEncode(spell()['roll']);
    h.detachPeer('b');
    send(h, 'host', 'dnd.pause');
    h = restoreHost(h.save())!;
    h.attachPeer({
      'seat': 'b',
      'nickname': '玩家b',
      'cid': 'devb',
      'role': 'player',
    });
    expect(asList(asMap(view('b')['spell'])['targets']), [b]);
    send(h, 'host', 'dnd.resume');
    expect(jsonEncode(spell()['roll']), fixed);
    run('save', {'actor': b}, seat: 'b');
    final saved = asMap(asMap(spell()['responses'])[b])['success'] == true;
    run('settle', {
      'overrides': {
        b: {'resist': true},
      },
    });
    expect(unit(b)['hp'], saved ? 52 : 44);
    expect([unit(x)['hp'], unit(y)['hp']], [8, 24]);
    run('finish', {}, combat: true);
    run('startRest', {
      'ids': [a, b, c, rogue],
      'confirmed': true,
    });
    run('die', {'actor': b}, seat: 'b');
    run('finishRest', {});
    send(h, 'host', 'dnd.pause');
    h = restoreHost(h.save())!;
    expect(state(h)['phase'], 'paused');
    expect(left(unit(b), 'hitDice'), 4);
    expect(left(unit(a), 'spell.3'), 1);
    expect(left(unit(a), 'spell.1'), 3);
    expect(jsonEncode(view('b')), isNot(contains('楼梯暗弩')));
  });
  test('A15 写回名册保留零血、装备与未勾选项，冲突、删除、写入失败拒绝覆盖', () async {
    final storage = _Storage();
    final repo = CharacterRepo(storage: storage);
    await repo.load();
    final card = generateOneDnd5e(
      forcedClassId: 'wizard',
      forcedRaceId: 'human',
      level: 5,
      rng: () => .4,
    );
    card.status['currentHP'] = 0;
    card.status.remove('_draftFull');
    expect(await repo.save(card), true);
    final saved = repo.get(card.id)!;
    final u = decodeActor(dndCardPayload(saved), 'pc');
    expect(u['hp'], 0);
    expect(poolsFor(u, 3), contains('spell.3'));
    u.addAll({
      'hp': 8,
      'lifeState': 'active',
      'tempHp': 5,
      'loot': {'水晶': 2},
    });
    final d = RosterDiff(saved, u, 'session');
    final items = asList(saved.raw['items']).length;
    final weapons = jsonEncode(saved.raw['weapons']);
    storage.fail = true;
    expect(await repo.saveIfUnchanged(d.merge({'hp'}), d.snapshot), false);
    expect(repo.get(card.id)!.status['currentHP'], 0);
    storage.fail = false;
    expect(
      await repo.saveIfUnchanged(d.merge({'tempHp', 'loot.水晶'}), d.snapshot),
      true,
    );
    final fresh = repo.get(card.id)!;
    expect(fresh.status['currentHP'], 0);
    expect(fresh.status['tempHP'], 5);
    expect(jsonEncode(fresh.raw['weapons']), weapons);
    expect(asList(fresh.raw['items']), hasLength(items + 1));
    final d2 = RosterDiff(fresh, u, 'session');
    expect(d2.items, isEmpty);
    expect(await repo.saveIfUnchanged(d.merge({'hp'}), d.snapshot), false);
    await repo.delete(card.id);
    expect(await repo.saveIfUnchanged(d2.merge({'hp'}), d2.snapshot), false);
    expect(repo.get(card.id), null);
  });
}
