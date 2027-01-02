// ============================================================
// sheet_codec.dart — 构建 D&D 入房角色副本并在主机复算，保留伤势。
// ============================================================
import 'dart:typed_data';

import '../../avatar_uri.dart';
import '../../character.dart';
import '../../js_compat.dart';
import '../../room_model_state.dart';
import '../../room_rule_module.dart';
import '../dnd5e_rules.dart';
import '../dnd5e_data.dart';

/// 房内只接受客户端重新编码的小尺寸 PNG，不将路径交给远端设备。
String dndThumbnail(Object? value) {
  final uri = roomAvatarDataUri(value);
  if (!uri.startsWith('data:image/png;base64,')) return '';
  final bytes = avatarDataUriBytes(uri);
  if (bytes == null || bytes.length < 33) return '';
  final data = ByteData.sublistView(bytes);
  if (data.getUint32(0) != 0x89504e47 ||
      data.getUint32(4) != 0x0d0a1a0a ||
      data.getUint32(8) != 13 ||
      data.getUint32(12) != 0x49484452 ||
      data.getUint32(16) != data.getUint32(20) ||
      data.getUint32(16) < 1 ||
      data.getUint32(16) > 128) {
    return '';
  }
  return uri;
}

/// 角色卡的传输子集。拒绝携带头像原图、笔记、源文件路径及传入的派生结果。
Map<String, Object?> dndCardPayload(Character c, {String? thumbnail}) {
  final image = dndThumbnail(thumbnail);
  final data = asMap(c.raw['dnd5e']);
  return {
    if (image.isNotEmpty) 'avatar': image,
    ...RoomModule.select(c.raw, const [
      'ruleSystemId',
      'id',
      'characterName',
      'updatedAt',
    ]),
    'dnd5e': RoomModule.select(data, [
      ...asMap(newDnd5eCharacter()['dnd5e']).keys,
      'autoAsi',
      'manualAsi',
      'spellbook',
    ]),
    'status': RoomModule.select(c.status, const [
      'currentHP',
      'tempHP',
      'deathSaveSuccess',
      'deathSaveFail',
      'dying',
      'unconscious',
      'body',
      'inspiration',
    ]),
    for (final k in ['weapons', 'armors', 'items'])
      k: [
        for (final row in asList(c.raw[k]))
          RoomModule.select(asMap(row), const [
            'id',
            'name',
            'weaponId',
            'armorId',
            'category',
            'properties',
            'equipped',
            'grip',
            'damage',
            'damageType',
            'range',
            'baseAc',
            'dexCap',
            'maxDex',
            'armor',
            'strReq',
            'stealthDisadv',
            'quantity',
            'description',
            'note',
            'stealthDisadvantage',
            'strength',
            'ability',
            'attackAbility',
            'type',
            'ranged',
            'finesse',
          ]),
      ],
  };
}

Map<String, Object?> decodeActor(Map<String, Object?> payload, String actorId) {
  if (payload['ruleSystemId'] != 'dnd5e' ||
      payload['dnd5e'] is! Map ||
      payload['id'] is! String ||
      cleanText(payload['id'], 64) != payload['id'] ||
      (payload['id'] as String).isEmpty ||
      payload['characterName'] is! String ||
      cleanText(payload['characterName'], 40).isEmpty) {
    throw const FormatException('请提交有效的 D&D 5E 角色卡');
  }
  final raw = dndCardPayload(Character(asMap(roomClone(payload))));
  final data = asMap(raw['dnd5e']);
  final lv = data['level'];
  final base = asMap(data['baseAttributes']);
  if (lv is! int ||
      lv < 1 ||
      lv > 20 ||
      dnd5eClassById(jsStr(data['classId'])) == null ||
      dnd5eRaceById(jsStr(data['raceId'])) == null ||
      dnd5eAbilityKeys.any((k) => base[k] is! int || jsNum(base[k]) < 1)) {
    throw const FormatException('种族、职业、等级或六维无效');
  }
  final status = asMap(raw['status']);
  if (status['body'] == '死亡') throw const FormatException('死亡角色不能作为新角色入团');
  final c = recalcDnd5e(normalizeDnd5e(Character(raw)));
  final derived = asMap(c.raw['derivedStats']);
  final hp = jsNum(c.status['currentHP']);
  final slots = asMap(derived['spellSlots']);
  final issues = [
    dndAttributeError(c),
    dndLoadoutError(c),
    if (data['attrMethod'] == 'custom') '使用自定义属性',
    if (jsNum(data['acBonus']) != 0 ||
        asMap(data['armorProfOverrides']).isNotEmpty ||
        asMap(data['weaponProfOverrides']).isNotEmpty)
      '存在自定义 AC 或熟练项',
    if (derived['armorSlow'] == true) '护甲力量要求未满足，速度降低 10 尺',
    if (derived['stealthDisadv'] == true) '护甲使敏捷（隐匿）检定具有劣势',
    if (hp == 0) '0 HP 入房，需确认状态',
  ].whereType<String>().toList();
  return {
    'id': actorId,
    if (dndThumbnail(payload['avatar']) case final String image
        when image.isNotEmpty)
      'avatar': image,
    'name': cleanText(c.characterName, 40),
    'className': c.basicInfo['className'],
    'level': lv,
    'build': dndCardPayload(c)
      ..remove('status')
      ..remove('id'),
    'attributes': roomClone(c.attributes),
    'stats': roomClone(derived),
    'skills': roomClone(c.raw['skills']),
    'weapons': roomClone(c.raw['weapons']),
    'inspiration': c.status['inspiration'] == true,
    'hp': hp,
    'maxHp': derived['maxHP'],
    'tempHp': c.status['tempHP'],
    'limit': dnd5eSpellLimit(c),
    'passed': hp == 0 ? jsNum(status['deathSaveSuccess']).clamp(0, 2) : 0,
    'failed': hp == 0 ? jsNum(status['deathSaveFail']).clamp(0, 2) : 0,
    'lifeState': hp > 0
        ? 'active'
        : status['unconscious'] == true && status['dying'] == false
        ? 'stable'
        : 'down',
    'revision': 1,
    'issues': issues,
    'pools': {
      'hitDice': {'max': lv, 'remaining': lv, 'die': derived['hitDie']},
      for (final e in slots.entries)
        '${data['classId'] == 'warlock' ? 'pact' : 'spell'}.${e.key}': {
          'max': e.value,
          'remaining': e.value,
        },
    },
  };
}
