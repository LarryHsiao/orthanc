import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_train_light.dart';

const _black = Color(0xFF000000);

/// How far the sky and hills lean toward the working colour, for a night
/// that reads cool on any terminal scheme.
const _nightCool = .06;
const _warmShare = .45;

/// The background darkened [share] of the way to black.
Color trainShade(LinkPalette palette, double share) =>
    Color.lerp(palette.background, _black, share)!;

/// The background brought [share] of the way to the foreground.
Color trainTint(LinkPalette palette, double share) =>
    Color.lerp(palette.background, palette.foreground, share)!;

/// The night's own colour at [share] of the way from the background to
/// the idle grey, cooled a little toward the working colour.
Color trainHaze(LinkPalette palette, double share) => Color.lerp(
  Color.lerp(palette.background, palette.idle, share)!,
  palette.working,
  _nightCool,
)!;

/// Lamplight: the blocked colour warmed toward the foreground.
Color trainWarm(LinkPalette palette) =>
    Color.lerp(palette.blocked, palette.foreground, _warmShare)!;

/// The train in one picture: the rail, the carriages' roofs and floors,
/// the wire overhead, the locomotive's nose and length, and the width each
/// carriage has, [gap] apart from the next and from the locomotive.
class TrainLayout {
  const TrainLayout({
    required this.rail,
    required this.bottom,
    required this.top,
    required this.wire,
    required this.front,
    required this.loco,
    required this.carWidth,
    required this.gap,
  });

  /// Where the rail runs, in pixels from the top.
  final double rail;

  /// Where the carriages' floors are, above the rail by their wheels.
  final double bottom;

  /// Where the carriages' roofs are.
  final double top;

  /// Where the contact wire hangs overhead.
  final double wire;

  /// Where the locomotive's nose is, in pixels from the left.
  final double front;

  /// How long the locomotive is.
  final double loco;

  /// How wide each carriage is.
  final double carWidth;

  /// How far apart the carriages are, and the first from the locomotive.
  final double gap;

  /// The left edge of the [index]th carriage behind the locomotive.
  double carLeft(int index) => front - loco - (index + 1) * (carWidth + gap);
}

/// Everything the train runs through: the sky, the hills with their firs,
/// mist and town, the wire overhead and the embankment underfoot, sliding
/// past as it goes.
class TrainScenery {
  TrainScenery(Random random) {
    List<double> range() => [
      for (var k = 0; k < _ridgePoints; k++) random.nextDouble(),
    ];
    _far = range();
    _ridge = range();
    _near = range();
    _stars = [
      for (var k = 0; k < _starCount; k++)
        _Star(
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
    _firs = [
      for (var k = 0; k < _firCount; k++)
        (random.nextDouble(), random.nextDouble()),
    ];
  }

  static const _ridgePoints = 48;
  static const _starCount = 110;
  static const _starBand = .6;
  static const _townCount = 34;
  static const _firCount = 46;

  /// The parallax of each layer: the share of the ground's slide it moves.
  static const _starDrift = .01;
  static const _farDrift = .06;
  static const _ridgeDrift = .22;
  static const _nearDrift = .6;

  static const _farPeriod = 150.0;
  static const _ridgePeriod = 95.0;
  static const _nearPeriod = 60.0;
  static const _farHeight = .3;
  static const _ridgeHeight = .2;
  static const _nearHeight = .08;
  static const _farTint = .2;
  static const _ridgeTint = .13;
  static const _nearTint = .07;
  static const _hillStep = 6.0;

  /// The ridge rises from just above the rail, the near range from just
  /// below it.
  static const _ridgeLift = 4.0;
  static const _nearSink = 2.0;

  static const _skyTint = .28;
  static const _skyTop = .35;
  static const _starAlpha = .75;
  static const _starTwinkle = 1.2;

  /// The brightest stars wear a faint cross of light.
  static const _starFlare = .85;

  /// The town's glow over the far hills: how high it reaches, as a share
  /// of the pane, and how strong it is.
  static const _glowHeight = .22;
  static const _glowAlpha = .07;

  static const _moonX = .17;
  static const _moonY = .16;
  static const _moonRadius = 10.0;
  static const _moonBite = Offset(5, -3);
  static const _moonBiteRadius = 9.5;
  static const _moonHalo = 16.0;
  static const _moonHaloStrength = .14;
  static const _moonDarkSide = .1;

  static const _townSpread = 1.6;
  static const _townDepth = 8.0;
  static const _townSize = 1.4;
  static const _townAlpha = .4;

  /// Firs stand along the ridge, [_firSpread] pane widths between repeats,
  /// [_firMin] to [_firMin] + [_firRange] pixels tall, sunk [_firSink]
  /// into the slope.
  static const _firSpread = 1.3;
  static const _firMin = 7.0;
  static const _firRange = 9.0;
  static const _firSink = 2.0;
  static const _firSlim = .32;
  static const _firTiers = 3;
  static const _firShade = .25;

  /// A band of mist lies at the foot of each nearer range.
  static const _mistDepth = 14.0;
  static const _mistAlpha = .18;
  static const _groundMistAlpha = .12;

  /// The speed at which the streaks are at their fullest, in km/h.
  static const _streakSpeed = 180.0;

  /// Past this share of [_streakSpeed] the air streaks by.
  static const _streakFrom = .25;

  /// Streaks start this far under the wire, a row every [_streakRows]
  /// pixels and one every [_streakStagger] along, rushing back at
  /// [_streakRush] times the ground's pace.
  static const _streakTop = 8.0;
  static const _streakRows = 37;
  static const _streakStagger = 131;
  static const _streakRush = 2.2;
  static const _streakLength = 30.0;
  static const _streakStretch = 80.0;
  static const _streakMargin = 100.0;
  static const _streakCount = 14;
  static const _streakAlpha = .06;

  static const _span = 170.0;
  static const _poleWidth = 3.0;
  static const _poleReach = 14.0;
  static const _armLength = 18.0;
  static const _armHeight = 2.0;
  static const _hangerWidth = .8;
  static const _messengerSag = 10.0;
  static const _droppers = 6;
  static const _wireAlpha = .38;
  static const _messengerAlpha = .22;
  static const _dropperAlpha = .1;
  static const _poleTint = .14;
  static const _poleLit = .1;
  static const _insulator = 1.3;

  /// The ballast bed: from [_bedRise] above the rail to [_bedDepth] below
  /// it, lit at its crown and darkening down to the field beneath.
  static const _bedRise = 1.0;
  static const _bedDepth = 7.0;
  static const _ballastShade = .35;
  static const _bedTint = .1;
  static const _sleeperSpacing = 13.0;
  static const _sleeperSize = Size(8, 2.6);
  static const _sleeperTint = .16;
  static const _railHead = 1.8;
  static const _railTint = .45;
  static const _railShine = .55;
  static const _fieldShade = .5;

  late final List<double> _far;
  late final List<double> _ridge;
  late final List<double> _near;
  late final List<_Star> _stars;
  late final List<(double, double)> _town;
  late final List<(double, double)> _firs;
  final _brush = Paint();

  /// Paints the sky, the hills and the wire, [clock] seconds in, the train
  /// [dist] pixels on and running at [speed] km/h.
  void paintBack(
    Canvas canvas,
    Size size,
    TrainLayout train,
    LinkPalette palette, {
    required double clock,
    required double dist,
    required double speed,
  }) {
    _paintSky(canvas, size, train, palette);
    _paintStars(canvas, size, palette, clock, dist);
    _paintMoon(canvas, size, palette);
    _paintHills(canvas, size, train, palette, clock, dist);
    _paintStreaks(canvas, size, train, palette, dist, speed);
    _paintCatenary(canvas, size, train, palette, dist);
  }

  /// Paints the embankment, the sleepers and the rail [dist] pixels on.
  void paintTrack(
    Canvas canvas,
    Size size,
    TrainLayout train,
    LinkPalette palette,
    double dist,
  ) {
    final rail = train.rail;
    _shaded(
      ui.Gradient.linear(Offset(0, rail), Offset(0, size.height), [
        trainShade(palette, _ballastShade),
        trainShade(palette, _fieldShade),
      ]),
      (paint) => canvas.drawRect(
        Rect.fromLTRB(0, rail, size.width, size.height),
        paint,
      ),
    );
    _shaded(
      ui.Gradient.linear(
        Offset(0, rail - _bedRise),
        Offset(0, rail + _bedDepth),
        [trainTint(palette, _bedTint), trainShade(palette, _ballastShade)],
      ),
      (paint) => canvas.drawRect(
        Rect.fromLTRB(0, rail - _bedRise, size.width, rail + _bedDepth),
        paint,
      ),
    );
    final sleeper = _fill(trainTint(palette, _sleeperTint));
    for (
      var x = -_wrap(dist, _sleeperSpacing);
      x < size.width;
      x += _sleeperSpacing
    ) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Offset(x, rail + 1.2) & _sleeperSize,
          const Radius.circular(.8),
        ),
        sleeper,
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTWH(0, rail - _railHead / 2, size.width, _railHead),
        _fill(trainTint(palette, _railTint)),
      )
      ..drawRect(
        Rect.fromLTWH(0, rail - _railHead / 2, size.width, .5),
        _fill(palette.foreground.withValues(alpha: _railShine)),
      );
    _shaded(
      ui.Gradient.linear(Offset(0, rail), Offset(0, rail + _mistDepth), [
        trainHaze(palette, .5).withValues(alpha: _groundMistAlpha),
        trainHaze(palette, .5).withValues(alpha: 0),
      ]),
      (paint) => canvas.drawRect(
        Rect.fromLTRB(0, rail + _bedDepth - 2, size.width, rail + _mistDepth),
        paint,
      ),
    );
  }

  Paint _fill(Color color) => _brush
    ..color = color
    ..style = PaintingStyle.fill
    ..strokeWidth = 1
    ..shader = null
    ..maskFilter = null;

  Paint _stroke(Color color, {double width = 1}) => _fill(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  /// Paints with [shader], then lets it go.
  void _shaded(ui.Shader shader, void Function(Paint) draw) {
    draw(_fill(_black)..shader = shader);
    _brush.shader = null;
    shader.dispose();
  }

  void _paintSky(
    Canvas canvas,
    Size size,
    TrainLayout train,
    LinkPalette palette,
  ) {
    _shaded(
      ui.Gradient.linear(
        Offset.zero,
        Offset(0, train.rail),
        [
          Color.lerp(trainHaze(palette, 0), _black, _skyTop)!,
          trainHaze(palette, 0),
          trainHaze(palette, _skyTint),
        ],
        const [0, .7, 1],
      ),
      (paint) => canvas.drawRect(Offset.zero & size, paint),
    );
    final horizon = train.top - size.height * _farHeight * .5;
    _shaded(
      ui.Gradient.linear(
        Offset(0, horizon - size.height * _glowHeight),
        Offset(0, horizon + 4),
        [
          _glow(palette).withValues(alpha: 0),
          _glow(palette).withValues(alpha: _glowAlpha),
        ],
      ),
      (paint) => canvas.drawRect(
        Rect.fromLTRB(
          0,
          horizon - size.height * _glowHeight,
          size.width,
          train.rail,
        ),
        paint,
      ),
    );
  }

  /// The town's light in the sky: lamplight paled toward the foreground.
  Color _glow(LinkPalette palette) =>
      Color.lerp(trainWarm(palette), palette.foreground, .5)!;

  void _paintStars(
    Canvas canvas,
    Size size,
    LinkPalette palette,
    double clock,
    double dist,
  ) {
    for (final star in _stars) {
      final twinkle =
          .5 + .5 * sin(clock * (_starTwinkle + star.size * 2) + star.phase);
      final at = Offset(
        _wrap(star.x * size.width - dist * _starDrift, size.width),
        star.y * size.height,
      );
      final alpha = _starAlpha * twinkle * (.4 + star.size * .6);
      final colour = palette.foreground.withValues(alpha: alpha);
      canvas.drawCircle(at, .4 + star.size * .8, _fill(colour));
      if (star.size > _starFlare) {
        final arm = 2 + 2 * twinkle;
        final flare = _stroke(colour.withValues(alpha: alpha * .5), width: .5);
        canvas
          ..drawLine(at - Offset(arm, 0), at + Offset(arm, 0), flare)
          ..drawLine(at - Offset(0, arm), at + Offset(0, arm), flare);
      }
    }
  }

  /// A crescent, its dark side faintly seen and no star shining through.
  void _paintMoon(Canvas canvas, Size size, LinkPalette palette) {
    final at = Offset(size.width * _moonX, size.height * _moonY);
    paintGlow(
      canvas,
      _brush,
      at,
      _moonHalo,
      palette.foreground,
      strength: _moonHaloStrength,
    );
    canvas.drawCircle(
      at,
      _moonRadius,
      _fill(
        Color.lerp(trainHaze(palette, 0), palette.foreground, _moonDarkSide)!,
      ),
    );
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: at, radius: _moonRadius)),
      Path()..addOval(
        Rect.fromCircle(center: at + _moonBite, radius: _moonBiteRadius),
      ),
    );
    canvas.drawPath(
      crescent,
      _fill(Color.lerp(palette.foreground, trainWarm(palette), .2)!),
    );
  }

  void _paintHills(
    Canvas canvas,
    Size size,
    TrainLayout train,
    LinkPalette palette,
    double clock,
    double dist,
  ) {
    final h = size.height;
    final farBase = train.top - 2;
    _paintRange(
      canvas,
      size,
      _far,
      farBase,
      h * _farHeight,
      _farPeriod,
      dist * _farDrift,
      trainHaze(palette, _farTint),
    );
    _paintTown(canvas, size, farBase, palette, clock, dist);
    _paintMist(canvas, size, train.rail - _ridgeLift, palette);
    _paintFirs(canvas, size, train, palette, dist);
    _paintRange(
      canvas,
      size,
      _ridge,
      train.rail - _ridgeLift,
      h * _ridgeHeight,
      _ridgePeriod,
      dist * _ridgeDrift,
      trainHaze(palette, _ridgeTint),
    );
    _paintMist(canvas, size, train.rail + _nearSink, palette);
    _paintRange(
      canvas,
      size,
      _near,
      train.rail + _nearSink,
      h * _nearHeight,
      _nearPeriod,
      dist * _nearDrift,
      trainHaze(palette, _nearTint),
    );
  }

  void _paintRange(
    Canvas canvas,
    Size size,
    List<double> points,
    double base,
    double height,
    double period,
    double shift,
    Color color,
  ) {
    final path = Path()..moveTo(0, size.height);
    for (var x = -_hillStep; x <= size.width + _hillStep; x += _hillStep) {
      path.lineTo(x, base - height * _smooth(points, (x + shift) / period));
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, _fill(color));
  }

  /// Mist pooling at the foot of the range that rises from [base].
  void _paintMist(Canvas canvas, Size size, double base, LinkPalette palette) {
    final mist = trainHaze(palette, .45);
    _shaded(
      ui.Gradient.linear(Offset(0, base - _mistDepth * 2), Offset(0, base), [
        mist.withValues(alpha: 0),
        mist.withValues(alpha: _mistAlpha),
      ]),
      (paint) => canvas.drawRect(
        Rect.fromLTRB(0, base - _mistDepth * 2, size.width, base),
        paint,
      ),
    );
  }

  /// Firs standing along the ridge, in its own colour a little darker.
  void _paintFirs(
    Canvas canvas,
    Size size,
    TrainLayout train,
    LinkPalette palette,
    double dist,
  ) {
    final spread = size.width * _firSpread;
    final shift = dist * _ridgeDrift;
    final base = train.rail - _ridgeLift;
    final height = size.height * _ridgeHeight;
    final fir = _fill(
      Color.lerp(trainHaze(palette, _ridgeTint), _black, _firShade)!,
    );
    for (final (x, tall) in _firs) {
      final at = _wrap(x * spread - shift, spread);
      if (at > size.width + _firMin + _firRange) continue;
      final foot =
          base -
          height * _smooth(_ridge, (at + shift) / _ridgePeriod) +
          _firSink;
      canvas.drawPath(_fir(at, foot, _firMin + tall * _firRange), fir);
    }
  }

  /// A fir [tall] pixels high standing at [x] on [foot]: tiers of boughs
  /// narrowing to its tip.
  Path _fir(double x, double foot, double tall) {
    final path = Path();
    final half = tall * _firSlim;
    for (var tier = 0; tier < _firTiers; tier++) {
      final low = foot - tall * tier / (_firTiers + 1);
      final width = half * (1 - tier / (_firTiers + 1));
      path
        ..moveTo(x - width, low)
        ..lineTo(x, foot - tall)
        ..lineTo(x + width, low)
        ..close();
    }
    return path;
  }

  /// A scatter of warm windows along the far range.
  void _paintTown(
    Canvas canvas,
    Size size,
    double base,
    LinkPalette palette,
    double clock,
    double dist,
  ) {
    final spread = size.width * _townSpread;
    final shift = dist * _farDrift;
    final warm = trainWarm(palette);
    for (final (x, depth) in _town) {
      final at = _wrap(x * spread - shift, spread);
      if (at > size.width) continue;
      final ridge =
          base -
          size.height * _farHeight * _smooth(_far, (at + shift) / _farPeriod);
      final glow = (_townAlpha + .25 * sin(clock * .7 + depth * 9)).clamp(
        0.0,
        1.0,
      );
      final window = Offset(at, ridge + 3 + depth * _townDepth);
      paintTrainPool(
        canvas,
        _brush,
        window,
        const Size(4, 3),
        warm,
        glow * .25,
      );
      canvas.drawRect(
        window & const Size(_townSize, _townSize),
        _fill(warm.withValues(alpha: glow)),
      );
    }
  }

  void _paintStreaks(
    Canvas canvas,
    Size size,
    TrainLayout train,
    LinkPalette palette,
    double dist,
    double speed,
  ) {
    final fast = min(1.0, speed / _streakSpeed);
    if (fast <= _streakFrom) return;
    final paint = _stroke(
      palette.foreground.withValues(alpha: _streakAlpha * fast),
    );
    final band = max(train.rail - train.wire - 2 * _streakTop, 1);
    final room = size.width + 2 * _streakMargin;
    for (var k = 0; k < _streakCount; k++) {
      final y = train.wire + _streakTop + (k * _streakRows) % band;
      final x =
          _wrap(k * _streakStagger - dist * _streakRush, room) - _streakMargin;
      final length = _streakLength + fast * _streakStretch;
      canvas.drawLine(Offset(x, y), Offset(x + length, y), paint);
    }
  }

  void _paintCatenary(
    Canvas canvas,
    Size size,
    TrainLayout train,
    LinkPalette palette,
    double dist,
  ) {
    for (var x = -_wrap(dist, _span); x < size.width + _span; x += _span) {
      _paintPole(canvas, x, train, palette);
      _paintSpan(canvas, x + _poleReach, train, palette);
    }
    canvas.drawLine(
      Offset(0, train.wire + .5),
      Offset(size.width, train.wire + .5),
      _stroke(palette.foreground.withValues(alpha: _wireAlpha)),
    );
  }

  /// A pole beside the track at [x], lit down its moonward edge, its arm
  /// reaching out over the wire with an insulator at each end.
  void _paintPole(
    Canvas canvas,
    double x,
    TrainLayout train,
    LinkPalette palette,
  ) {
    final pole = _fill(trainTint(palette, _poleTint));
    final top = train.wire - _poleReach;
    final left = x - _poleWidth / 2;
    canvas
      ..drawRect(Rect.fromLTWH(left, top, _poleWidth, train.rail - top), pole)
      ..drawRect(Rect.fromLTWH(left, top, _armLength, _armHeight), pole)
      ..drawRect(
        Rect.fromLTWH(left, top, .7, train.rail - top),
        _fill(palette.foreground.withValues(alpha: _poleLit)),
      );
    final insulator = _fill(trainTint(palette, _poleTint * 2));
    for (final at in [x + _poleReach - 2, x + _armLength - 3]) {
      canvas.drawCircle(
        Offset(at, top + _armHeight + _insulator),
        _insulator,
        insulator,
      );
    }
  }

  /// The messenger wire sagging from the arm at [from] to the next, and
  /// the droppers that hang the contact wire beneath it.
  void _paintSpan(
    Canvas canvas,
    double from,
    TrainLayout train,
    LinkPalette palette,
  ) {
    final hang = train.wire - _poleReach + _armHeight;
    canvas.drawPath(
      Path()
        ..moveTo(from, hang)
        ..quadraticBezierTo(
          from + _span / 2,
          hang + _messengerSag,
          from + _span,
          hang,
        ),
      _stroke(
        palette.foreground.withValues(alpha: _messengerAlpha),
        width: _hangerWidth,
      ),
    );
    final dropper = _stroke(
      palette.foreground.withValues(alpha: _dropperAlpha),
      width: _hangerWidth,
    );
    for (var d = 1; d < _droppers; d++) {
      final t = d / _droppers;
      final x = from + t * _span;
      final sag = _messengerSag * 2 * t * (1 - t);
      canvas.drawLine(Offset(x, hang + sag), Offset(x, train.wire), dropper);
    }
  }
}

/// [value] brought into 0 up to [period], however far it ran either way.
double _wrap(double value, double period) => (value % period + period) % period;

/// A smooth height along [points] at [t], each point one period apart.
double _smooth(List<double> points, double t) {
  final n = points.length;
  final i = t.floor();
  final f = t - i;
  final a = points[i % n];
  final b = points[(i + 1) % n];
  return a + (b - a) * (3 * f * f - 2 * f * f * f);
}

/// A star: where it hangs, as shares of the pane, when its twinkle starts,
/// and how big and bright it is, from 0 to 1.
class _Star {
  const _Star({
    required this.x,
    required this.y,
    required this.phase,
    required this.size,
  });

  final double x;
  final double y;
  final double phase;
  final double size;
}
