// ============================================================
// room_prep.dart — 备团包转换后的房间候选单位与素材。
// 这里只保留房间能使用的字段，原始剧本和秘密不进入房间。
enum PrepUnitKind { npc, monster }

class RoomPrepUnit {
  const RoomPrepUnit({
    required this.id,
    required this.kind,
    required this.name,
    required this.dex,
    required this.hp,
    required this.maxHp,
    required this.actions,
    required this.armor,
    this.missingStats = false,
    this.dnd,
  });

  final String id;
  final PrepUnitKind kind;
  final String name;
  final int dex;
  final int hp;
  final int maxHp;
  final int actions;
  final int armor;
  final bool missingStats;
  final Map<String, Object?>? dnd;

  Map<String, Object?> toCandidate() => dnd != null
      ? {
          'id': id,
          'name': name,
          'kind': kind.name,
          'hp': hp,
          'maxHp': maxHp,
          'dex': dex,
          'missingStats': missingStats,
          'fromPrepPack': true,
          ...dnd!,
        }
      : {
          'id': id,
          'name': name,
          'kind': kind.name,
          'dex': dex,
          'hp': hp,
          'hpMax': maxHp,
          'actionsPerRound': actions,
          'armor': armor,
          'visibleToPlayers': false,
        };
}

class RoomPrepAsset {
  const RoomPrepAsset({
    required this.id,
    required this.name,
    required this.data,
    this.links = const [],
  });
  final String id;
  final String name;
  final String data;
  final List<String> links;

  Map<String, Object?> toAsset(int at) => {
    'id': id,
    'kind': 'map',
    'name': name,
    'data': data,
    'revealed': false,
    'at': at,
    if (links.isNotEmpty) 'links': links,
    'fromPrepPack': true,
  };
}

/// DM 私有的遭遇模板。这里只保存候选编号，与实际参战单位分开。
class RoomPrepEncounter {
  const RoomPrepEncounter({
    required this.id,
    required this.name,
    required this.description,
    required this.scenes,
    required this.actorIds,
    required this.sceneIds,
    required this.unresolved,
  });
  final String id, name, description;
  final List<String> scenes, actorIds, sceneIds;
  final int unresolved;
  Map<String, Object?> toCandidate(String title) => {
    'id': id,
    'name': name,
    'description': description,
    'prepTitle': title,
    'scenes': scenes,
    'actorIds': actorIds,
    'sceneIds': sceneIds,
    'unresolved': unresolved,
  };
}

class RoomPrepDraft {
  RoomPrepDraft({
    required this.rules,
    required this.title,
    required Iterable<RoomPrepUnit> units,
    required Iterable<RoomPrepAsset> assets,
    this.resizedImages = 0,
    this.encounters = const [],
  }) : units = List.unmodifiable(units),
       assets = List.unmodifiable(assets);

  final String rules;
  final String title;
  final List<RoomPrepUnit> units;
  final List<RoomPrepAsset> assets;
  final int resizedImages;
  final List<RoomPrepEncounter> encounters;
}

typedef RoomPrepAdded = ({
  int npcs,
  int monsters,
  int images,
  int encounters,
  int duplicates,
});
