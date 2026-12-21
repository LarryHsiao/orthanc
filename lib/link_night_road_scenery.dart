import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_night_road_light.dart';
import 'link_night_road_vehicle.dart';

/// The road in one picture: where a lane vehicle's wheels and a stopped
/// one's stand, the road's far and near edges, the convoy's front, and
/// pixels to the metre.
class RoadLayout {
  const RoadLayout({
    required this.laneY,
    required this.shoulderY,
    required this.top,
    required this.floor,
    required this.front,
    required this.scale,
  });

  final double laneY;
  final double shoulderY;
  final double top;
  final double floor;
  final double front;
  final double scale;

  /// The solid line the lane ends at; below it the road stands still.
  double get edge => laneY + (shoulderY - laneY) * _edgeShare;

  static const _edgeShare = .35;
}

/// Everything the convoy drives through: the sky, the hills and the town
/// on them, the street lamps and the road itself, sliding past as it goes.
class RoadScenery {
  RoadScenery(Random random) {
    List<double> range() => [
      for (var k = 0; k < _ridgePoints; k++) random.nextDouble(),
    ];
    _far = range();
    _ridge = range();
    _stars = [
      for (var k = 0; k < _starCount; k++)
        (
          x: random.nextDouble(),
          y: random.nextDouble() * _starBand,
          phase: random.nextDouble() * 2 * pi,
          size: random.nextDouble(),
        ),
    ];
    _town = [
      for (var k = 0; k < _townCount; k++)
        (random.nextDouble(), random.nextDouble()),
    ];
    _trees = [for (var k = 0; k < _treeCount; k++) random.nextDouble()];
  }

  static const _ridgePoints = 40;
  static const _starCount = 110;
  static const _starBand = .62;
  static const _townCount = 46;
  static const _treeCount = 61;
  static const _starDrift = .01;
  static const _farthestDrift = .03;
  static const _farDrift = .06;
  static const _ridgeDrift = .22;
  static const _farthestPeriod = 210.0;
  static const _farPeriod = 150.0;
  static const _ridgePeriod = 95.0;

  /// The farthest range borrows the far one's outline, stretched, begun
  /// [_farthestStart] points further along, and set a little higher.
  static const _farthestStart = 9.0;
  static const _farthestLift = .07;
  static const _farthestHeight = .27;
  static const _farHeight = .34;
  static const _ridgeHeight = .17;
  static const _farthestTint = .33;
  static const _farTint = .26;
  static const _ridgeTint = .1;
  static const _nightCool = .07;
  static const _hillStep = 6.0;
  static const _mistHeight = .2;
  static const _mistAlpha = .34;

  static const _treePitch = 11.0;
  static const _treeGrove = .42;
  static const _treeShare = .085;

  static const _townSpread = 1.6;
  static const _townDepth = 12.0;
  static const _townSize = 1.5;
  static const _townAlpha = .5;
  static const _cityGlowX = .64;
  static const _cityGlowAlpha = .13;

  static const _moonX = .17;
  static const _moonY = .2;
  static const _moonShare = .055;
  static const _minMoon = 9.0;
  static const _maxMoon = 20.0;

  static const _lampSpacing = 260.0;
  static const _lampMetres = 6.2;
  static const _minLampHeight = 34.0;
  static const _lampShare = .5;
  static const _lampArm = .2;
  static const _coneSpread = .5;
  static const _coneAlpha = .5;
  static const _poolAlpha = .3;
  static const _poolReach = 1.35;
  static const _streakWidth = 9.0;
  static const _streakAlpha = .38;

  static const _dashSpacing = 34.0;
  static const _dashLength = 15.0;
  static const _railHeight = .62;
  static const _railPitch = 52.0;

  late final List<double> _far;
  late final List<double> _ridge;
  late final List<_Star> _stars;
  late final List<(double, double)> _town;
  late final List<double> _trees;
  final _brush = Paint();

  /// Paints the scenery [clock] seconds in, the convoy [dist] pixels on.
  void paint(
    Canvas canvas,
    Size size,
    RoadLayout road,
    LinkPalette palette, {
    required double clock,
    required double dist,
  }) {
    _paintSky(canvas, size, road, palette);
    _paintStars(canvas, size, palette, clock, dist);
    _paintMoon(canvas, size, palette);
    _paintHills(canvas, size, road, palette, clock, dist);
    _paintRoad(canvas, size, road, palette, dist);
    _paintRail(canvas, size, road, palette, dist);
    for (final x in _lampsAlong(size.width, dist)) {
      _paintLamp(canvas, x, size, road, palette);
    }
  }

  /// How brightly the street lamps light a vehicle standing at [x], from 0
  /// between two of them to 1 right under one.
  double lamplight(double x, Size size, RoadLayout road, double dist) {
    final reach = _lampHeight(size, road) * _coneSpread;
    return _lampsAlong(size.width, dist).fold(0.0, (brightest, post) {
      final away = (x - _lampHead(post, size, road).dx) / reach;
      return max(brightest, exp(-away * away));
    });
  }

  Iterable<double> _lampsAlong(double width, double dist) sync* {
    for (
      var x = -wrapped(dist, _lampSpacing);
      x < width + _lampSpacing;
      x += _lampSpacing
    ) {
      yield x;
    }
  }

  double _lampHeight(Size size, RoadLayout road) => min(
    max(_minLampHeight, road.scale * _lampMetres),
    size.height * _lampShare,
  );

  Offset _lampHead(double x, Size size, RoadLayout road) {
    final height = _lampHeight(size, road);
    return Offset(x + height * _lampArm, road.top - height);
  }

  Paint _fill(Color color) => roadFill(_brush, color);

  /// Paints with [shader], then lets it go.
  void _shaded(ui.Shader shader, void Function(Paint) draw) {
    draw(_fill(roadBlack)..shader = shader);
    _brush.shader = null;
    shader.dispose();
  }

  /// The night's own colour at [share] of the way from the background to
  /// the idle grey, cooled a little toward the working colour.
  Color _haze(LinkPalette palette, double share) => Color.lerp(
    Color.lerp(palette.background, palette.idle, share)!,
    palette.working,
    _nightCool,
  )!;

  void _paintSky(
    Canvas canvas,
    Size size,
    RoadLayout road,
    LinkPalette palette,
  ) {
    _shaded(
      ui.Gradient.linear(
        Offset.zero,
        Offset(0, road.top),
        [
          Color.lerp(_haze(palette, 0), roadBlack, .42)!,
          _haze(palette, .04),
          _haze(palette, .34),
        ],
        const [0, .5, 1],
      ),
      (paint) => canvas.drawRect(Offset.zero & size, paint),
    );
    paintPool(
      canvas,
      _brush,
      Offset(size.width * _cityGlowX, road.top),
      Size(size.width * .42, size.height * .62),
      warmLight(palette),
      _cityGlowAlpha,
    );
  }

  void _paintStars(
    Canvas canvas,
    Size size,
    LinkPalette palette,
    double clock,
    double dist,
  ) {
    for (final star in _stars) {
      final twinkle = .6 + .4 * sin(clock * (1.2 + star.size * 2) + star.phase);
      final bright = star.size * star.size;
      canvas.drawCircle(
        Offset(
          wrapped(star.x * size.width - dist * _starDrift, size.width),
          star.y * size.height,
        ),
        .35 + bright * .9,
        _fill(
          palette.foreground.withValues(
            alpha: twinkle * (.25 + bright * .65) * (1 - star.y * .8),
          ),
        ),
      );
    }
  }

  /// A crescent, its dark side faintly seen and no star shining through.
  void _paintMoon(Canvas canvas, Size size, LinkPalette palette) {
    final at = Offset(size.width * _moonX, size.height * _moonY);
    final radius = (size.height * _moonShare).clamp(_minMoon, _maxMoon);
    final light = Color.lerp(palette.foreground, warmLight(palette), .25)!;
    paintPool(canvas, _brush, at, Size.square(radius * 7), light, .13);
    paintPool(canvas, _brush, at, Size.square(radius * 2.6), light, .16);
    final disc = Path()..addOval(Rect.fromCircle(center: at, radius: radius));
    canvas
      ..drawPath(disc, _fill(_haze(palette, .22)))
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          disc,
          Path()..addOval(
            Rect.fromCircle(
              center: at + Offset(radius * .5, -radius * .28),
              radius: radius * .93,
            ),
          ),
        ),
        _fill(light),
      );
  }

  void _paintHills(
    Canvas canvas,
    Size size,
    RoadLayout road,
    LinkPalette palette,
    double clock,
    double dist,
  ) {
    final h = size.height;
    double farthestAt(double x) =>
        road.top -
        h * _farthestLift -
        h *
            _farthestHeight *
            smoothed(
              _far,
              (x + dist * _farthestDrift) / _farthestPeriod + _farthestStart,
            );
    double farAt(double x) =>
        road.top -
        2 -
        h * _farHeight * smoothed(_far, (x + dist * _farDrift) / _farPeriod);
    double ridgeAt(double x) =>
        road.top +
        2 -
        h *
            _ridgeHeight *
            smoothed(_ridge, (x + dist * _ridgeDrift) / _ridgePeriod);
    final near = _haze(palette, _ridgeTint);
    _paintRange(canvas, size, farthestAt, _haze(palette, _farthestTint));
    _paintRange(canvas, size, farAt, _haze(palette, _farTint));
    _paintTown(canvas, size, farAt, palette, clock, dist);
    _paintMist(canvas, size, road, palette);
    _paintRange(canvas, size, ridgeAt, near);
    _paintTrees(canvas, size, ridgeAt, near, dist);
  }

  /// A range of hills, its outline at [height].
  void _paintRange(
    Canvas canvas,
    Size size,
    double Function(double x) height,
    Color color,
  ) {
    final path = Path()..moveTo(-_hillStep, size.height);
    for (var x = -_hillStep; x <= size.width + _hillStep; x += _hillStep) {
      path.lineTo(x, height(x));
    }
    path
      ..lineTo(size.width + _hillStep, size.height)
      ..close();
    canvas.drawPath(path, _fill(color));
  }

  void _paintMist(
    Canvas canvas,
    Size size,
    RoadLayout road,
    LinkPalette palette,
  ) {
    final top = road.top - size.height * _mistHeight;
    final mist = _haze(palette, .55);
    _shaded(
      ui.Gradient.linear(Offset(0, top), Offset(0, road.top), [
        mist.withValues(alpha: 0),
        mist.withValues(alpha: _mistAlpha),
      ]),
      (paint) =>
          canvas.drawRect(Rect.fromLTRB(0, top, size.width, road.top), paint),
    );
  }

  /// Firs standing in groves along the near ridge.
  void _paintTrees(
    Canvas canvas,
    Size size,
    double Function(double x) ground,
    Color color,
    double dist,
  ) {
    final shift = dist * _ridgeDrift;
    final path = Path();
    final first = ((shift - _treePitch) / _treePitch).floor();
    final last = ((shift + size.width) / _treePitch).ceil() + 1;
    for (var k = first; k <= last; k++) {
      final grove = smoothed(_trees, k / 7);
      if (grove < _treeGrove) continue;
      final seed = _trees[(k * 17) % _treeCount];
      final x = k * _treePitch + seed * 7 - shift;
      final tall = size.height * _treeShare * (.5 + seed * .6) * (.5 + grove);
      _addFir(path, Offset(x, ground(x) + 3), tall);
    }
    canvas.drawPath(path, _fill(color));
  }

  static void _addFir(Path path, Offset foot, double tall) {
    for (var tier = 0; tier < 3; tier++) {
      final base = foot.dy - tall * tier * .26;
      final half = tall * (.24 - tier * .055);
      path.addPolygon([
        Offset(foot.dx - half, base),
        Offset(foot.dx, base - tall * .46),
        Offset(foot.dx + half, base),
      ], true);
    }
  }

  /// A scatter of warm windows along the far range.
  void _paintTown(
    Canvas canvas,
    Size size,
    double Function(double x) ridge,
    LinkPalette palette,
    double clock,
    double dist,
  ) {
    final spread = size.width * _townSpread;
    final warm = warmLight(palette);
    for (final (x, depth) in _town) {
      final at = wrapped(x * spread - dist * _farDrift, spread);
      if (at > size.width) continue;
      final glow = _townAlpha + .3 * sin(clock * .7 + depth * 9);
      canvas.drawRect(
        Rect.fromLTWH(
          at,
          ridge(at) + 4 + depth * _townDepth,
          _townSize,
          _townSize,
        ),
        _fill(warm.withValues(alpha: glow.clamp(0, 1))),
      );
    }
  }

  /// The asphalt with the far lane's dashes sliding along it, the solid
  /// edge line, and the shoulder — which does not slide, for what stands
  /// on it has stopped.
  void _paintRoad(
    Canvas canvas,
    Size size,
    RoadLayout road,
    LinkPalette palette,
    double dist,
  ) {
    _shaded(
      ui.Gradient.linear(Offset(0, road.top), Offset(0, road.floor), [
        _haze(palette, .14),
        roadShade(palette, .35),
      ]),
      (paint) => canvas.drawRect(
        Rect.fromLTRB(0, road.top, size.width, road.floor),
        paint,
      ),
    );
    _paintMarkings(canvas, size, road, palette, dist);
    canvas.drawRect(
      Rect.fromLTRB(0, road.floor, size.width, size.height),
      _fill(roadShade(palette, .5)),
    );
  }

  void _paintMarkings(
    Canvas canvas,
    Size size,
    RoadLayout road,
    LinkPalette palette,
    double dist,
  ) {
    final depth = road.laneY - road.top;
    final thick = max(1.2, depth * .07);
    final dash = _fill(palette.foreground.withValues(alpha: .42));
    for (
      var x = -wrapped(dist, _dashSpacing);
      x < size.width;
      x += _dashSpacing
    ) {
      canvas.drawRect(
        Rect.fromLTWH(x, road.top + depth * .3, _dashLength, thick),
        dash,
      );
    }
    final edge = road.edge;
    canvas
      ..drawRect(
        Rect.fromLTWH(0, edge, size.width, thick),
        _fill(palette.foreground.withValues(alpha: .34)),
      )
      ..drawRect(
        Rect.fromLTRB(0, edge + thick, size.width, road.floor),
        _fill(_haze(palette, .2).withValues(alpha: .5)),
      );
  }

  /// The crash barrier along the far verge, its posts catching the light.
  void _paintRail(
    Canvas canvas,
    Size size,
    RoadLayout road,
    LinkPalette palette,
    double dist,
  ) {
    final height = max(4.0, road.scale * _railHeight);
    final top = road.top - height;
    final thick = max(1.4, height * .3);
    final post = _haze(palette, .42);
    for (var x = -wrapped(dist, _railPitch); x < size.width; x += _railPitch) {
      canvas
        ..drawRect(Rect.fromLTWH(x, top, 1.6, height), _fill(post))
        ..drawCircle(
          Offset(x + .8, top + thick / 2),
          1,
          _fill(warmLight(palette).withValues(alpha: .75)),
        );
    }
    canvas
      ..drawRect(
        Rect.fromLTWH(0, top, size.width, thick),
        _fill(_haze(palette, .5).withValues(alpha: .7)),
      )
      ..drawRect(
        Rect.fromLTWH(0, top, size.width, .7),
        _fill(palette.foreground.withValues(alpha: .22)),
      );
  }

  /// A street lamp on the far verge: its post, its lit head, the light
  /// falling through the air, and the pool it makes on the wet road.
  void _paintLamp(
    Canvas canvas,
    double x,
    Size size,
    RoadLayout road,
    LinkPalette palette,
  ) {
    final height = _lampHeight(size, road);
    final half = height * _coneSpread;
    final head = _lampHead(x, size, road);
    final warm = warmLight(palette);
    _paintPost(canvas, x, height, head, road, palette);
    paintCone(
      canvas,
      _brush,
      head,
      Offset(head.dx - half, road.laneY),
      Offset(head.dx + half, road.laneY),
      warm,
      _coneAlpha,
    );
    _paintLampPool(canvas, head.dx, half * _poolReach, size, road, warm);
    paintPool(canvas, _brush, head, Size.square(height * .18), warm, .5);
    canvas.drawOval(
      Rect.fromCenter(center: head, width: 7, height: 2.6),
      _fill(Color.lerp(warm, palette.foreground, .5)!),
    );
  }

  /// The light a street lamp above [x] throws on the lane, no further than
  /// its edges and never past the edge line: the shoulder below it does not
  /// slide, so no light may run across it.
  void _paintLampPool(
    Canvas canvas,
    double x,
    double reach,
    Size size,
    RoadLayout road,
    Color light,
  ) {
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, road.top, size.width, road.edge));
    paintPool(
      canvas,
      _brush,
      Offset(x, (road.top + road.laneY) / 2),
      Size(reach, (road.floor - road.top) * .8),
      light,
      _poolAlpha,
    );
    paintStreak(
      canvas,
      _brush,
      x,
      road.top,
      road.floor,
      _streakWidth,
      light,
      _streakAlpha,
    );
    canvas.restore();
  }

  void _paintPost(
    Canvas canvas,
    double x,
    double height,
    Offset head,
    RoadLayout road,
    LinkPalette palette,
  ) {
    final bend = height * .16;
    canvas.drawPath(
      Path()
        ..moveTo(x, road.top)
        ..lineTo(x, head.dy + bend)
        ..quadraticBezierTo(x, head.dy - 2, head.dx, head.dy - 1.6),
      roadStroke(_brush, _haze(palette, .5), width: 1.8, round: true),
    );
  }
}

/// [value] brought into 0 up to [period], however far it ran either way.
double wrapped(double value, double period) =>
    (value % period + period) % period;

/// A smooth height along [points] at [t], each point one period apart.
double smoothed(List<double> points, double t) {
  final n = points.length;
  final i = t.floor();
  final f = t - i;
  final a = points[i % n];
  final b = points[(i + 1) % n];
  return a + (b - a) * (3 * f * f - 2 * f * f * f);
}

/// A star: where it hangs, as shares of the pane, when its twinkle starts,
/// and how big and bright it is, from 0 to 1.
typedef _Star = ({double x, double y, double phase, double size});
