import 'dart:math';
import 'dart:ui';

import 'link_village_layout.dart';
import 'program_status.dart';

/// Where villagers may go, in ground tiles: each building's door, its road
/// to the square, and the spot beside the well. A trade with no building of
/// its own goes from the one it lodges in.
class VillageRoutes {
  VillageRoutes(VillageLayout layout)
    : _layout = layout,
      _roads = {
        for (final (i, b) in layout.buildings.indexed)
          b.trade: [for (final tile in layout.roads[i]) _middleOf(tile)],
      };

  /// Where a villager stands to draw water: just in front of the well.
  static const _wellSpot = Offset(
    VillageLayout.centre * 1.0,
    VillageLayout.centre + 1.2,
  );

  final VillageLayout _layout;

  /// From its door to the square, for each building, by its trade.
  final Map<VillageTrade, List<Offset>> _roads;

  /// Where a villager of [trade] stands when at home: before its door.
  Offset home(VillageTrade trade) => _roadFrom(trade).first;

  /// Down [trade]'s road to the well, and back up it to the door.
  List<Offset> errand(VillageTrade trade) {
    final road = _roadFrom(trade);
    return [...road, _wellSpot, ...road.reversed];
  }

  /// Down [trade]'s road, up another building's to its door, and back again.
  List<Offset> stroll(VillageTrade trade, Random random) {
    final others = [..._roads.keys]..remove(_layout.houseOf(trade).trade);
    final other = _roads[others[random.nextInt(others.length)]]!;
    final road = _roadFrom(trade);
    return [...road, ...other.reversed, ...other, ...road.reversed];
  }

  List<Offset> _roadFrom(VillageTrade trade) =>
      _roads[_layout.houseOf(trade).trade]!;

  static Offset _middleOf(VillageTile tile) =>
      Offset(tile.x + _half, tile.y + _half);

  static const _half = .5;
}

/// Where one villager is and where it is headed, in ground tiles.
///
/// At home it rests a while, then goes out: on an errand to the well while
/// working, on a stroll once done. Blocked, failed or idle, it stops where
/// it stands, and walks on when its session does.
class VillagerWalk {
  VillagerWalk({required Offset home}) : _home = home, at = home;

  /// Tiles walked per second.
  static const speed = 1.5;

  /// How long a working villager stays at its trade between errands, and a
  /// done one at its door between strolls, in seconds: the least, then how
  /// much longer it may be.
  static const _workRest = (min: 20.0, spread: 25.0);
  static const _idleRest = (min: 3.0, spread: 5.0);

  /// Before its door, beside any others of its house.
  Offset get home => _home;
  Offset _home;
  Offset at;

  /// The road ahead; once it runs out, the villager walks on to [home].
  final _path = <Offset>[];
  var _out = false;
  double? _rest;

  bool get walking => _out;

  /// Moves its home to [to], as when a housemate comes or goes:
  /// a villager standing at home steps over with it.
  void moveHome(Offset to) {
    if (!walking && at == _home) at = to;
    _home = to;
  }

  /// Moves on by [seconds] as a villager of [trade] whose session is in
  /// [state].
  void advance(
    double seconds, {
    required ProgramState state,
    required VillageTrade trade,
    required VillageRoutes routes,
    required Random random,
  }) {
    if (!_goesOn(state)) return;
    if (walking) {
      _step(seconds * speed);
      return;
    }
    final rest = _rest ??= _restFor(state, random);
    if (rest > seconds) {
      _rest = rest - seconds;
      return;
    }
    _rest = null;
    _out = true;
    _path.addAll(
      state == ProgramState.working
          ? routes.errand(trade)
          : routes.stroll(trade, random),
    );
  }

  static bool _goesOn(ProgramState state) =>
      state == ProgramState.working || state == ProgramState.done;

  static double _restFor(ProgramState state, Random random) {
    final rest = state == ProgramState.working ? _workRest : _idleRest;
    return rest.min + random.nextDouble() * rest.spread;
  }

  /// Walks [distance] tiles along the path, turning at each waypoint, and
  /// on to [home] once the path runs out.
  void _step(double distance) {
    var left = distance;
    while (left > 0 && walking) {
      final next = _path.isEmpty ? _home : _path.first;
      final gap = (next - at).distance;
      if (gap > left) {
        at += (next - at) / gap * left;
        return;
      }
      at = next;
      left -= gap;
      if (_path.isEmpty) {
        _out = false;
      } else {
        _path.removeAt(0);
      }
    }
  }
}
