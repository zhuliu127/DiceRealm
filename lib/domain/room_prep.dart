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

  Map<String, Object?> toCandidate() => {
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
  });
  final String id;
  final String name;
  final String data;

  Map<String, Object?> toAsset(int at) => {
    'id': id,
    'kind': 'map',
    'name': name,
    'data': data,
    'revealed': false,
    'at': at,
    'fromPrepPack': true,
  };
}

class RoomPrepDraft {
  RoomPrepDraft({
    required this.rules,
    required this.title,
    required Iterable<RoomPrepUnit> units,
    required Iterable<RoomPrepAsset> assets,
    this.resizedImages = 0,
  }) : units = List.unmodifiable(units),
       assets = List.unmodifiable(assets);

  final String rules;
  final String title;
  final List<RoomPrepUnit> units;
  final List<RoomPrepAsset> assets;
  final int resizedImages;
}

typedef RoomPrepAdded = ({int npcs, int monsters, int images, int duplicates});
