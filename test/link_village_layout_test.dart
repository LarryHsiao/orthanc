import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_village_layout.dart';

/// Every tile a building stands on.
Set<VillageTile> _lots(VillageLayout village) => {
  for (final building in village.buildings) ...building.tiles,
};

/// The fewest tiles between [a] and [b], diagonals counting as one step:
/// zero where they touch.
int _gap(Set<VillageTile> a, Set<VillageTile> b) => [
  for (final p in a)
    for (final q in b) max((p.x - q.x).abs(), (p.y - q.y).abs()) - 1,
].reduce(min);

void main() {
  test('one seed always rolls the same village', () {
    final expected = VillageLayout.roll(7);

    final again = VillageLayout.roll(7);

    expect(again, expected);
  });

  test('another seed rolls another village', () {
    final expected = VillageLayout.roll(7);

    final others = [
      for (var seed = 8; seed < 12; seed++) VillageLayout.roll(seed),
    ];

    expect(others, everyElement(isNot(expected)));
  });

  test('a village has from three to six buildings, every count in use', () {
    final expected = {for (var n = 3; n <= 6; n++) n};

    final counts = {
      for (var seed = 0; seed < 200; seed++)
        VillageLayout.roll(seed).buildings.length,
    };

    expect(counts, expected);
  });

  test('no trade has two buildings', () {
    for (var seed = 0; seed < 50; seed++) {
      final buildings = VillageLayout.roll(seed).buildings;
      final expected = buildings.length;

      final trades = {for (final building in buildings) building.trade};

      expect(trades.length, expected, reason: 'seed $seed');
    }
  });

  test('a trade with a building lives in it', () {
    final village = VillageLayout.roll(3);
    final expected = village.buildings;

    final houses = [
      for (final building in expected) village.houseOf(building.trade),
    ];

    expect(houses, expected);
  });

  test("a trade with no building lodges in another's, always the same", () {
    final village = VillageLayout.roll(3);
    final built = {for (final b in village.buildings) b.trade};
    final homeless = VillageTrade.values.where((t) => !built.contains(t));
    final expected = [
      for (final t in homeless) VillageLayout.roll(3).houseOf(t),
    ];

    final hosts = [for (final t in homeless) village.houseOf(t)];

    expect(hosts, isNotEmpty);
    expect(hosts, expected);
    expect(hosts, everyElement(isIn(village.buildings)));
  });

  test('lodgers are shared out among the buildings', () {
    final village = VillageLayout.roll(3);
    final built = {for (final b in village.buildings) b.trade};

    final hosts = {
      for (final t in VillageTrade.values)
        if (!built.contains(t)) village.houseOf(t),
    };

    expect(hosts.length, greaterThan(1));
  });

  test('the village has twenty trades', () {
    const expected = 20;

    final trades = VillageTrade.values.length;

    expect(trades, expected);
  });

  test('each building is numbered from zero, none twice', () {
    for (var seed = 0; seed < 50; seed++) {
      final buildings = VillageLayout.roll(seed).buildings;
      final expected = [for (var i = 0; i < buildings.length; i++) i];

      final lots = [for (final b in buildings) b.lot];

      expect(lots, expected, reason: 'seed $seed');
    }
  });

  test('doors are scattered, not lined up along a few streets', () {
    const expected = 25;

    final downs = {
      for (var seed = 0; seed < 100; seed++)
        for (final b in VillageLayout.roll(seed).buildings) b.door.down,
    };

    expect(downs.length, greaterThanOrEqualTo(expected));
  });

  test('no two torches share a tile', () {
    for (var seed = 0; seed < 500; seed++) {
      final torches = VillageLayout.roll(seed).torches;
      final expected = torches.length;

      final tiles = torches.toSet();

      expect(tiles.length, expected, reason: 'seed $seed');
    }
  });

  test('roads join the ones laid before them', () {
    var shared = 0;
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);
      final laid = village.roads.fold(0, (sum, road) => sum + road.length);
      shared += laid - village.lanes.length;
    }
    const expected = 0;

    expect(shared, greaterThan(expected));
  });

  test('buildings stand two tiles clear of each other and the square', () {
    const expected = 2;
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);
      final buildings = village.buildings;

      final gaps = [
        for (final a in buildings) _gap(a.tiles, village.square),
        for (var i = 0; i < buildings.length; i++)
          for (var j = i + 1; j < buildings.length; j++)
            _gap(buildings[i].tiles, buildings[j].tiles),
      ];

      expect(
        gaps,
        everyElement(greaterThanOrEqualTo(expected)),
        reason: 'seed $seed',
      );
    }
  });

  test('no building stands on another or on the square', () {
    const expected = <VillageTile>{};
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);
      final seen = <VillageTile>{};
      final clashes = <VillageTile>{};
      for (final building in village.buildings) {
        for (final tile in building.tiles) {
          if (!seen.add(tile)) clashes.add(tile);
        }
      }

      expect(clashes, expected, reason: 'seed $seed');
      expect(seen.intersection(village.square), expected, reason: 'seed $seed');
    }
  });

  test('every door has a lane to the square', () {
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);
      final ground = {...village.lanes, ...village.square};

      for (final building in village.buildings) {
        expect(
          _reaches(building.door, village.square, ground),
          isTrue,
          reason: 'seed $seed, ${building.trade.name}',
        );
      }
    }
  });

  test('lanes keep off the lots', () {
    const expected = <VillageTile>{};
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);

      final crossed = village.lanes.intersection(_lots(village));

      expect(crossed, expected, reason: 'seed $seed');
    }
  });

  test('trees keep off the lots, the lanes and the square', () {
    const expected = <VillageTile>{};
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);
      final kept = {..._lots(village), ...village.lanes, ...village.square};

      final misplaced = village.trees.map((tree) => tree.tile).toSet()
        ..retainAll(kept);

      expect(misplaced, expected, reason: 'seed $seed');
    }
  });

  test('each road runs step by step from a door to the square', () {
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);
      final doors = {for (final b in village.buildings) b.door};

      for (final road in village.roads) {
        final steps = [
          for (var i = 1; i < road.length; i++)
            road[i - 1].neighbours.contains(road[i]),
        ];

        expect(doors, contains(road.first), reason: 'seed $seed');
        expect(village.square, contains(road.last), reason: 'seed $seed');
        expect(steps, everyElement(isTrue), reason: 'seed $seed');
      }
    }
  });

  test('torches stand by every door and at the square, off lots and roads', () {
    const expected = <VillageTile>{};
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);

      final misplaced = village.torches.toSet()
        ..retainAll({..._lots(village), ...village.lanes});
      final unlit = [
        for (final b in village.buildings)
          if (!b.door.neighbours.any(village.torches.contains)) b.trade,
      ];

      expect(misplaced, expected, reason: 'seed $seed');
      expect(unlit, isEmpty, reason: 'seed $seed');
      expect(
        village.torches.length,
        village.buildings.length + VillageLayout.squareTorches,
        reason: 'seed $seed',
      );
    }
  });

  test('trees keep off the torches', () {
    const expected = <VillageTile>{};
    for (var seed = 0; seed < 50; seed++) {
      final village = VillageLayout.roll(seed);

      final misplaced = village.trees.map((tree) => tree.tile).toSet()
        ..retainAll(village.torches);

      expect(misplaced, expected, reason: 'seed $seed');
    }
  });

  test('a session keeps its trade in a village', () {
    final expected = tradeOf(7, '3');

    final again = tradeOf(7, '3');

    expect(again, expected);
  });

  test('sessions are spread over every trade', () {
    final expected = VillageTrade.values.toSet();

    final trades = {for (var id = 0; id < 60; id++) tradeOf(7, '$id')};

    expect(trades, expected);
  });
}

/// Whether [from] reaches [to] over [ground], one side-by-side step at a time.
bool _reaches(VillageTile from, Set<VillageTile> to, Set<VillageTile> ground) {
  final seen = {from};
  final frontier = [from];
  while (frontier.isNotEmpty) {
    final tile = frontier.removeLast();
    if (to.contains(tile)) return true;
    for (final next in tile.neighbours) {
      if (ground.contains(next) && seen.add(next)) frontier.add(next);
    }
  }
  return false;
}
