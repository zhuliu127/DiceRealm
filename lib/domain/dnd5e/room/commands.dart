// ============================================================
// commands.dart — 按实际席位校验 D&D 命令，维护审卡、准备和检定待办。
// ============================================================
import 'dart:convert';

import '../../js_compat.dart';
import '../../room_model_host_core.dart';
import '../../room_model_state.dart';
import '../../room_rule_module.dart';
import '../../room_types.dart';
import 'sheet_codec.dart';
import 'exploration.dart';
import 'combat.dart';
import 'magic.dart';

/// 仅在上一条命令收到回执后分配下一编号。重试复用原始命令。
Map<String, Object?> dndCommand(
  Map state,
  String seat,
  String op, [
  Map<String, Object?> args = const {},
]) {
  final data = asMap(state['dnd']);
  final last = seat == kHostSeat
      ? asMap(asMap(data['receipts'])[seat])
      : asMap(data['receipt']);
  final n = jsNum(last['counter']) + 1;
  return {
    ...args,
    'op': op,
    'sessionId': data['sessionId'],
    'commandId': '$seat-$n',
  };
}

extension DndHostActions on RoomHost {
  List<SendPlan> dispatchDnd(String seat, String op, Map<String, Object?> p) {
    final dm = seat == kHostSeat;
    final member = roster.get(seat);
    if (!dm && member?['online'] != true) return [];
    if (op == RoomIntent.sync) return [SendPlan(seat, syncFor(seat))];
    List<SendPlan> deny(String text) => plan(sysTo(seat, text));
    if (!dm && member?['role'] != RoomRole.player) return deny('旁观席只读');
    if (op != RoomIntent.act) return deny('本房间仅支持 D&D 5E 操作');
    final old = asMap(state['dnd']);
    if (p['sessionId'] != old['sessionId']) return deny('房间已变更，请重新同步');
    if (dm && p['op'] == 'dnd.share') {
      return plan(emit(RoomEvt.saveSync, {'at': now()}));
    }
    // DM 先在本机把遮罩合成为图片。仅推送处理后的画面；原图和遮罩留在主持档。
    if (p['op'] == 'dnd.map') {
      if (!dm || old['phase'] == 'closed') return deny('仅 DM 能更新地图');
      final image = p['image'];
      final source = p['source'];
      if (image is! String ||
          source is! String ||
          image.length > 2200000 ||
          source.length > 4200000 ||
          (image.isNotEmpty && !image.startsWith('data:image/'))) {
        return deny('地图格式或大小不支持');
      }
      final current = asMap(state['scene']);
      if (jsNum(current['version']) != p['version']) return deny('地图已更新，请重新打开');
      final scene = {
        'image': image,
        'version': jsNum(current['version']) + 1,
        'name': cleanText(p['name'] ?? '', 40),
      };
      localAssets.removeWhere((a) => a['type'] == 'dnd.original');
      if (source.isNotEmpty) {
        localAssets.add({
          'type': 'dnd.original',
          'image': source,
          'fog': roomClone(p['fog']),
          'pins': roomClone(p['pins']),
        });
      }
      return plan(emit(RoomEvt.scene, {'scene': scene}));
    }
    final previous = asMap(asMap(old['receipts'])[seat]);
    final count = jsNum(previous['counter']);
    final raw = jsonEncode(p);
    final thumbSize = p['op'] == 'dnd.bind'
        ? dndThumbnail(asMap(p['card'])['avatar']).length
        : 0;
    if (raw.length > 48000 + thumbSize) return deny('角色或命令过大');
    if (previous.isNotEmpty && previous['commandId'] == p['commandId']) {
      if (previous['request'] != raw) return deny('命令编号冲突');
      return [SendPlan(seat, syncFor(seat))];
    }
    if (p['commandId'] != '$seat-${count + 1}') return deny('操作已失效，请同步后重试');
    final next = asMap(roomClone(old));
    final bindings = asMap(next['bindings']);
    final actors = asMap(next['actors']);
    final requests = asMap(next['requests']);
    final phase = next['phase'];
    final seq = log.seq + 1;
    final action = p['op'];
    final target = dm ? cleanText(p['seat'] ?? '', 64) : seat;
    final binding = asMap(bindings[target]);
    final actor = asMap(actors[binding['actorId']]);

    bool occupied(String s) =>
        requests.values.any((r) => asMap(r)['seat'] == s) ||
        asMap(next['groups']).values
            .any((g) => asList(asMap(g)['seats']).contains(s));
    try {
      if (phase == 'closed') return deny('本团已结束');
      if ((next['spell'] != null ||
              next['rest'] != null ||
              asMap(next['focusChecks']).isNotEmpty ||
              asMap(next['combatPending'])['shieldWindow'] == true) &&
          !['dnd.adventure', 'dnd.pause', 'dnd.resume'].contains(action)) {
        return deny('请先完成施法、专注或休息待办');
      }
      for (final a in actors.values.map(asMap)) {
        if (a['npc'] != true && a['entry'] == null) {
          initAdventure(a);
        }
      }
      final inEncounter = next['encounter'] != null;
      final encounterCheck =
          inEncounter &&
          next['combatPending'] == null &&
          (action == 'dnd.check.answer' ||
              action == 'dnd.cancel' ||
              (dm && (action == 'dnd.check.request' || action == 'dnd.check')));
      if (!encounterCheck &&
          (inEncounter || next['combatPending'] != null) &&
          !const {
            'dnd.combat',
            'dnd.adventure',
            'dnd.pause',
            'dnd.resume',
            'dnd.clue',
            'dnd.dice',
          }.contains(action)) {
        return deny('请先完成待办并结束遭遇');
      }
      switch (action) {
        case 'dnd.adventure':
          EncounterCommand(next, p, seat, seq, rng).adventure();
        case 'dnd.combat':
          EncounterCommand(
            next,
            p,
            seat,
            seq,
            rng,
          ).execute(prepUnits: dm ? localActors : const []);
        case 'dnd.bind':
          if (dm || (phase == 'paused' && binding.isNotEmpty)) {
            return deny('当前不能提交角色');
          }
          final card = asMap(p['card']);
          final charId = card['id'];
          if (binding.isNotEmpty &&
              binding['charId'] == charId &&
              binding['version'] == card['updatedAt'] &&
              binding['review'] != 'returned') {
            return [SendPlan(seat, syncFor(seat))];
          }
          if (binding.isNotEmpty &&
              phase != 'lobby' &&
              binding['review'] != 'returned') {
            return deny('更换角色需暂停并由 DM 解除绑定');
          }
          if (bindings.entries.any(
            (e) => e.key != seat && asMap(e.value)['charId'] == charId,
          )) {
            return deny('这张卡已绑定');
          }
          final archive = asMap(
            next.putIfAbsent('archive', () => <String, Object?>{}),
          );
          final index = jsonEncode([seat, charId]);
          final existing = asMap(archive[index]);
          final fresh = decodeActor(card, 'pc-$seq');
          if (existing.isNotEmpty) {
            fresh['id'] = existing['id'];
            for (final key in ['xp', 'currency']) {
              if (buildOf(existing).containsKey(key)) {
                buildOf(fresh)[key] = roomClone(buildOf(existing)[key]);
              }
            }
            for (final k in [
              'hp',
              'tempHp',
              'lifeState',
              'failed',
              'passed',
              'ammo',
              'inspiration',
              'disabled',
              'pools',
              'revision',
              'effects',
              'magicDisabled',
              'exhaustion',
              'gift',
              'loot',
              'lootIssued',
              'entry',
              'preparedSpells',
              'focus',
            ]) {
              if (existing.containsKey(k)) fresh[k] = roomClone(existing[k]);
            }
            if (jsNum(fresh['exhaustion']) >= 4) {
              setExhaustion(fresh, jsNum(fresh['exhaustion']));
            }
            fresh['hp'] = jsNum(fresh['hp']).clamp(0, jsNum(fresh['maxHp']));
          }
          if (binding.isNotEmpty) actors.remove(binding['actorId']);
          initAdventure(fresh);
          archive.remove(index);
          actors[fresh['id'] as String] = fresh;
          bindings[seat] = {
            'actorId': fresh['id'],
            'charId': charId,
            'version': card['updatedAt'],
            'review': 'pending',
            'ready': false,
            'submission': seq,
          };
        case 'dnd.review':
          if (!dm ||
              binding['review'] != 'pending' ||
              p['submission'] != binding['submission'] ||
              p['approve'] is! bool) {
            return deny('待审角色已变化或没有审卡权限');
          }
          if (p['approve'] == true &&
              asList(actor['issues']).isNotEmpty &&
              p['ackIssues'] != true) {
            return deny('请核对角色异常项');
          }
          binding['review'] = p['approve'] == true ? 'approved' : 'returned';
          binding['reason'] = cleanText(p['reason'] ?? '', 200);
          binding['ready'] = false;
        case 'dnd.ready':
          if (dm ||
              binding['review'] != 'approved' ||
              p['ready'] is! bool ||
              p['submission'] != binding['submission']) {
            return deny('需先通过审卡');
          }
          if (p['ready'] == false && occupied(seat)) {
            return deny('请先完成待答检定');
          }
          binding['ready'] = p['ready'];
        case 'dnd.start':
          if (!dm ||
              phase != 'lobby' ||
              !bindings.values.any((b) => asMap(b)['ready'] == true)) {
            return deny('尚无已准备的玩家');
          }
          next['phase'] = 'exploration';
        case 'dnd.pause':
          if (!dm || phase != 'exploration') return deny('无法暂停');
          next['phase'] = 'paused';
        case 'dnd.end':
          if (!dm || phase == 'lobby' || requests.isNotEmpty) {
            return deny('请先结束待处理检定');
          }
          next['phase'] = 'closed';
        case 'dnd.resume':
          if (!dm || phase != 'paused') return deny('无法继续');
          next['phase'] = 'exploration';
        case 'dnd.unbind':
          if (!dm ||
              phase != 'paused' ||
              binding.isEmpty ||
              p['submission'] != binding['submission']) {
            return deny('请暂停并确认目标');
          }
          if (occupied(target)) {
            return deny('角色仍有待处理检定');
          }
          asMap(
            next.putIfAbsent('archive', () => <String, Object?>{}),
          )[jsonEncode([target, binding['charId']])] = actor;
          bindings.remove(target);
          actors.remove(binding['actorId']);
        case 'dnd.check':
        case 'dnd.check.request':
        case 'dnd.check.answer':
        case 'dnd.cancel':
        case 'dnd.clue':
        case 'dnd.inspiration':
        case 'dnd.dice':
          explore(next, p, seat, seq, rng);
        default:
          return deny('该操作未开放');
      }
    } on FormatException catch (e) {
      return deny(e.message);
    } on TypeError {
      return deny('角色卡字段格式有误');
    } on RangeError {
      return deny('角色卡数值超出范围');
    }
    next['revision'] = jsNum(old['revision']) + 1;
    asMap(next['receipts'])[seat] = {
      'commandId': p['commandId'],
      'counter': count + 1,
      'request': raw,
      'seq': seq,
    };
    // 权威事件只留在主机日志。plan 必须先生成获准的视角，禁止直接广播。
    return plan(
      apply(
        RoomEvent(t: RoomModule.update, p: {'dnd': next}, vis: RoomVis.public),
      ),
    );
  }
}
