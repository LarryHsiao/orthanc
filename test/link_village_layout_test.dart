import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_village_layout.dart';

/// Every tile a building stands on.
Set<VillageTile> _lots(VillageLayout village) => {
  for (final building in village.buildings) ...building.tiles,
};

/// How many doors open behind the square's top, level with it, and past
/// its foot, in half tiles down the screen.
({int behind, int beside, int before}) _rowsOf(VillageLayout village) {
  final downs = [for (final b in village.buildings) b.door.down];
  final (top, foot) = (-4, 4);
  return (
    behind: downs.where((d) => d < top).length,
    beside: downs.where((d) => d >= top && d <= foot).length,
    before: downs.where((d) => d > foot).length,
  );
}

/// Each row's lot numbers, read left to right, the rows back to front.
List<List<int>> _lotsByRow(VillageLayout village) {
  final rows = <int, List<VillageBuilding>>{};
  for (final b in village.buildings) {
    rows.putIfAbsent(b.row, () => []).add(b);
  }
  return [
    for (final row in (rows.keys.toList()..sort()))
      [
        for (final b
            in rows[row]!..sort((a, b) => a.origin.across - b.origin.across))
          b.lot,
      ],
  ];
}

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

  test('each trade has one building', () {
    final expected = VillageTrade.values.toSet();

    final trades = [
      for (final building in VillageLayout.roll(3).buildings) building.trade,
    ];

    expect(trades.toSet(), expected);
    expect(trades.length, expected.length);
  });

  test('the village has twenty trades', () {
    const expected = 20;

    final trades = VillageTrade.values.length;

    expect(trades, expected);
  });

  test('ten buildings stand behind the square, six beside it, four before', () {
    const expected = (behind: 10, beside: 6, before: 4);

    final rows = [
      for (var seed = 0; seed < 50; seed++) _rowsOf(VillageLayout.roll(seed)),
    ];

    expect(rows, everyElement(expected));
  });

  test('each row numbers its lots from the left, one after another', () {
    final expected = [
      [0, 1, 2, 3, 4, 5],
      [0, 1, 2, 3],
      [0, 1, 2, 3, 4, 5],
      [0, 1, 2, 3],
    ];

    final rows = [
      for (var seed = 0; seed < 50; seed++)
        _lotsByRow(VillageLayout.roll(seed)),
    ];

    expect(rows, everyElement(expected));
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
