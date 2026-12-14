import 'dart:collection';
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
/// and depth. It is the village's building number [lot].
@immutable
class VillageBuilding {
  const VillageBuilding(this.trade, this.origin, {required this.lot});

  final VillageTrade trade;
  final VillageTile origin;

  /// Which of the village's buildings it is, counting from zero in the order
  /// they were placed.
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
      other.lot == lot;

  @override
  int get hashCode => Object.hash(trade, origin, lot);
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
/// are scattered round the square wherever they stand [_clearance] tiles
/// clear of it and of one another, and a tile clear of the roads already
/// laid. From each door
/// a road finds the shortest way to the square, running along the roads
/// before it where it can, so the village grows a web of lanes.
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
    final buildings = <VillageBuilding>[];
    final roads = <List<VillageTile>>[];
    for (final trade in trades.take(count)) {
      final placed = _settle(trade, buildings.length, buildings, roads, random);
      buildings.add(placed.building);
      roads.add(placed.road);
    }
    final torches = [for (final b in buildings) _torchOf(b), ..._squareCorners];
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
  static const maxBuildings = 6;

  /// The ground runs this many tiles along x and along y.
  static const span = 56;

  /// The tile at the middle of the ground, where the square lies.
  static const centre = span ~/ 2;

  /// How far a door may stand from the square's middle, in half tiles:
  /// across to either side, and up or down the screen — the stretch of
  /// ground the Link pane shows.
  static const _doorAcross = 24;
  static const _doorUp = 22;
  static const _doorDown = 11;

  /// Whole tiles kept open between a building and the square or another
  /// building.
  static const _clearance = 2;

  /// How many spots are tried for one building before the roll gives up —
  /// far more than a village of [maxBuildings] ever needs.
  static const _settlingTries = 500;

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

  /// [trade]'s building, number [lot], set at a random spot clear of
  /// [buildings] and [roads], with its road to the square.
  static ({VillageBuilding building, List<VillageTile> road}) _settle(
    VillageTrade trade,
    int lot,
    List<VillageBuilding> buildings,
    List<List<VillageTile>> roads,
    Random random,
  ) {
    final lanes = {for (final road in roads) ...road};
    final crowded = {
      for (final tile in {for (final b in buildings) ...b.tiles, ..._square})
        ..._around(tile, _clearance),
      for (final tile in lanes) ..._around(tile, 1),
    };
    final blocked = {
      for (final b in buildings) ...b.tiles,
      for (final b in buildings) _torchOf(b),
      ..._squareCorners,
    };
    for (var tries = 0; tries < _settlingTries; tries++) {
      final building = VillageBuilding(
        trade,
        _originFor(trade, random),
        lot: lot,
      );
      if (!_fits(building, crowded: crowded, kept: {...lanes, ...blocked})) {
        continue;
      }
      final road = _road(
        building.door,
        blocked: {...blocked, ...building.tiles, _torchOf(building)},
        lanes: lanes,
      );
      if (road != null) return (building: building, road: road);
    }
    throw StateError('no room left in the village for ${trade.name}');
  }

  /// Whether [building] lies on the ground with none of its tiles [crowded],
  /// and its torch neither [crowded] nor on a tile [kept] for a road, a
  /// building or another torch.
  static bool _fits(
    VillageBuilding building, {
    required Set<VillageTile> crowded,
    required Set<VillageTile> kept,
  }) {
    final torch = _torchOf(building);
    return _onGround(building) &&
        !building.tiles.any(crowded.contains) &&
        !crowded.contains(torch) &&
        !kept.contains(torch);
  }

  /// Where [trade]'s building stands for a door rolled at random over the
  /// shown ground.
  static VillageTile _originFor(VillageTrade trade, Random random) {
    final down = -_doorUp + random.nextInt(_doorUp + _doorDown + 1);
    var across = -_doorAcross + random.nextInt(2 * _doorAcross + 1);
    if ((across + down).isOdd) across += across < 0 ? 1 : -1;
    final door = VillageTile(
      centre + (across + down) ~/ 2,
      centre + (down - across) ~/ 2,
    );
    return VillageTile(door.x - trade.width ~/ 2, door.y - trade.depth);
  }

  /// The tile beside [building]'s door where its torch stands.
  static VillageTile _torchOf(VillageBuilding building) =>
      VillageTile(building.door.x - 1, building.door.y);

  /// Whether every tile of [building], its door and its torch lie on the
  /// ground.
  static bool _onGround(VillageBuilding building) =>
      [...building.tiles, building.door, _torchOf(building)].every(_inside);

  static bool _inside(VillageTile tile) =>
      tile.x >= 0 && tile.y >= 0 && tile.x < span && tile.y < span;

  /// [tile] and every tile within [reach] of it, diagonals counting as one.
  static Iterable<VillageTile> _around(VillageTile tile, int reach) sync* {
    for (var dx = -reach; dx <= reach; dx++) {
      for (var dy = -reach; dy <= reach; dy++) {
        yield VillageTile(tile.x + dx, tile.y + dy);
      }
    }
  }

  /// The shortest way from [door] to the square over open ground, keeping off
  /// [blocked], where a step onto one of [lanes] costs nothing — so a new
  /// road joins the old ones as soon as it can. Null where no way is left.
  static List<VillageTile>? _road(
    VillageTile door, {
    required Set<VillageTile> blocked,
    required Set<VillageTile> lanes,
  }) {
    final cost = {door: 0};
    final cameFrom = <VillageTile, VillageTile>{};
    final queue = ListQueue.of([door]);
    while (queue.isNotEmpty) {
      final tile = queue.removeFirst();
      if (_square.contains(tile)) return _trace(tile, cameFrom);
      for (final next in tile.neighbours) {
        if (!_inside(next) || blocked.contains(next)) continue;
        final step = lanes.contains(next) ? 0 : 1;
        final reached = cost[tile]! + step;
        if (reached >= (cost[next] ?? reached + 1)) continue;
        cost[next] = reached;
        cameFrom[next] = tile;
        step == 0 ? queue.addFirst(next) : queue.addLast(next);
      }
    }
    return null;
  }

  /// The road from its first tile to [end], read back through [cameFrom].
  static List<VillageTile> _trace(
    VillageTile end,
    Map<VillageTile, VillageTile> cameFrom,
  ) {
    final road = [end];
    for (var tile = cameFrom[end]; tile != null; tile = cameFrom[tile]) {
      road.add(tile);
    }
    return road.reversed.toList();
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
