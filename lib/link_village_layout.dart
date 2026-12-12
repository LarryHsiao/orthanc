import 'dart:math';

import 'package:flutter/foundation.dart';

/// What a villager does for a living, and the size of the building it
/// works from, in tiles along x and along y.
enum VillageTrade {
  smith(width: 3, depth: 2),
  merchant(width: 2, depth: 2),
  mage(width: 2, depth: 2),
  healer(width: 2, depth: 2),
  scribe(width: 2, depth: 2),
  guard(width: 1, depth: 1),
  innkeeper(width: 3, depth: 2),
  baker(width: 2, depth: 2),
  farmer(width: 3, depth: 2),
  hunter(width: 2, depth: 2),
  fisher(width: 2, depth: 2),
  miner(width: 2, depth: 2),
  carpenter(width: 2, depth: 2),
  tailor(width: 2, depth: 2),
  brewer(width: 2, depth: 2),
  potter(width: 2, depth: 2),
  priest(width: 2, depth: 2),
  shepherd(width: 2, depth: 2),
  beekeeper(width: 2, depth: 2),
  stablemaster(width: 3, depth: 2);

  const VillageTrade({required this.width, required this.depth});

  final int width;
  final int depth;
}

/// The trade session [id] plies in the village rolled from [seed]: the same
/// for as long as the session lives, since its id never changes.
VillageTrade tradeOf(int seed, String id) {
  // FNV-1a, so the answer is the same on every run and platform — unlike
  // String.hashCode, which promises neither.
  var hash = 0x811c9dc5 ^ (seed & 0xffffffff);
  for (final unit in id.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return VillageTrade.values[hash % VillageTrade.values.length];
}

/// One square of the village's ground. x runs down to the right on screen,
/// y down to the left.
@immutable
class VillageTile {
  const VillageTile(this.x, this.y);

  final int x;
  final int y;

  /// How far right of the square's line it lies on screen, in half tiles.
  int get across => x - y;

  /// How far down the screen it lies, in half tiles, from the row through
  /// the square's middle.
  int get down => x + y - 2 * VillageLayout.centre;

  /// The four tiles sharing a side with this one.
  List<VillageTile> get neighbours => [
    VillageTile(x + 1, y),
    VillageTile(x - 1, y),
    VillageTile(x, y + 1),
    VillageTile(x, y - 1),
  ];

  @override
  bool operator ==(Object other) =>
      other is VillageTile && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

/// One trade's building: the tiles from [origin] across its trade's width
/// and depth, on lot [lot] of row [row].
@immutable
class VillageBuilding {
  const VillageBuilding(
    this.trade,
    this.origin, {
    required this.row,
    required this.lot,
  });

  final VillageTrade trade;
  final VillageTile origin;

  /// Which row of the village it stands in, counting from the back.
  final int row;

  /// Where along its row it stands, counting from the left.
  final int lot;

  /// Every tile it stands on.
  Set<VillageTile> get tiles => {
    for (var dx = 0; dx < trade.width; dx++)
      for (var dy = 0; dy < trade.depth; dy++)
        VillageTile(origin.x + dx, origin.y + dy),
  };

  /// The tile before its door, on the side facing the viewer.
  VillageTile get door =>
      VillageTile(origin.x + trade.width ~/ 2, origin.y + trade.depth);

  @override
  bool operator ==(Object other) =>
      other is VillageBuilding &&
      other.trade == trade &&
      other.origin == origin &&
      other.row == row &&
      other.lot == lot;

  @override
  int get hashCode => Object.hash(trade, origin, row, lot);
}

enum VillageTreeKind { pine, deadTree, rock }

@immutable
class VillageTree {
  const VillageTree(this.tile, this.kind);

  final VillageTile tile;
  final VillageTreeKind kind;

  @override
  bool operator ==(Object other) =>
      other is VillageTree && other.tile == tile && other.kind == kind;

  @override
  int get hashCode => Object.hash(tile, kind);
}

/// Where everything in a village stands, rolled once from a seed: the same
/// seed always gives the same village.
///
/// From [minBuildings] to [maxBuildings] buildings, each of its own trade,
/// stand on lots picked from four rows across the screen: two behind the
/// square, one beside it, one before it. From each door a road runs
/// down the screen to its row's street; the street runs to the
/// middle, and a road down the middle joins every street to the square.
@immutable
class VillageLayout {
  const VillageLayout._({
    required this.buildings,
    required this.roads,
    required this.square,
    required this.torches,
    required this.trees,
  });

  factory VillageLayout.roll(int seed) {
    final random = Random(seed);
    final trades = [...VillageTrade.values]..shuffle(random);
    final count =
        minBuildings + random.nextInt(maxBuildings - minBuildings + 1);
    final lots = ([..._slots]..shuffle(random)).take(count).toList();
    final buildings = [
      for (final (i, slot) in lots.indexed) _place(trades[i], slot, random),
    ];
    final roads = [
      for (final (i, slot) in lots.indexed)
        _road(buildings[i].door, slot.street, _square),
    ];
    final torches = [
      for (final b in buildings) VillageTile(b.door.x - 1, b.door.y),
      ..._squareCorners,
    ];
    final taken = {
      for (final b in buildings) ...b.tiles,
      for (final road in roads) ...road,
      ..._square,
      ...torches,
    };
    return VillageLayout._(
      buildings: buildings,
      roads: roads,
      square: _square,
      torches: torches,
      trees: _plant(random, around: taken),
    );
  }

  static const minBuildings = 3;
  static const maxBuildings = 10;

  /// The ground runs this many tiles along x and along y.
  static const span = 56;

  /// The tile at the middle of the ground, where the square lies.
  static const centre = span ~/ 2;

  /// Each row's street, in half tiles down from the square's middle, and
  /// where along it each lot stands, in half tiles across from the middle:
  /// far enough apart that no two lots meet, and clear of the road down
  /// the middle wherever a row lies across it.
  static const _rows = [
    (street: -20, slots: [-25, -15, -5, 5, 15, 25]),
    (street: -8, slots: [-18, -8, 8, 18]),
    (street: 2, slots: [-22, -15, -8, 8, 15, 22]),
    (street: 12, slots: [-18, -8, 8, 18]),
  ];

  /// Every lot: where across it stands, the street before it, its row and
  /// its place along the row.
  static final List<_Slot> _slots = [
    for (final (row, (:street, :slots)) in _rows.indexed)
      for (final (lot, across) in slots.indexed)
        (across: across, street: street, row: row, lot: lot),
  ];

  /// How far back from its street a lot's nearest tile is set, in half
  /// tiles: one to three, so the street runs clear in front of it — and
  /// one more where the lot's corner falls between whole tiles.
  static const _setBackMin = 1;
  static const _setBackSpread = 3;

  static const _squareSize = 4;

  /// How many torches stand round the square: one at each corner.
  static int get squareTorches => _squareCorners.length;
  static const _treeCount = 160;
  static const _plantingTries = _treeCount * 20;

  /// The share of trees that grow as pines, then as dead trees; the rest
  /// are rocks.
  static const _pineShare = .7;
  static const _deadShare = .15;

  static final Set<VillageTile> _square = {
    for (var dx = 0; dx < _squareSize; dx++)
      for (var dy = 0; dy < _squareSize; dy++)
        VillageTile(
          centre - _squareSize ~/ 2 + dx,
          centre - _squareSize ~/ 2 + dy,
        ),
  };

  /// Just outside the square's left and right corners, and beside the
  /// middle road where it meets the square's back and front corners.
  static final List<VillageTile> _squareCorners = [
    VillageTile(_squareFirst - 1, _squareFirst + _squareSize),
    VillageTile(_squareFirst + _squareSize, _squareFirst - 1),
    VillageTile(_squareFirst - 1, _squareFirst),
    VillageTile(_squareFirst + _squareSize + 1, _squareFirst + _squareSize),
  ];

  /// The square's first tile along x, and along y.
  static const _squareFirst = centre - _squareSize ~/ 2;

  final List<VillageBuilding> buildings;

  /// One road from each door to the square, tile by tile.
  final List<List<VillageTile>> roads;
  final Set<VillageTile> square;

  /// One beside each door, and one at each corner of the square.
  final List<VillageTile> torches;
  final List<VillageTree> trees;

  /// The building a villager of [trade] lives in: its trade's own where the
  /// village has one, else one it lodges in, always the same.
  VillageBuilding houseOf(VillageTrade trade) => buildings.firstWhere(
    (b) => b.trade == trade,
    orElse: () => buildings[trade.index % buildings.length],
  );

  /// Every tile a road runs over.
  Set<VillageTile> get lanes => {for (final road in roads) ...road};

  static VillageBuilding _place(VillageTrade trade, _Slot slot, Random random) {
    final nearest = slot.street - _setBackMin - random.nextInt(_setBackSpread);
    final down = nearest - (trade.width + trade.depth - 2);
    final x = centre + ((slot.across + down) / 2).floor();
    return VillageBuilding(
      trade,
      VillageTile(x, x - slot.across),
      row: slot.row,
      lot: slot.lot,
    );
  }

  /// From [door] down the screen to [street], along it to the
  /// middle, then up or down the middle to [square].
  static List<VillageTile> _road(
    VillageTile door,
    int street,
    Set<VillageTile> square,
  ) {
    final road = [door];
    var tile = door;
    while (tile.down < street) {
      tile = _downward(tile);
      road.add(tile);
    }
    while (tile.across != 0 && !square.contains(tile)) {
      tile = _alongStreet(tile, street);
      road.add(tile);
    }
    while (!square.contains(tile)) {
      tile = tile.down < 0 ? _downward(tile) : _upward(tile);
      road.add(tile);
    }
    return road;
  }

  /// One half tile down the screen, swaying no more than one across.
  static VillageTile _downward(VillageTile tile) => tile.across.isEven
      ? VillageTile(tile.x + 1, tile.y)
      : VillageTile(tile.x, tile.y + 1);

  /// One half tile up the screen, swaying no more than one across.
  static VillageTile _upward(VillageTile tile) => tile.across.isEven
      ? VillageTile(tile.x - 1, tile.y)
      : VillageTile(tile.x, tile.y - 1);

  /// One step along [street] toward the middle, keeping to its two rows.
  static VillageTile _alongStreet(VillageTile tile, int street) {
    final onStreet = tile.down == street;
    if (tile.across > 0) {
      return onStreet
          ? VillageTile(tile.x, tile.y + 1)
          : VillageTile(tile.x - 1, tile.y);
    }
    return onStreet
        ? VillageTile(tile.x + 1, tile.y)
        : VillageTile(tile.x, tile.y - 1);
  }

  /// Trees scattered over the ground, keeping a tile clear [around] what is
  /// built.
  static List<VillageTree> _plant(
    Random random, {
    required Set<VillageTile> around,
  }) {
    final clear = {
      for (final tile in around) ...[tile, ...tile.neighbours],
    };
    final trees = <VillageTree>[];
    for (var tries = 0; tries < _plantingTries; tries++) {
      if (trees.length == _treeCount) break;
      final tile = VillageTile(random.nextInt(span), random.nextInt(span));
      if (!clear.add(tile)) continue;
      trees.add(VillageTree(tile, _kindOf(random.nextDouble())));
    }
    return trees;
  }

  static VillageTreeKind _kindOf(double roll) {
    if (roll < _pineShare) return VillageTreeKind.pine;
    if (roll < _pineShare + _deadShare) return VillageTreeKind.deadTree;
    return VillageTreeKind.rock;
  }

  @override
  bool operator ==(Object other) =>
      other is VillageLayout &&
      listEquals(other.buildings, buildings) &&
      setEquals(other.lanes, lanes) &&
      listEquals(other.torches, torches) &&
      listEquals(other.trees, trees);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(buildings), Object.hashAll(trees));
}

/// One lot of the village: where across it stands and the street before
/// it, in half tiles from the square's middle, and its row and place in it.
typedef _Slot = ({int across, int street, int row, int lot});
