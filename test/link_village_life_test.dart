import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_village_layout.dart';
import 'package:orthanc/link_village_life.dart';
import 'package:orthanc/program_status.dart';

final _layout = VillageLayout.roll(7);
final _routes = VillageRoutes(_layout);
const _trade = VillageTrade.smith;
const _second = 1.0;

/// The most seconds a test waits for a villager to set out or come home.
const _patience = 200;

VillagerWalk _walker() => VillagerWalk(home: _routes.home(_trade));

/// [walker] moved on [seconds], a second at a time, in [state].
List<Offset> _walk(
  VillagerWalk walker,
  ProgramState state,
  double seconds,
  Random random,
) => [
  for (var t = 0.0; t < seconds; t += _second)
    (walker..advance(
          _second,
          state: state,
          trade: _trade,
          routes: _routes,
          random: random,
        ))
        .at,
];

/// Every tile middle a villager may stand on: the roads and the square.
List<Offset> _walkable() => [
  for (final tile in {..._layout.lanes, ..._layout.square})
    Offset(tile.x + .5, tile.y + .5),
];

void main() {
  test('a working villager runs an errand to the well, then comes home', () {
    final expected = _routes.home(_trade);
    final walker = _walker();

    final steps = _walk(walker, ProgramState.working, 300, Random(1));
    final farthest = steps.map((at) => (at - expected).distance).reduce(max);
    for (var t = 0; t < _patience && walker.walking; t++) {
      walker.advance(
        _second,
        state: ProgramState.working,
        trade: _trade,
        routes: _routes,
        random: Random(1),
      );
    }

    expect(farthest, greaterThan(2));
    expect(walker.at, expected);
  });

  test("a trade with no building is at home at its host's door", () {
    final built = {for (final b in _layout.buildings) b.trade};
    final homeless = VillageTrade.values.firstWhere((t) => !built.contains(t));
    final expected = _routes.home(_layout.houseOf(homeless).trade);

    final home = _routes.home(homeless);

    expect(home, expected);
  });

  test("a lodger strolls to a door other than its host's", () {
    const expected = <int>[];
    final built = {for (final b in _layout.buildings) b.trade};
    final homeless = VillageTrade.values.firstWhere((t) => !built.contains(t));
    final host = _layout.houseOf(homeless).trade;
    final otherDoors = [
      for (final trade in built)
        if (trade != host) _routes.home(trade),
    ];

    final stayedIn = [
      for (var seed = 0; seed < 50; seed++)
        if (!_routes.stroll(homeless, Random(seed)).any(otherDoors.contains))
          seed,
    ];

    expect(stayedIn, expected);
  });

  test('a done villager strolls off from its door', () {
    final expected = greaterThan(2);
    final walker = _walker();

    final steps = _walk(walker, ProgramState.done, 60, Random(2));
    final farthest = steps
        .map((at) => (at - _routes.home(_trade)).distance)
        .reduce(max);

    expect(farthest, expected);
  });

  test(
    'a walking villager keeps within a tile of the roads and the square',
    () {
      const expected = <Offset>[];
      final walkable = _walkable();
      final walker = _walker();

      final steps = _walk(walker, ProgramState.done, 120, Random(3));
      final astray = [
        for (final at in steps)
          if (walkable.every((tile) => (tile - at).distance > 1.2)) at,
      ];

      expect(astray, expected);
    },
  );

  test('a blocked villager stops where it stands', () {
    final walker = _walker();
    _walk(walker, ProgramState.done, 20, Random(2));
    final expected = walker.at;

    _walk(walker, ProgramState.blocked, 10, Random(2));

    expect(walker.at, expected);
  });

  test('a villager rests at home, not walking, between outings', () {
    const expected = false;

    final walker = _walker();

    expect(walker.walking, expected);
  });

  test('a working villager rests at its door its least rest at least', () {
    const expected = (walking: false, atHome: true);
    final walker = _walker();

    _walk(walker, ProgramState.working, 19, Random(4));

    expect((
      walking: walker.walking,
      atHome: walker.at == walker.home,
    ), expected);
  });

  test('a done villager sets out within its longest rest', () {
    const expected = true;
    final walker = _walker();

    var setOut = false;
    for (var t = 0; t < 9 && !setOut; t++) {
      _walk(walker, ProgramState.done, 1, Random(5 + t));
      setOut = walker.walking;
    }

    expect(setOut, expected);
  });

  for (final state in [ProgramState.error, ProgramState.idle]) {
    test('a villager stops while ${state.name}, and walks on after', () {
      const expected = (stood: true, walkedOn: true);
      final walker = _walker();
      for (var t = 0; t < _patience && !walker.walking; t++) {
        _walk(walker, ProgramState.done, 1, Random(6));
      }
      final stoppedAt = walker.at;

      _walk(walker, state, 5, Random(6));
      final stood = walker.at == stoppedAt;
      _walk(walker, ProgramState.done, 2, Random(6));

      expect((stood: stood, walkedOn: walker.at != stoppedAt), expected);
    });
  }

  test('a villager at home steps over when its home moves', () {
    const expected = Offset(3, 4);
    final walker = _walker();

    walker.moveHome(expected);

    expect(walker.at, expected);
  });

  test('a villager out walking comes back to its new home', () {
    final walker = _walker();
    for (var t = 0; t < _patience && !walker.walking; t++) {
      _walk(walker, ProgramState.working, 1, Random(7));
    }
    final expected = walker.home + const Offset(.9, 0);

    walker.moveHome(expected);
    for (var t = 0; t < _patience && walker.walking; t++) {
      _walk(walker, ProgramState.working, 1, Random(7));
    }

    expect(walker.at, expected);
  });
}
