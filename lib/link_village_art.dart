import 'dart:math';
import 'dart:ui';

import 'link_village_layout.dart';
import 'link_village_crafts.dart';
import 'link_village_paint.dart';

/// The width of one ground tile on screen at full size, in pixels.
const _tileWidth = 44.0;

/// The height of one ground tile on screen at full size, in pixels.
const _tileHeight = 22.0;

/// The point at ground position ([x], [y]), in tiles, relative to the
/// square's middle, at full size.
Offset villageIso(double x, double y) {
  const centre = VillageLayout.centre;
  return Offset(
    (x - y) * _tileWidth / 2,
    (x + y - 2 * centre) * _tileHeight / 2,
  );
}

/// The middle of [tile] on the ground.
Offset villageTileMiddle(VillageTile tile) =>
    villageIso(tile.x + _half, tile.y + _half);

const _half = .5;

/// Each trade's wall height.
const _heights = {
  VillageTrade.smith: 34.0,
  VillageTrade.merchant: 36.0,
  VillageTrade.mage: 66.0,
  VillageTrade.healer: 30.0,
  VillageTrade.scribe: 40.0,
  VillageTrade.guard: 52.0,
  VillageTrade.innkeeper: 38.0,
  VillageTrade.baker: 32.0,
  VillageTrade.farmer: 36.0,
  VillageTrade.hunter: 34.0,
  VillageTrade.fisher: 30.0,
  VillageTrade.miner: 28.0,
  VillageTrade.carpenter: 34.0,
  VillageTrade.tailor: 32.0,
  VillageTrade.brewer: 36.0,
  VillageTrade.potter: 30.0,
  VillageTrade.priest: 46.0,
  VillageTrade.shepherd: 30.0,
  VillageTrade.beekeeper: 28.0,
  VillageTrade.stablemaster: 38.0,
};

const _roofs = {
  VillageTrade.smith: Color(0xFF5A2E22),
  VillageTrade.merchant: Color(0xFF4E3A1E),
  VillageTrade.mage: Color(0xFF2A2250),
  VillageTrade.healer: Color(0xFF2C4A2A),
  VillageTrade.scribe: Color(0xFF3E3A34),
  VillageTrade.guard: Color(0xFF2A2A30),
  VillageTrade.innkeeper: Color(0xFF5E3A1C),
  VillageTrade.baker: Color(0xFF6A4A2A),
  VillageTrade.farmer: Color(0xFF4A3A16),
  VillageTrade.hunter: Color(0xFF3A2A1A),
  VillageTrade.fisher: Color(0xFF26404A),
  VillageTrade.miner: Color(0xFF3A3632),
  VillageTrade.carpenter: Color(0xFF4E3220),
  VillageTrade.tailor: Color(0xFF4A2A40),
  VillageTrade.brewer: Color(0xFF3E2A18),
  VillageTrade.potter: Color(0xFF6A3A24),
  VillageTrade.priest: Color(0xFF34343C),
  VillageTrade.shepherd: Color(0xFF4A4A36),
  VillageTrade.beekeeper: Color(0xFF5A4A18),
  VillageTrade.stablemaster: Color(0xFF42301E),
};

/// What a timber house wears over its front: an awning over a window, a
/// porch over the door, or both.
enum VillageFront { awning, porch, both }

/// Laid over a building whose lights are out.
const _unlit = Color(0xB0080706);

/// The dark the village stands in.
const _night = Color(0xFF0D0F0C);

/// How the village's pieces are drawn, in pixels at full size around the
/// square's middle — a dark-fantasy hamlet at night, in its own earthen
/// colours rather than the terminal's, as a painting keeps its own.
abstract final class VillageArt {
  /// [building] and what stands about it, whichever kind it is.
  static void building(Canvas canvas, VillageBuilding building) {
    switch (building.trade) {
      case VillageTrade.mage:
        _Tower.paint(canvas, building);
      case VillageTrade.guard:
        _Watchtower.paint(canvas, building);
      case VillageTrade.smith ||
          VillageTrade.merchant ||
          VillageTrade.healer ||
          VillageTrade.scribe ||
          VillageTrade.innkeeper ||
          VillageTrade.baker ||
          VillageTrade.farmer ||
          VillageTrade.hunter ||
          VillageTrade.fisher ||
          VillageTrade.miner ||
          VillageTrade.carpenter ||
          VillageTrade.tailor ||
          VillageTrade.brewer ||
          VillageTrade.potter ||
          VillageTrade.priest ||
          VillageTrade.shepherd ||
          VillageTrade.beekeeper ||
          VillageTrade.stablemaster:
        _House.paint(canvas, building);
    }
  }

  /// What timber house [building] wears over its front: neighbours in a
  /// row never alike, since its lot's place in the row picks it.
  static VillageFront frontOf(VillageBuilding building) =>
      VillageFront.values[building.lot % VillageFront.values.length];

  /// How far a torch's light reaches at [clock] seconds: two flickers of
  /// different speeds, each torch [torch] out of step with the next.
  static double torchLight({required double clock, required int torch}) =>
      _torchReach +
      sin(clock * _flickerFast + torch * _flickerSpread) * _flickerDeep +
      sin(clock * _flickerSlow + torch * _flickerSpread * 2) * _flickerShallow;

  static const _torchReach = 22.0;
  static const _flickerFast = 9.0;
  static const _flickerSlow = 23.0;
  static const _flickerSpread = 1.7;
  static const _flickerDeep = 2.5;
  static const _flickerShallow = 1.2;

  /// Smoke rising from [building]'s chimney, or from its roof's peak where
  /// it has none: a thin wisp, or a thick dark plume when [heavy].
  static void smoke(
    Canvas canvas,
    VillageBuilding building,
    double clock, {
    required bool heavy,
  }) => _Smoke.paint(canvas, _chimneyOf(building), clock, heavy: heavy);

  /// [building] with its lights out: its walls, windows and door darkened.
  ///
  /// The watchtower is an open frame with no walls to darken; its smoke
  /// alone tells of the failure.
  static void darken(Canvas canvas, VillageBuilding building) {
    final height = _heights[building.trade]!;
    if (building.trade == VillageTrade.guard) return;
    if (building.trade == VillageTrade.mage) {
      _Tower.darken(canvas, building, height);
      return;
    }
    final (_, right, front, left) = _corners(building);
    canvas.drawPath(
      polygon([
        left,
        front,
        right,
        _up(right, height),
        _up(front, height),
        _up(left, height),
      ]),
      fill(_unlit),
    );
  }

  /// [count] goods piled beside [building]'s door, four to a layer.
  static void pile(Canvas canvas, VillageBuilding building, int count) {
    final door = building.door;
    for (var k = 0; k < count; k++) {
      final spot = villageIso(
        door.x + _pileFrom + (k % _pileLayer) * _pileStep,
        door.y + _pileBack,
      ).translate(0, -(k ~/ _pileLayer) * _pileRise);
      final neck = spot.translate(0, -_sackSize);
      canvas
        ..drawCircle(
          spot.translate(0, -_sackSize / 2),
          _sackSize / 2,
          fill(_sack),
        )
        ..drawLine(
          neck.translate(-1, 0),
          neck.translate(1, 0),
          stroke(_sackTie, 1),
        );
    }
  }

  static const _pileFrom = .62;
  static const _pileStep = .17;
  static const _pileBack = .15;
  static const _pileLayer = 4;
  static const _pileRise = 4.0;
  static const _sackSize = 6.0;
  static const _sack = Color(0xFFA08458);
  static const _sackTie = Color(0xFF4A3420);

  /// Where smoke leaves [b].
  static Offset _chimneyOf(VillageBuilding b) {
    final height = _heights[b.trade]!;
    if (b.trade == VillageTrade.mage) {
      final foot = villageIso(b.origin.x + 1.0, b.origin.y + 1.0);
      return _up(foot, height + _Tower._coneHeight);
    }
    if (b.trade == VillageTrade.guard) {
      final (back, _, front, _) = _corners(b);
      return _up(
        Offset.lerp(back, front, _half)!,
        height + _Watchtower._roofRise,
      );
    }
    return _House.chimneyTop(b);
  }

  /// What a trade keeps before its door.
  static void yard(Canvas canvas, VillageBuilding building) =>
      _Yard.paint(canvas, building);

  static void tree(Canvas canvas, VillageTree tree, int seed) =>
      _Trees.paint(canvas, tree, seed);

  static void torch(Canvas canvas, VillageTile tile) =>
      _Props.torch(canvas, villageTileMiddle(tile));

  /// The well at the square's middle.
  static void well(Canvas canvas) =>
      _Props.well(canvas, villageIso(_wellAt, _wellAt));

  static const _wellAt = VillageLayout.centre * 1.0;

  /// The ground under everything: grass, the cobbled square, the roads.
  /// Drawn once per size and kept, since it never moves.
  static void ground(
    Canvas canvas,
    VillageLayout layout,
    int seed,
    Rect scene,
  ) => _Ground.paint(canvas, layout, seed, scene);
}

/// A value in [0, 1) that is the same for one seed and tile on every run.
double _noise(int seed, int x, int y) {
  var hash = (0x811c9dc5 ^ seed) & 0xffffffff;
  for (final value in [x, y]) {
    hash = ((hash ^ (value & 0xffff)) * 0x01000193) & 0xffffffff;
    hash = ((hash ^ (hash >> 13)) * 0x5bd1e995) & 0xffffffff;
  }
  return hash / 0x100000000;
}

Offset _up(Offset point, double height) => point.translate(0, -height);

/// A point on a wall: [u] of the way along its foot from [from] to [to],
/// [v] of the way up its [height].
Offset _onFace(Offset from, Offset to, double height, double u, double v) =>
    _up(Offset.lerp(from, to, u)!, height * v);

/// The rectangle on a wall between [u0] and [u1] along and [v0] and [v1]
/// up.
Path _faceQuad(
  Offset from,
  Offset to,
  double height,
  (double, double) along,
  (double, double) upward,
) {
  final (u0, u1) = along;
  final (v0, v1) = upward;
  return polygon([
    _onFace(from, to, height, u0, v0),
    _onFace(from, to, height, u1, v0),
    _onFace(from, to, height, u1, v1),
    _onFace(from, to, height, u0, v1),
  ]);
}

void _faceLine(
  Canvas canvas,
  Offset from,
  Offset to,
  double height,
  Offset start,
  Offset end,
  Paint paint,
) => canvas.drawLine(
  _onFace(from, to, height, start.dx, start.dy),
  _onFace(from, to, height, end.dx, end.dy),
  paint,
);

Color _darker(Color colour, double share) =>
    Color.lerp(colour, const Color(0xFF000000), share)!;

Color _lighter(Color colour, double share) =>
    Color.lerp(colour, const Color(0xFFFFFFFF), share)!;

/// The four corners of a building's foot: back, right, front, left.
(Offset, Offset, Offset, Offset) _corners(VillageBuilding b) {
  final o = b.origin;
  final (w, d) = (b.trade.width, b.trade.depth);
  return (
    villageIso(o.x * 1.0, o.y * 1.0),
    villageIso((o.x + w) * 1.0, o.y * 1.0),
    villageIso((o.x + w) * 1.0, (o.y + d) * 1.0),
    villageIso(o.x * 1.0, (o.y + d) * 1.0),
  );
}

/// One tile's step outward from a wall on the x side, and from one on the y
/// side, on screen.
final _alongX = villageIso(1, 0) - villageIso(0, 0);
final _alongY = villageIso(0, 1) - villageIso(0, 0);

/// Striped cloth slanting out from a wall over a window, with a scalloped
/// hem and a bracket at each end.
abstract final class _Awning {
  /// How far it reaches out, in tiles; how wide it is either side of the
  /// window's middle, as a share of the wall; where on the wall it is hung.
  static const _reach = .5;
  static const _halfWidth = .15;
  static const _hung = .93;
  static const _bracketFoot = .78;

  /// How far its outer edge sags below where it is hung, and its hem's.
  static const _sag = 6.0;
  static const _hem = 2.5;
  static const _stripes = 4;
  static const _cloth = Color(0xFFD8CBB0);
  static const _bracket = Color(0xFF2A1E14);

  /// The dyed stripes, one picked for each trade.
  static const _dyes = [
    Color(0xFF9A2A2A),
    Color(0xFF2E6A3A),
    Color(0xFF2A4A8A),
    Color(0xFFB0802A),
    Color(0xFF6A2A6A),
    Color(0xFF2A7A7A),
  ];

  static Color dyeOf(VillageTrade trade) => _dyes[trade.index % _dyes.length];

  /// Over the window [u] of the way along the wall from one corner to the
  /// other, reaching out along [outward].
  static void paint(
    Canvas canvas,
    (Offset, Offset, double) window,
    double wall,
    Color colour,
    Offset outward,
  ) {
    final (from, to, u) = window;
    final out = outward * _reach + const Offset(0, _sag);
    Offset hung(double at) => _onFace(from, to, wall, at, _hung);
    final step = 2 * _halfWidth / _stripes;
    for (var k = 0; k < _stripes; k++) {
      final (a, b) = (
        hung(u - _halfWidth + k * step),
        hung(u - _halfWidth + (k + 1) * step),
      );
      final stripe = fill(k.isEven ? colour : _cloth);
      canvas
        ..drawPath(polygon([a, b, b + out, a + out]), stripe)
        ..drawPath(
          polygon([
            a + out,
            b + out,
            Offset.lerp(a, b, _half)! + out + const Offset(0, _hem),
          ]),
          stripe,
        );
    }
    for (final end in [u - _halfWidth, u + _halfWidth]) {
      canvas.drawLine(
        _onFace(from, to, wall, end, _bracketFoot),
        hung(end) + out,
        stroke(_bracket, 1),
      );
    }
  }
}

/// A lean-to roof on two posts before the door, over a stone step.
abstract final class _Porch {
  /// How far it reaches out, in tiles; the share of the wall it spans; how
  /// high on the wall its roof is hung, and how far its front edge drops.
  static const _reach = .35;
  static const _span = (.3, .7);
  static const _hung = .6;
  static const _drop = 4.0;

  /// The step's span along the wall, its reach and its height.
  static const _stepSpan = (.36, .64);
  static const _stepReach = .25;
  static const _stepHeight = 3.5;

  static const _post = Color(0xFF2E2218);
  static const _stepTop = Color(0xFF5A5650);
  static const _stepFace = Color(0xFF3E3B37);

  /// Before the door in the middle of the wall from one corner to the
  /// other.
  static void paint(
    Canvas canvas,
    (Offset, Offset) wallFoot,
    double wall,
    Color colour,
  ) {
    final (from, to) = wallFoot;
    _step(canvas, from, to);
    final out = _alongY * _reach;
    final (u0, u1) = _span;
    final back = [
      for (final u in [u0, u1]) _onFace(from, to, wall, u, _hung),
    ];
    final front = [for (final b in back) b + out + const Offset(0, _drop)];
    for (final (i, u) in [u0, u1].indexed) {
      final ground =
          _onFace(from, to, wall, u, 0) +
          out +
          const Offset(0, _House._footing);
      canvas.drawLine(front[i], ground, stroke(_post, 1.5));
    }
    canvas
      ..drawPath(polygon([back[0], back[1], front[1], front[0]]), fill(colour))
      ..drawLine(front[0], front[1], stroke(_darker(colour, .4), 2));
  }

  /// A stone slab at the door's foot, halfway down to the ground.
  static void _step(Canvas canvas, Offset from, Offset to) {
    final (u0, u1) = _stepSpan;
    const down = Offset(0, _stepHeight);
    final out = _alongY * _stepReach;
    final (a, b) = (
      _onFace(from, to, 0, u0, 0) + down,
      _onFace(from, to, 0, u1, 0) + down,
    );
    canvas
      ..drawPath(polygon([a, b, b + out, a + out]), fill(_stepTop))
      ..drawPath(
        polygon([a + out, b + out, b + out + down, a + out + down]),
        fill(_stepFace),
      );
  }
}

/// A timber-framed house: a stone footing, plaster walls crossed by beams,
/// a door, lit lattice windows, a shingled gable roof and a chimney.
abstract final class _House {
  static const _footing = 7.0;
  static const _stone = Color(0xFF4A4744);
  static const _stoneSide = Color(0xFF36332F);
  static const _plaster = Color(0xFF8A7F6C);
  static const _plasterSide = Color(0xFF655C4E);
  static const _timber = Color(0xFF2E2218);
  static const _doorWood = Color(0xFF2A1A10);
  static const _doorEdge = Color(0xFF140C08);
  static const _knob = Color(0xFFC9A050);
  static const _windowLight = Color(0xFFFFBE5A);
  static const _gable = Color(0xFF5A5046);
  static const _ridge = Color(0xFF1A120C);
  static const _chimney = Color(0xFF3E3936);
  static const _seam = Color(0x59000000);

  static void paint(Canvas canvas, VillageBuilding b) {
    final (back, right, front, left) = _corners(b);
    final height = _heights[b.trade]!;
    _footingOf(canvas, front, right, left);
    final (l1, f1, r1) = (
      _up(left, _footing),
      _up(front, _footing),
      _up(right, _footing),
    );
    final wall = height - _footing;
    canvas
      ..drawPath(
        polygon([l1, f1, _up(f1, wall), _up(l1, wall)]),
        fill(_plaster),
      )
      ..drawPath(
        polygon([f1, r1, _up(r1, wall), _up(f1, wall)]),
        fill(_plasterSide),
      );
    _frame(canvas, [(l1, f1), (f1, r1)], wall);
    _door(canvas, l1, f1, wall);
    _windows(canvas, [(l1, f1, .16), (f1, r1, .5)], wall);
    _roof(canvas, b, (back, right, front, left), height);
    _front(canvas, b, (l1, f1, r1), wall);
  }

  /// The awning, the porch or both, by [VillageArt.frontOf]: an awning
  /// alone shades the side window, beside a porch the one by the door.
  static void _front(
    Canvas canvas,
    VillageBuilding b,
    (Offset, Offset, Offset) foot,
    double wall,
  ) {
    final (left, front, right) = foot;
    final colour = _roofs[b.trade]!;
    final dye = _Awning.dyeOf(b.trade);
    switch (VillageArt.frontOf(b)) {
      case VillageFront.awning:
        _Awning.paint(canvas, (front, right, .5), wall, dye, _alongX);
      case VillageFront.porch:
        _Porch.paint(canvas, (left, front), wall, colour);
      case VillageFront.both:
        _Awning.paint(canvas, (left, front, .15), wall, dye, _alongY);
        _Porch.paint(canvas, (left, front), wall, colour);
    }
  }

  static void _footingOf(
    Canvas canvas,
    Offset front,
    Offset right,
    Offset left,
  ) {
    canvas
      ..drawPath(
        polygon([left, front, _up(front, _footing), _up(left, _footing)]),
        fill(_stone),
      )
      ..drawPath(
        polygon([front, right, _up(right, _footing), _up(front, _footing)]),
        fill(_stoneSide),
      );
    _joints(canvas, [(left, front), (front, right)]);
  }

  /// Upright joints between the footing's stones, along each wall.
  static void _joints(Canvas canvas, List<(Offset, Offset)> walls) {
    const joint = .16;
    final seam = stroke(_seam, 1);
    for (final (from, to) in walls) {
      for (var u = joint / 2; u < 1; u += joint) {
        final (foot, head) = (Offset(u, 0), Offset(u, 1));
        _faceLine(canvas, from, to, _footing, foot, head, seam);
      }
    }
  }

  /// Corner posts, a rail at mid-height and at the top, a middle post and
  /// two braces, on each wall facing the viewer.
  static void _frame(Canvas canvas, List<(Offset, Offset)> walls, double wall) {
    const beams = [
      (Offset(0, 0), Offset(0, 1)),
      (Offset(1, 0), Offset(1, 1)),
      (Offset(0, .5), Offset(1, .5)),
      (Offset(0, 1), Offset(1, 1)),
      (Offset(.5, 0), Offset(.5, 1)),
      (Offset(0, 0), Offset(.5, .5)),
      (Offset(1, 0), Offset(.5, .5)),
    ];
    final timber = stroke(_timber, 2);
    for (final (from, to) in walls) {
      for (final (start, end) in beams) {
        _faceLine(canvas, from, to, wall, start, end, timber);
      }
    }
  }

  static void _door(Canvas canvas, Offset from, Offset to, double wall) {
    final door = _faceQuad(from, to, wall, (.38, .62), (0, .46));
    canvas
      ..drawPath(door, fill(_doorWood))
      ..drawPath(door, stroke(_doorEdge, 1))
      ..drawRect(
        _onFace(from, to, wall, .58, .22) & const Size.square(1.5),
        fill(_knob),
      );
  }

  /// A lit window centred [u] of the way along each wall, crossed by
  /// mullions.
  static void _windows(
    Canvas canvas,
    List<(Offset, Offset, double)> walls,
    double wall,
  ) {
    const halfWidth = .09;
    final (bottom, top, middle) = (.58, .84, .71);
    final timber = stroke(_timber, 1);
    for (final (from, to, u) in walls) {
      final pane = _faceQuad(
        from,
        to,
        wall,
        (u - halfWidth, u + halfWidth),
        (bottom, top),
      );
      canvas
        ..drawPath(pane, fill(_windowLight))
        ..drawPath(pane, timber);
      for (final (start, end) in [
        (Offset(u, bottom), Offset(u, top)),
        (Offset(u - halfWidth, middle), Offset(u + halfWidth, middle)),
      ]) {
        _faceLine(canvas, from, to, wall, start, end, timber);
      }
    }
  }

  /// A gable roof with its ridge running along x, shingled toward the
  /// viewer, and a chimney toward the ridge's nearer end.
  static void _roof(
    Canvas canvas,
    VillageBuilding b,
    (Offset, Offset, Offset, Offset) foot,
    double height,
  ) {
    final (back, right, front, left) = foot;
    final colour = _roofs[b.trade]!;
    final rise = _riseOf(b);
    const eave = Offset(0, 4);
    final (eaveL, eaveF, eaveR, eaveB) = (
      _up(left, height),
      _up(front, height),
      _up(right, height),
      _up(back, height),
    );
    final ridgeL = _up(Offset.lerp(back, left, .5)!, height + rise);
    final ridgeR = _up(Offset.lerp(right, front, .5)!, height + rise);
    canvas
      ..drawPath(
        polygon([eaveR, ridgeR, ridgeL, eaveB]),
        fill(_darker(colour, .3)),
      )
      ..drawPath(
        polygon([eaveL + eave, eaveF + eave, ridgeR, ridgeL]),
        fill(colour),
      );
    _shingles(canvas, (ridgeL, ridgeR), (eaveL + eave, eaveF + eave));
    canvas
      ..drawPath(polygon([eaveF + eave, eaveR, ridgeR]), fill(_gable))
      ..drawLine(ridgeL, ridgeR, stroke(_ridge, 1.5));
    _chimneyAt(canvas, Offset.lerp(ridgeL, ridgeR, _chimneyAlong)!);
  }

  static void _shingles(
    Canvas canvas,
    (Offset, Offset) ridge,
    (Offset, Offset) eaves,
  ) {
    const rows = 5;
    final seam = stroke(_seam, 1);
    for (var k = 1; k < rows; k++) {
      canvas.drawLine(
        Offset.lerp(ridge.$1, eaves.$1, k / rows)!,
        Offset.lerp(ridge.$2, eaves.$2, k / rows)!,
        seam,
      );
    }
  }

  /// How far a house's ridge stands above its walls.
  static double _riseOf(VillageBuilding b) => 16 + b.trade.width * 2.0;

  /// Where along the ridge the chimney stands, from its back end.
  static const _chimneyAlong = .78;
  static const _chimneyTall = 9.0;

  /// The top of [b]'s chimney, where its smoke rises from.
  static Offset chimneyTop(VillageBuilding b) {
    final (back, right, front, left) = _corners(b);
    final top = _heights[b.trade]! + _riseOf(b);
    final ridge = Offset.lerp(
      _up(Offset.lerp(back, left, _half)!, top),
      _up(Offset.lerp(right, front, _half)!, top),
      _chimneyAlong,
    )!;
    return ridge.translate(0, -_chimneyTall);
  }

  static void _chimneyAt(Canvas canvas, Offset at) {
    final stack = Rect.fromLTRB(
      at.dx - 4,
      at.dy - _chimneyTall,
      at.dx + 4,
      at.dy + 4,
    );
    canvas
      ..drawRect(stack, fill(_chimney))
      ..drawRect(stack, stroke(_darker(_chimney, .4), 1));
  }
}

/// The mage's round stone tower, its conical roof, and the crystal that
/// floats above it.
abstract final class _Tower {
  static const _radius = 20.0;
  static const _ringSpacing = 9.0;
  static const _coneHeight = 44.0;
  static const _coneFlare = 4.0;
  static const _crystalAbove = 56.0;
  static const _stoneLit = Color(0xFF5C5852);
  static const _stoneMid = Color(0xFF4A4642);
  static const _stoneShade = Color(0xFF2A2826);
  static const _doorWood = Color(0xFF20140C);
  static const _arcane = Color(0xFFBE96FF);
  static const _crystal = Color(0xFFC8B8FF);
  static const _crystalEdge = Color(0xFF5A48A8);
  static const _ring = Color(0x4D000000);

  static void paint(Canvas canvas, VillageBuilding b) {
    final foot = villageIso(b.origin.x + 1.0, b.origin.y + 1.0);
    final height = _heights[b.trade]!;
    _body(canvas, foot, height);
    _doorAndSlits(canvas, foot);
    _cone(canvas, _up(foot, height), _roofs[b.trade]!);
    _crystalAt(canvas, _up(foot, height + _crystalAbove));
  }

  /// The tower's body darkened, its windows and door with it.
  static void darken(Canvas canvas, VillageBuilding b, double height) {
    final foot = villageIso(b.origin.x + 1.0, b.origin.y + 1.0);
    final top = _up(foot, height);
    canvas
      ..drawRect(
        Rect.fromLTRB(foot.dx - _radius, top.dy, foot.dx + _radius, foot.dy),
        fill(_unlit),
      )
      ..drawOval(_ellipse(foot, _radius), fill(_unlit));
  }

  static Rect _ellipse(Offset centre, double radius) =>
      Rect.fromCenter(center: centre, width: radius * 2, height: radius);

  static void _body(Canvas canvas, Offset foot, double height) {
    final top = _up(foot, height);
    final body = Path()
      ..moveTo(foot.dx - _radius, top.dy)
      ..lineTo(foot.dx - _radius, foot.dy)
      ..arcTo(_ellipse(foot, _radius), pi, -pi, false)
      ..lineTo(foot.dx + _radius, top.dy)
      ..arcTo(_ellipse(top, _radius), 0, -pi, false)
      ..close();
    final shading = Paint()
      ..shader = Gradient.linear(
        foot.translate(-_radius, 0),
        foot.translate(_radius, 0),
        const [_stoneLit, _stoneMid, _stoneShade],
        const [0, .45, 1],
      );
    canvas.drawPath(body, shading);
    final ring = stroke(_ring, 1);
    for (var v = _ringSpacing; v < height; v += _ringSpacing) {
      canvas.drawArc(_ellipse(_up(foot, v), _radius), 0, pi, false, ring);
    }
  }

  /// An arched door at the foot, and two glowing arrow slits up the wall.
  static void _doorAndSlits(Canvas canvas, Offset foot) {
    canvas.drawPath(_arch(foot.translate(-1, 9), 5, 13), fill(_doorWood));
    for (final slit in const [Offset(-9, -29), Offset(6, -45)]) {
      canvas.drawPath(_arch(foot + slit, 2.5, 5), fill(_arcane));
    }
  }

  /// An arched opening [halfWidth] each side of [sill]'s middle and
  /// [height] tall to where the arch begins.
  static Path _arch(Offset sill, double halfWidth, double height) {
    final spring = _up(sill, height);
    return Path()
      ..moveTo(sill.dx - halfWidth, sill.dy)
      ..lineTo(sill.dx - halfWidth, spring.dy)
      ..arcTo(Rect.fromCircle(center: spring, radius: halfWidth), pi, pi, false)
      ..lineTo(sill.dx + halfWidth, sill.dy)
      ..close();
  }

  static void _cone(Canvas canvas, Offset top, Color colour) {
    const radius = _radius + _coneFlare;
    final apex = _up(top, _coneHeight);
    final cone = Path()
      ..moveTo(top.dx - radius, top.dy)
      ..arcTo(_ellipse(top, radius), pi, -pi, false)
      ..lineTo(apex.dx, apex.dy)
      ..close();
    canvas
      ..drawPath(cone, fill(colour))
      ..drawPath(
        polygon([top.translate(-radius, 0), apex, top.translate(-6, 11)]),
        fill(_lighter(colour, .2)),
      );
  }

  static void _crystalAt(Canvas canvas, Offset at) {
    const glowRadius = 22.0;
    final glow = Paint()
      ..shader = Gradient.radial(at, glowRadius, [
        _arcane.withValues(alpha: .55),
        _arcane.withValues(alpha: 0),
      ]);
    final gem = polygon([
      at.translate(0, -7),
      at.translate(4, 0),
      at.translate(0, 7),
      at.translate(-4, 0),
    ]);
    canvas
      ..drawCircle(at, glowRadius, glow)
      ..drawPath(gem, fill(_crystal))
      ..drawPath(gem, stroke(_crystalEdge, 1));
  }
}

/// The guard's timber watchtower: four posts, cross braces, a railed
/// platform with a brazier, and a pointed roof.
abstract final class _Watchtower {
  static const _railing = 8.0;
  static const _roofRise = 30.0;
  static const _roofPosts = 10.0;
  static const _post = Color(0xFF3A2A1A);
  static const _brace = Color(0xFF4A3622);
  static const _rail = Color(0xFF5A4630);
  static const _railSide = Color(0xFF463624);
  static const _fire = Color(0xFFFFA028);

  static void paint(Canvas canvas, VillageBuilding b) {
    final (back, right, front, left) = _corners(b);
    final height = _heights[b.trade]!;
    final post = stroke(_post, 3);
    for (final corner in [back, right, front, left]) {
      canvas.drawLine(corner, _up(corner, height), post);
    }
    _braces(canvas, [(left, front), (front, right)], height);
    canvas
      ..drawPath(
        _faceQuad(left, front, height, (0, 1), (1 - _railing / height, 1)),
        fill(_rail),
      )
      ..drawPath(
        _faceQuad(front, right, height, (0, 1), (1 - _railing / height, 1)),
        fill(_railSide),
      );
    final middle = villageIso(b.origin.x + _half, b.origin.y + _half);
    canvas.drawCircle(_up(middle, height + 4), 3, fill(_fire));
    _roof(canvas, (left, front, right), middle, height, b.trade);
  }

  /// Diagonal braces climbing each wall in three bays.
  static void _braces(
    Canvas canvas,
    List<(Offset, Offset)> walls,
    double height,
  ) {
    const bays = 3;
    final brace = stroke(_brace, 1.5);
    for (final (from, to) in walls) {
      for (var v = 0; v < bays; v++) {
        canvas.drawLine(
          _up(from, height * v / bays),
          _up(to, height * (v + 1) / bays),
          brace,
        );
      }
    }
  }

  static void _roof(
    Canvas canvas,
    (Offset, Offset, Offset) near,
    Offset middle,
    double height,
    VillageTrade trade,
  ) {
    final (left, front, right) = near;
    final post = stroke(_post, 2);
    for (final corner in [left, front, right]) {
      canvas.drawLine(
        _up(corner, height),
        _up(corner, height + _roofPosts),
        post,
      );
    }
    final peak = _up(middle, height + _roofRise);
    final eaves = height + _roofPosts;
    final colour = _roofs[trade]!;
    canvas
      ..drawPath(
        polygon([_up(left, eaves), _up(front, eaves), peak]),
        fill(colour),
      )
      ..drawPath(
        polygon([_up(front, eaves), _up(right, eaves), peak]),
        fill(_darker(colour, .3)),
      );
  }
}

/// What each trade keeps before its door: the smith's forge and anvil, the
/// merchant's stall, the healer's herb rows, the scribe's lantern.
abstract final class _Yard {
  static const _forgeStone = Color(0xFF3A3532);
  static const _forgeFire = Color(0xFFFF7814);
  static const _anvil = Color(0xFF5A5A60);
  static const _anvilFoot = Color(0xFF3E3E44);
  static const _pole = Color(0xFF3A2A1A);
  static const _counter = Color(0xFF5A3E22);
  static const _clothLight = Color(0xFFD8C8A0);
  static const _clothDark = Color(0xFF8A2A22);
  static const _herbLight = Color(0xFF7AA04A);
  static const _herbDark = Color(0xFF5A8A3A);
  static const _lanternLight = Color(0xFFFFD27A);
  static const _lanternPost = Color(0xFF2A2018);

  static void paint(Canvas canvas, VillageBuilding b) {
    Offset at(double dx, double dy) =>
        villageIso(b.door.x + _half + dx, b.door.y + _half + dy);
    switch (b.trade) {
      case VillageTrade.smith:
        _forge(canvas, at(1.1, -.4));
        _anvilAt(canvas, at(-.4, .3));
      case VillageTrade.merchant:
        _stall(canvas, at(1.2, -.2));
        _Props.barrel(canvas, at(-.9, .2));
        _Props.crate(canvas, at(-.5, .7));
      case VillageTrade.healer:
        _herbs(canvas, at);
      case VillageTrade.scribe:
        _Props.crate(canvas, at(1, .1));
        _lantern(canvas, at(-.9, 0));
      case VillageTrade.mage || VillageTrade.guard:
        break;
      case VillageTrade.innkeeper ||
          VillageTrade.baker ||
          VillageTrade.farmer ||
          VillageTrade.hunter ||
          VillageTrade.fisher ||
          VillageTrade.miner ||
          VillageTrade.carpenter ||
          VillageTrade.tailor ||
          VillageTrade.brewer ||
          VillageTrade.potter ||
          VillageTrade.priest ||
          VillageTrade.shepherd ||
          VillageTrade.beekeeper ||
          VillageTrade.stablemaster:
        VillageCrafts.yard(canvas, b.trade, at);
    }
  }

  static void _forge(Canvas canvas, Offset at) {
    canvas
      ..drawPath(
        polygon([
          at.translate(-9, 0),
          at.translate(9, 0),
          at.translate(7, -9),
          at.translate(-7, -9),
        ]),
        fill(_forgeStone),
      )
      ..drawRect(Rect.fromLTWH(at.dx - 6, at.dy - 12, 12, 3), fill(_forgeFire));
  }

  static void _anvilAt(Canvas canvas, Offset at) {
    canvas
      ..drawPath(
        polygon([
          at.translate(-6, -5),
          at.translate(7, -5),
          at.translate(4, -2),
          at.translate(-3, -2),
        ]),
        fill(_anvil),
      )
      ..drawRect(Rect.fromLTWH(at.dx - 2, at.dy - 2, 4, 5), fill(_anvilFoot));
  }

  /// A counter between two poles under a striped awning.
  static void _stall(Canvas canvas, Offset at) {
    const stripes = 6;
    const stripeStep = 4.6;
    const stripeDrop = .9;
    final pole = stroke(_pole, 1.5);
    canvas
      ..drawLine(at.translate(-13, -15), at.translate(-13, 0), pole)
      ..drawLine(at.translate(14, -20), at.translate(14, -4), pole)
      ..drawPath(
        polygon([
          at.translate(-13, -6),
          at.translate(14, -10),
          at.translate(14, -6),
          at.translate(-13, -2),
        ]),
        fill(_counter),
      );
    for (var i = 0; i < stripes; i++) {
      final s = at.translate(i * stripeStep, -i * stripeDrop);
      canvas.drawPath(
        polygon([
          s.translate(-14, -22),
          s.translate(-9.4, -23),
          s.translate(-8, -16),
          s.translate(-12.6, -15),
        ]),
        fill(i.isOdd ? _clothLight : _clothDark),
      );
    }
  }

  static void _herbs(Canvas canvas, Offset Function(double, double) at) {
    final (rows, perRow) = (3, 4);
    final (along, between) = (.35, .4);
    for (var row = 0; row < rows; row++) {
      for (var i = 0; i < perRow; i++) {
        final plant = at(.6 + i * along, -.6 + row * between);
        canvas.drawCircle(
          plant.translate(0, -2),
          2.2,
          fill(row.isOdd ? _herbDark : _herbLight),
        );
      }
    }
  }

  static void _lantern(Canvas canvas, Offset at) {
    canvas
      ..drawLine(at, at.translate(0, -20), stroke(_lanternPost, 1.5))
      ..drawRect(
        Rect.fromLTWH(at.dx - 2.5, at.dy - 25, 5, 5),
        fill(_lanternLight),
      );
  }
}

/// Barrels, crates, the well and the torches.
abstract final class _Props {
  static const _barrelWood = Color(0xFF5A3A20);
  static const _barrelTop = Color(0xFF6E4A2A);
  static const _hoop = Color(0xFF2A2A2A);
  static const _crateLeft = Color(0xFF7A5A32);
  static const _crateRight = Color(0xFF5E4426);
  static const _crateTop = Color(0xFF8E6C3E);
  static const _crateEdge = Color(0xFF3A2A1A);
  static const _wellStone = Color(0xFF55514C);
  static const _wellWater = Color(0xFF0A0F14);
  static const _wellTimber = Color(0xFF3A2A1A);
  static const _wellRoof = Color(0xFF4A2E22);
  static const _torchPole = Color(0xFF2A2018);
  static const _torchCup = Color(0xFF3A3028);
  static const _flame = Color(0xFFFF7A1A);
  static const _flameCore = Color(0xFFFFD27A);

  static void barrel(Canvas canvas, Offset at) {
    canvas
      ..drawRect(Rect.fromLTWH(at.dx - 4, at.dy - 10, 8, 10), fill(_barrelWood))
      ..drawOval(
        Rect.fromCenter(center: at.translate(0, -10), width: 8, height: 4),
        fill(_barrelTop),
      );
    for (final hoop in const [7.0, 3.0]) {
      canvas.drawRect(
        Rect.fromLTWH(at.dx - 4, at.dy - hoop, 8, 1),
        fill(_hoop),
      );
    }
  }

  static void crate(Canvas canvas, Offset at) {
    final edge = stroke(_crateEdge, 1);
    for (final (face, colour) in [
      (
        [at.translate(-6, -3), at, at.translate(0, -7), at.translate(-6, -10)],
        _crateLeft,
      ),
      (
        [at, at.translate(6, -3), at.translate(6, -10), at.translate(0, -7)],
        _crateRight,
      ),
      (
        [
          at.translate(-6, -10),
          at.translate(0, -7),
          at.translate(6, -10),
          at.translate(0, -13),
        ],
        _crateTop,
      ),
    ]) {
      canvas
        ..drawPath(polygon(face), fill(colour))
        ..drawPath(polygon(face), edge);
    }
  }

  /// A round stone well under a little gabled roof on two posts.
  static void well(Canvas canvas, Offset at) {
    final (radius, wall, posts) = (13.0, 8.0, 30.0);
    final rim = Rect.fromCenter(center: at, width: radius * 2, height: radius);
    final top = rim.shift(Offset(0, -wall));
    final body = Path()
      ..moveTo(at.dx - radius, at.dy - wall)
      ..lineTo(at.dx - radius, at.dy)
      ..arcTo(rim, pi, -pi, false)
      ..lineTo(at.dx + radius, at.dy - wall)
      ..arcTo(top, 0, -pi, false)
      ..close();
    final timber = stroke(_wellTimber, 2);
    canvas
      ..drawPath(body, fill(_wellStone))
      ..drawOval(top.deflate(3), fill(_wellWater))
      ..drawLine(at.translate(-11, -wall), at.translate(-11, -posts), timber)
      ..drawLine(at.translate(11, -wall), at.translate(11, -posts), timber)
      ..drawLine(at.translate(-12, -26), at.translate(12, -26), timber)
      ..drawPath(
        polygon([
          at.translate(-16, -28),
          at.translate(16, -28),
          at.translate(0, -40),
        ]),
        fill(_wellRoof),
      );
  }

  static void torch(Canvas canvas, Offset at) {
    const flame = 3.0;
    canvas
      ..drawRect(Rect.fromLTWH(at.dx - 1, at.dy - 18, 2, 18), fill(_torchPole))
      ..drawRect(Rect.fromLTWH(at.dx - 3, at.dy - 20, 6, 3), fill(_torchCup))
      ..drawOval(
        Rect.fromCenter(
          center: at.translate(0, -23),
          width: flame * 2,
          height: flame * 3.2,
        ),
        fill(_flame),
      )
      ..drawOval(
        Rect.fromCenter(
          center: at.translate(0, -22),
          width: flame,
          height: flame * 2,
        ),
        fill(_flameCore),
      );
  }
}

/// Pines, dead trees and rocks, each a little larger or smaller than the
/// next.
abstract final class _Trees {
  static const _minSize = .8;
  static const _sizeSpread = .45;
  static const _shadow = Color(0x59000000);
  static const _trunk = Color(0xFF2A1C12);
  static const _needles = Color(0xFF22402C);
  static const _needlesDeep = Color(0xFF1C3424);
  static const _deadWood = Color(0xFF2E241C);
  static const _rock = Color(0xFF4A4844);
  static const _rockEdge = Color(0xFF2A2826);

  static void paint(Canvas canvas, VillageTree tree, int seed) {
    final at = villageTileMiddle(tree.tile);
    final size =
        _minSize + _sizeSpread * _noise(seed, tree.tile.x, tree.tile.y);
    switch (tree.kind) {
      case VillageTreeKind.pine:
        _pine(canvas, at, size);
      case VillageTreeKind.deadTree:
        _dead(canvas, at, size);
      case VillageTreeKind.rock:
        _rockAt(canvas, at, size);
    }
  }

  static void _pine(Canvas canvas, Offset at, double s) {
    const tiers = 3;
    canvas
      ..drawOval(
        Rect.fromCenter(center: at, width: 20 * s, height: 8 * s),
        fill(_shadow),
      )
      ..drawRect(
        Rect.fromLTWH(at.dx - 1.5 * s, at.dy - 8 * s, 3 * s, 8 * s),
        fill(_trunk),
      );
    for (var i = 0; i < tiers; i++) {
      final half = (13 - i * 3.5) * s;
      final base = at.dy - (6 + i * 9) * s;
      final tip = Offset(at.dx, base - 15 * s);
      canvas
        ..drawPath(
          polygon([
            Offset(at.dx - half, base),
            Offset(at.dx + half, base),
            tip,
          ]),
          fill(i.isOdd ? _needlesDeep : _needles),
        )
        ..drawPath(
          polygon([Offset(at.dx, base), Offset(at.dx + half, base), tip]),
          fill(_shadow),
        );
    }
  }

  static void _dead(Canvas canvas, Offset at, double s) {
    final wood = stroke(_deadWood, 2 * s)..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(at, at.translate(0, -26 * s), wood)
      ..drawLine(at.translate(0, -14 * s), at.translate(-8 * s, -22 * s), wood)
      ..drawLine(at.translate(0, -19 * s), at.translate(7 * s, -28 * s), wood);
  }

  static void _rockAt(Canvas canvas, Offset at, double s) {
    final rock = polygon([
      at.translate(-6 * s, 0),
      at.translate(-4 * s, -5 * s),
      at.translate(2 * s, -6 * s),
      at.translate(6 * s, -s),
      at.translate(2 * s, 2 * s),
    ]);
    canvas
      ..drawPath(rock, fill(_rock))
      ..drawPath(rock, stroke(_rockEdge, 1));
  }
}

/// Grass with a tuft or a pebble here and there, the cobbled square, and
/// the roads worn smooth between the doors and the square.
abstract final class _Ground {
  static const _tuftAbove = .82;
  static const _pebbleBelow = .04;
  static const _cobbles = 6;
  static const _roadWidth = 19.0;
  static const _roadEdge = 4.0;
  static const _dirt = Color(0xFF463424);
  static const _dirtEdge = Color(0xFF2A2016);
  static const _pebble = Color(0x80A08C5A);

  /// Each tile's shade is drawn from between these by its noise.
  static const _grassLow = Color(0xFF161E12);
  static const _grassHigh = Color(0xFF222C1A);
  static const _bladeLow = Color(0x8050642D);
  static const _bladeHigh = Color(0x80788C2D);
  static const _cobbledLow = Color(0xFF34322E);
  static const _cobbledHigh = Color(0xFF3E3A34);

  /// Large primes that scatter one noise value into unrelated spots.
  static const _tuftScatter = (7919, 104729);
  static const _cobbleScatter = (97, 53);
  static const _cobbleStep = (.31, .17);

  /// How far from a tile's middle a tuft or a cobble may lie, as shares of
  /// the tile's width and height.
  static const _tuftSpread = (.5, .4);
  static const _cobbleSpread = (.6, .5);
  static const _cobbleSize = Size(8, 4);
  static const _cobbleLight = Color(0xFF5E5B54);
  static const _cobbleDark = Color(0xFF44423D);

  static void paint(Canvas canvas, VillageLayout layout, int seed, Rect scene) {
    canvas.drawRect(scene, fill(_night));
    final reach = VillageLayout.span;
    final drawn = scene.inflate(_tileWidth);
    for (var x = -reach; x < 2 * reach; x++) {
      for (var y = -reach; y < 2 * reach; y++) {
        final tile = VillageTile(x, y);
        final middle = villageTileMiddle(tile);
        if (!drawn.contains(middle)) continue;
        final n = _noise(seed, x, y);
        layout.square.contains(tile)
            ? _cobbled(canvas, tile, n)
            : _grass(canvas, tile, n);
      }
    }
    _roads(canvas, layout);
  }

  static Path _diamond(VillageTile tile) {
    final (x, y) = (tile.x * 1.0, tile.y * 1.0);
    return polygon([
      villageIso(x, y),
      villageIso(x + 1, y),
      villageIso(x + 1, y + 1),
      villageIso(x, y + 1),
    ]);
  }

  static void _grass(Canvas canvas, VillageTile tile, double n) {
    canvas.drawPath(
      _diamond(tile),
      fill(Color.lerp(_grassLow, _grassHigh, n)!),
    );
    final middle = villageTileMiddle(tile);
    if (n > _tuftAbove) _tuft(canvas, middle, n);
    if (n < _pebbleBelow) {
      canvas.drawRect(
        Rect.fromLTWH(middle.dx + 3, middle.dy, 1.5, 1.5),
        fill(_pebble),
      );
    }
  }

  /// Three blades, at a spot within the tile the noise picks.
  static void _tuft(Canvas canvas, Offset middle, double n) {
    final foot = middle.translate(
      ((n * _tuftScatter.$1) % 1 - _half) * _tileWidth * _tuftSpread.$1,
      ((n * _tuftScatter.$2) % 1 - _half) * _tileHeight * _tuftSpread.$2,
    );
    final blade = stroke(Color.lerp(_bladeLow, _bladeHigh, n)!, 1);
    for (final tip in const [Offset(-2, -4), Offset(1, -5), Offset(3, -3)]) {
      canvas.drawLine(foot, foot + tip, blade);
    }
  }

  static void _cobbled(Canvas canvas, VillageTile tile, double n) {
    canvas.drawPath(
      _diamond(tile),
      fill(Color.lerp(_cobbledLow, _cobbledHigh, n)!),
    );
    final middle = villageTileMiddle(tile);
    for (var k = 0; k < _cobbles; k++) {
      final stone = middle.translate(
        ((n * _cobbleScatter.$1 + k * _cobbleStep.$1) % 1 - _half) *
            _tileWidth *
            _cobbleSpread.$1,
        ((n * _cobbleScatter.$2 + k * _cobbleStep.$2) % 1 - _half) *
            _tileHeight *
            _cobbleSpread.$2,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: stone,
          width: _cobbleSize.width,
          height: _cobbleSize.height,
        ),
        fill(k.isOdd ? _cobbleLight : _cobbleDark),
      );
    }
  }

  /// Each road as one smooth band through its tiles' middles, its worn
  /// edge laid first.
  static void _roads(Canvas canvas, VillageLayout layout) {
    final paths = [for (final road in layout.roads) _smooth(road)];
    for (final (colour, width) in [
      (_dirtEdge, _roadWidth + _roadEdge),
      (_dirt, _roadWidth),
    ]) {
      final paint = stroke(colour, width)
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      for (final path in paths) {
        canvas.drawPath(path, paint);
      }
    }
  }

  /// A curve through the midpoints between [road]'s tile middles, bending
  /// at each middle, so its stair-step reads as a winding road.
  static Path _smooth(List<VillageTile> road) {
    final points = [for (final tile in road) villageTileMiddle(tile)];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final end = Offset.lerp(points[i], points[i + 1], _half)!;
      path.quadraticBezierTo(points[i].dx, points[i].dy, end.dx, end.dy);
    }
    if (points.length > 1) path.lineTo(points.last.dx, points.last.dy);
    return path;
  }
}

/// Puffs rising from a chimney, drifting and widening as they fade.
abstract final class _Smoke {
  static const _thin = (puffs: 4, grow: 4.0, alpha: .28, rise: 26.0);
  static const _thick = (puffs: 8, grow: 8.0, alpha: .7, rise: 40.0);
  static const _rate = .35;
  static const _drift = 10.0;
  static const _sway = 2.0;
  static const _start = 2.0;
  static const _wisp = Color(0xFF8A8680);
  static const _soot = Color(0xFF6A6460);

  static void paint(
    Canvas canvas,
    Offset top,
    double clock, {
    required bool heavy,
  }) {
    final look = heavy ? _thick : _thin;
    for (var k = 0; k < look.puffs; k++) {
      final age = (clock * _rate + k / look.puffs) % 1;
      final at = top.translate(
        age * _drift + sin(clock + k) * _sway,
        -age * look.rise,
      );
      final colour = (heavy ? _soot : _wisp).withValues(
        alpha: (1 - age) * look.alpha,
      );
      canvas.drawCircle(at, _start + age * look.grow, fill(colour));
    }
  }
}
