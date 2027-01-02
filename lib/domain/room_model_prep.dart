// ============================================================
// room_model_prep.dart — 主持端校验房规并追加未公开的备团资料。
import 'js_compat.dart' show asList, asMap;
import 'room_model_host_core.dart';
import 'room_prep.dart';
import 'room_rule_module.dart';
import 'room_types.dart';

extension RoomHostPrep on RoomHost {
  bool canImportPrep(String seat) =>
      seat == kHostSeat &&
      (moduleId == RoomModule.coc ||
          isDnd && asMap(state['dnd'])['phase'] != 'closed') &&
      asMap(state['meta'])['status'] != RoomStatus.closed;

  /// Append validated candidates to the host's saved pools in one operation.
  /// There is no network command, event or change to the current stage.
  RoomPrepAdded importPrep(String seat, RoomPrepDraft draft) {
    if (!canImportPrep(seat) || draft.rules != moduleId) {
      throw const FormatException('请在主持席导入与房间规则一致的备团包');
    }
    if ((!isDnd && draft.encounters.isNotEmpty) ||
        draft.units.any((u) => (u.dnd != null) != isDnd)) {
      throw const FormatException('备团单位与房间规则不匹配');
    }
    final encounterIds = {for (final e in localEncounters) e['id']};
    final encounters = <Map<String, Object?>>[];
    final actorIds = {for (final actor in localActors) actor['id']};
    final assetIds = {
      for (final asset in localAssets) asset['id'],
      for (final asset in asList(asMap(state['scene'])['assets']))
        asMap(asset)['id'],
    };
    final units = <Map<String, Object?>>[];
    final images = <Map<String, Object?>>[];
    var npcs = 0;
    var monsters = 0;
    var duplicates = 0;
    var dataLength = 0;
    for (final asset in localAssets.where(
      (asset) => asset['fromPrepPack'] == true,
    )) {
      final data = asset['data'];
      if (data is String) dataLength += data.length;
    }

    for (final unit in draft.units) {
      if (!actorIds.add(unit.id)) {
        duplicates++;
        continue;
      }
      units.add({...unit.toCandidate(), if (isDnd) 'prepTitle': draft.title});
      if (unit.kind == PrepUnitKind.npc) {
        npcs++;
      } else {
        monsters++;
      }
    }
    for (final e in draft.encounters) {
      if (!encounterIds.add(e.id)) {
        duplicates++;
        continue;
      }
      encounters.add(e.toCandidate(draft.title));
    }
    final importedAt = now();
    for (final image in draft.assets) {
      if (!assetIds.add(image.id)) {
        duplicates++;
        continue;
      }
      dataLength += image.data.length;
      if (dataLength > 90 * 1024 * 1024) {
        throw const FormatException('房间的备团图片已超出容量。可先删除不用的素材再导入');
      }
      images.add({
        ...image.toAsset(importedAt),
        if (isDnd) 'prepTitle': draft.title,
      });
    }

    localEncounters.addAll(encounters);
    localActors.addAll(units);
    localAssets.addAll(images);
    return (
      npcs: npcs,
      monsters: monsters,
      images: images.length,
      encounters: encounters.length,
      duplicates: duplicates,
    );
  }
}
