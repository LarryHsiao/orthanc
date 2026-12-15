import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// An electric train running through the night: each session is one
/// carriage behind the locomotive, and the train runs as fast as its
/// carriages together drive it — [perWorking] km/h for each working
/// session — the hills, poles and sleepers sliding past the quicker the
/// more are working.
///
/// A working carriage raises its pantograph to the wire and lights its
/// windows cyan; each answer throws sparks off the wire and kicks the train
/// on a little. A blocked carriage lowers it and blinks an amber lamp on
/// its roof; a finished one keeps warm windows and a green lamp at its
/// tail; an idle one is dark; a failed one goes dark inside a flickering
/// red outline, smoke rising from its roof. Under each carriage are its
/// session's name and how many answers it has finished since the pane
/// opened.
class NightTrain implements LinkDisplay {
  NightTrain({Random? random})
    : _random = random ?? Random(),
      _flicker = Random() {
    List<double> range() => [
      for (var k = 0; k < _ridgePoints; k++) _random.nextDouble(),
    ];
    _far = range();
    _ridge = range();
    _near = range();
    _stars = [
      for (var k = 0; k < _starCount; k++)
        _Star(
          x: _random.nextDouble(),
          y: _random.nextDouble() * _starBand,
          phase: _random.nextDouble() * 2 * pi,
          size: _random.nextDouble(),
        ),
    ];
    _town = [
      for (var k = 0; k < _townCount; k++)
        (_random.nextDouble(), _random.nextDouble()),
    ];
  }

  /// How fast each working carriage drives the train, in km/h.
  static const perWorking = 30.0;

  /// How much an answer's kick adds, and the most kicks can add up to.
  static const kick = 18.0;
  static const kickCap = 40.0;
  static const _kickFade = 12.0;

  /// How fast the train gathers speed and loses it, as a share of the way
  /// to its target a second.
  static const _speedUp = .9;
  static const _slowDown = .5;

  /// How far the ground slides per km/h each second, in pixels.
  static const _travel = 1.4;

  /// How fast a pantograph rises or folds, as a share of the way a second.
  static const _armSpeed = 4.0;

  static const _ridgePoints = 48;
  static const _starCount = 90;
  static const _starBand = .55;
  static const _townCount = 30;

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

  static const _skyTint = .28;

  /// How far the sky and hills lean toward the working colour, for a night
  /// that reads cool on any terminal scheme.
  static const _nightCool = .06;
  static const _starAlpha = .7;
  static const _starTwinkle = 1.2;

  static const _moonX = .17;
  static const _moonY = .16;
  static const _moonRadius = 10.0;
  static const _moonBite = Offset(5, -3);
  static const _moonBiteRadius = 9.5;
  static const _moonHalo = 15.0;
  static const _moonHaloStrength = .12;

  static const _townSpread = 1.6;
  static const _townDepth = 8.0;
  static const _townSize = 1.4;
  static const _townAlpha = .35;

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
  static const _streakAlpha = .05;

  static const _span = 170.0;
  static const _poleWidth = 3.0;
  static const _poleReach = 14.0;
  static const _armLength = 18.0;
  static const _armHeight = 2.0;
  static const _hangerWidth = .8;
  static const _messengerSag = 10.0;
  static const _droppers = 6;
  static const _wireAlpha = .32;
  static const _messengerAlpha = .2;
  static const _dropperAlpha = .1;
  static const _poleTint = .12;

  static const _sleeperSpacing = 13.0;
  static const _sleeperSize = Size(7, 3);
  static const _railTint = .4;

  /// The headlamp sits this far above the floor, a warm white glow.
  static const _lampRise = 9.0;
  static const _lampWarmth = .15;
  static const _headlampGlow = 4.5;
  static const _headlampStrength = .6;

  /// The locomotive's nose starts this far back from its front and curves
  /// down to [_noseFoot] of its height.
  static const _noseLength = 22.0;
  static const _noseCurve = 6.0;
  static const _noseRise = .35;
  static const _noseFoot = .62;

  static const _beamReach = 150.0;
  static const _beamSpread = 20.0;
  static const _beamAlpha = .32;
  static const _railShine = 120.0;
  static const _railShineAlpha = .45;

  static const _railInset = 26.0;
  static const _wheelDrop = 6.0;
  static const _minCarHeight = 22.0;
  static const _maxCarHeight = 36.0;
  static const _carHeightShare = .18;
  static const _carGap = 5.0;

  /// A carriage is never narrower than this; past about forty sessions on
  /// a pane a thousand pixels wide, the rearmost run off its left edge.
  static const _minCarWidth = 16.0;
  static const _locoGap = 12.0;
  static const _maxCarWidth = 78.0;
  static const _trainShare = .9;
  static const _frontShare = .93;
  static const _locoMax = 96.0;
  static const _locoShare = .1;
  static const _minWireRise = 16.0;
  static const _wireRiseShare = .6;

  static const _bodyTop = .16;
  static const _idleBodyTop = .12;
  static const _bodyBottom = .07;
  static const _roofTint = .22;
  static const _corner = 3.0;
  static const _windowPitch = 11.0;
  static const _windowInset = 4.0;
  static const _windowTop = 5.0;
  static const _windowShare = .34;
  static const _windowBlur = 4.0;
  static const _windowGlowAlpha = .5;
  static const _warmShare = .45;
  static const _doneWindowAlpha = .75;

  /// A working carriage's windows shimmer about [_shimmerBase]; a blocked
  /// one's pulse quicker about [_waitBase].
  static const _shimmerBase = .55;
  static const _shimmerDepth = .25;
  static const _shimmerSpeed = 3.0;
  static const _waitBase = .5;
  static const _waitDepth = .2;
  static const _waitSpeed = 6.0;
  static const _spillDepth = 6.0;
  static const _spillAlpha = .14;
  static const _beltAlpha = .8;
  static const _hoverAlpha = .5;

  static const _pantoWidth = 6.0;
  static const _panHead = 11.0;
  static const _contactGlow = 2.3;
  static const _contactStrength = .35;
  static const _sparkFade = 2.2;
  static const _sparkLines = 7;
  static const _sparkReach = 9.0;
  static const _sparkGlow = 7.0;
  static const _sparkGlowStrength = .6;
  static const _sparkWhite = .7;
  static const _sparkAlpha = .9;
  static const _arcRate = 2.4;

  static const _blinkOn = .6;
  static const _lampRadius = 2.8;
  static const _lampAlphaOff = .35;
  static const _tailLamp = 1.7;

  static const _flickerChance = .15;
  static const _smokeRate = 12.0;
  static const _smokeLife = 1 / .6;
  static const _smokeRise = 28.0;
  static const _smokeGrow = 7.0;
  static const _smokeDrag = .35;
  static const _smokeAlpha = .4;

  static const _wheelRadius = 3.2;

  /// A bogie's frame reaches [_frameReach] wheel radii either side; its
  /// wheels sit [_wheelSpread] radii out.
  static const _frameReach = 2.6;
  static const _frameHeight = 2.5;
  static const _wheelSpread = 1.35;
  static const _spokeShare = .8;
  static const _hubShare = .35;
  static const _wheelTint = .14;
  static const _hubTint = .35;

  /// How far toward black the floors, ballast, frames and window frames
  /// are drawn.
  static const _floorShade = .3;
  static const _ballastShade = .35;
  static const _frameShade = .2;
  static const _windowFrameShade = .25;
  static const _bobSpeed = 13.0;
  static const _bobHeight = .6;
  static const _bobFull = 120.0;

  static const _labelFontSize = 10.0;
  static const _labelBottomInset = 5.0;
  static const _countSpacing = 54.0;
  static const _hudFontSize = 10.0;

  static const _popFontSize = 11.0;
  static const _popFade = .9;
  static const _popLift = 14.0;
  static const _popGap = 10.0;

  static const _black = Color(0xFF000000);

  final Random _random;

  /// For sparks, smoke and flicker, so they never shift the [_random]
  /// sequence a test seeds.
  final Random _flicker;
  final _cars = <String, _Car>{};
  late final List<double> _far;
  late final List<double> _ridge;
  late final List<double> _near;
  late final List<_Star> _stars;
  late final List<(double, double)> _town;
  final _brush = Paint();
  final _speedLabel = LinkLabel();
  final _pullLabel = LinkLabel();
  final _pop = LinkLabel();
  String? _hovered;
  double _clock = 0;
  double _speed = 0;
  double _kick = 0;
  double _dist = 0;

  /// How fast the train runs, in km/h.
  @visibleForTesting
  double get speed => _speed;

  /// How many answers session [id] has finished since the pane opened.
  @visibleForTesting
  int answers(String id) => _cars[id]!.answers;

  /// How far session [id]'s pantograph stands raised, from 0 folded to 1
  /// at the wire.
  @visibleForTesting
  double arm(String id) => _cars[id]!.arm;

  int get _working =>
      _cars.values.where((c) => c.member.state == ProgramState.working).length;

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_cars);
    _cars.clear();
    for (final member in members) {
      final car =
          kept.remove(member.id) ??
          _Car(
            _random.nextDouble() * 2 * pi,
            arm: member.state == ProgramState.working ? 1 : 0,
          );
      _cars[member.id] = car..member = member;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
  }

  @override
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id) {
    final car = _cars[id];
    if (car == null || car.member.state == ProgramState.error) return;
    car
      ..answers += 1
      ..spark = 1
      ..pop = 1;
    _kick = min(_kick + kick, kickCap);
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    final target = _working * perWorking + _kick;
    final rate = target > _speed ? _speedUp : _slowDown;
    _speed += (target - _speed) * min(1, seconds * rate);
    _kick = max(0, _kick - seconds * _kickFade);
    _dist += _speed * seconds * _travel;
    for (final car in _cars.values) {
      _advanceCar(car, seconds);
    }
  }

  void _advanceCar(_Car car, double seconds) {
    final state = car.member.state;
    final raised = state == ProgramState.working ? 1.0 : 0.0;
    car
      ..arm += (raised - car.arm) * min(1, seconds * _armSpeed)
      ..spark = max(0, car.spark - seconds * _sparkFade)
      ..pop = max(0, car.pop - seconds * _popFade);
    if (state == ProgramState.working &&
        car.arm > .95 &&
        _chance(seconds * _arcRate)) {
      car.spark = max(car.spark, .5);
    }
    if (state == ProgramState.error && _chance(seconds * _smokeRate)) {
      car.smoke.add(_Puff(.3 + _flicker.nextDouble() * .4));
    }
    for (final puff in car.smoke) {
      puff.age += seconds;
    }
    car.smoke.removeWhere((p) => p.age >= _smokeLife);
  }

  bool _chance(double p) => _flicker.nextDouble() < p;

  _Train _trainIn(Size size) {
    final rail = size.height - _railInset;
    final carHeight = (size.height * _carHeightShare).clamp(
      _minCarHeight,
      _maxCarHeight,
    );
    final loco = min(_locoMax, size.width * _locoShare);
    final count = max(_cars.length, 1);
    final room = (size.width * _trainShare - loco - _locoGap) / count - _carGap;
    final bottom = rail - _wheelDrop;
    final top = bottom - carHeight;
    return _Train(
      rail: rail,
      bottom: bottom,
      top: top,
      wire: top - max(_minWireRise, carHeight * _wireRiseShare),
      front: size.width * _frontShare,
      loco: loco,
      carWidth: room.clamp(_minCarWidth, _maxCarWidth),
    );
  }

  /// The middle of session [id]'s carriage in a picture of [size].
  @visibleForTesting
  Offset carAt(String id, Size size) {
    final train = _trainIn(size);
    final left = train.carLeft(_cars.keys.toList().indexOf(id));
    return Offset(left + train.carWidth / 2, (train.top + train.bottom) / 2);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    final train = _trainIn(size);
    _paintSky(canvas, size, train, palette);
    _paintMoon(canvas, size, palette);
    _paintHills(canvas, size, train, palette);
    _paintStreaks(canvas, size, train, palette);
    _paintCatenary(canvas, size, train, palette);
    _paintTrack(canvas, size, train, palette);
    _paintBeam(canvas, train, palette);
    for (final (index, MapEntry(key: id, value: car))
        in _cars.entries.indexed) {
      final left = train.carLeft(index);
      _paintCar(
        canvas,
        car,
        left,
        train.top + _bob(index + 1),
        train,
        palette,
        hovered: id == _hovered,
      );
      _paintName(canvas, car, left, train, size, palette);
    }
    _paintLoco(canvas, train, train.top + _bob(0), palette);
  }

  double _bob(int index) => _speed > 2
      ? sin(_clock * _bobSpeed + index * 1.7) *
            _bobHeight *
            min(1, _speed / _bobFull)
      : 0;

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

  /// The background darkened [share] of the way to black.
  Color _shade(LinkPalette palette, double share) =>
      Color.lerp(palette.background, _black, share)!;

  Color _tint(LinkPalette palette, double share) =>
      Color.lerp(palette.background, palette.foreground, share)!;

  /// The night's own colour at [share] of the way from the background to
  /// the idle grey, cooled a little toward the working colour.
  Color _haze(LinkPalette palette, double share) => Color.lerp(
    Color.lerp(palette.background, palette.idle, share)!,
    palette.working,
    _nightCool,
  )!;

  Color _warm(LinkPalette palette) =>
      Color.lerp(palette.blocked, palette.foreground, _warmShare)!;

  void _paintSky(Canvas canvas, Size size, _Train train, LinkPalette palette) {
    _shaded(
      ui.Gradient.linear(
        Offset.zero,
        Offset(0, train.rail),
        [
          Color.lerp(_haze(palette, 0), _black, .3)!,
          _haze(palette, 0),
          _haze(palette, _skyTint),
        ],
        const [0, .75, 1],
      ),
      (paint) => canvas.drawRect(Offset.zero & size, paint),
    );
    for (final star in _stars) {
      final twinkle =
          .5 + .5 * sin(_clock * (_starTwinkle + star.size * 2) + star.phase);
      final x = _wrap(star.x * size.width - _dist * _starDrift, size.width);
      canvas.drawCircle(
        Offset(x, star.y * size.height),
        .4 + star.size * .8,
        _fill(
          palette.foreground.withValues(
            alpha: _starAlpha * twinkle * (.5 + star.size * .5),
          ),
        ),
      );
    }
  }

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
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: at, radius: _moonRadius)),
      Path()..addOval(
        Rect.fromCircle(center: at + _moonBite, radius: _moonBiteRadius),
      ),
    );
    canvas.drawPath(
      crescent,
      _fill(Color.lerp(palette.foreground, _warm(palette), .2)!),
    );
  }

  void _paintHills(
    Canvas canvas,
    Size size,
    _Train train,
    LinkPalette palette,
  ) {
    final h = size.height;
    _paintRange(
      canvas,
      size,
      _far,
      train.top - 2,
      h * _farHeight,
      _farPeriod,
      _dist * _farDrift,
      _haze(palette, _farTint),
    );
    _paintTown(canvas, size, train, palette);
    _paintRange(
      canvas,
      size,
      _ridge,
      train.rail - 4,
      h * _ridgeHeight,
      _ridgePeriod,
      _dist * _ridgeDrift,
      _haze(palette, _ridgeTint),
    );
    _paintRange(
      canvas,
      size,
      _near,
      train.rail + 2,
      h * _nearHeight,
      _nearPeriod,
      _dist * _nearDrift,
      _haze(palette, _nearTint),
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

  /// A scatter of warm windows along the far range.
  void _paintTown(Canvas canvas, Size size, _Train train, LinkPalette palette) {
    final spread = size.width * _townSpread;
    final shift = _dist * _farDrift;
    for (final (x, depth) in _town) {
      final at = _wrap(x * spread - shift, spread);
      if (at > size.width) continue;
      final ridge =
          train.top -
          2 -
          size.height * _farHeight * _smooth(_far, (at + shift) / _farPeriod);
      final glow = _townAlpha + .25 * sin(_clock * .7 + depth * 9);
      canvas.drawRect(
        Rect.fromLTWH(at, ridge + 3 + depth * _townDepth, _townSize, _townSize),
        _fill(_warm(palette).withValues(alpha: glow.clamp(0, 1))),
      );
    }
  }

  void _paintStreaks(
    Canvas canvas,
    Size size,
    _Train train,
    LinkPalette palette,
  ) {
    final fast = min(1.0, _speed / _streakSpeed);
    if (fast <= _streakFrom) return;
    final paint = _stroke(
      palette.foreground.withValues(alpha: _streakAlpha * fast),
    );
    final band = max(train.rail - train.wire - 2 * _streakTop, 1);
    final room = size.width + 2 * _streakMargin;
    for (var k = 0; k < _streakCount; k++) {
      final y = train.wire + _streakTop + (k * _streakRows) % band;
      final x =
          _wrap(k * _streakStagger - _dist * _streakRush, room) - _streakMargin;
      final length = _streakLength + fast * _streakStretch;
      canvas.drawLine(Offset(x, y), Offset(x + length, y), paint);
    }
  }

  void _paintCatenary(
    Canvas canvas,
    Size size,
    _Train train,
    LinkPalette palette,
  ) {
    for (var x = -_wrap(_dist, _span); x < size.width + _span; x += _span) {
      _paintPole(canvas, x, train, palette);
      _paintSpan(canvas, x + _poleReach, train, palette);
    }
    canvas.drawLine(
      Offset(0, train.wire + .5),
      Offset(size.width, train.wire + .5),
      _stroke(palette.foreground.withValues(alpha: _wireAlpha)),
    );
  }

  /// A pole beside the track at [x], its arm reaching out over the wire.
  void _paintPole(Canvas canvas, double x, _Train train, LinkPalette palette) {
    final pole = _fill(_tint(palette, _poleTint));
    final top = train.wire - _poleReach;
    canvas
      ..drawRect(
        Rect.fromLTWH(x - _poleWidth / 2, top, _poleWidth, train.rail - top),
        pole,
      )
      ..drawRect(
        Rect.fromLTWH(x - _poleWidth / 2, top, _armLength, _armHeight),
        pole,
      );
  }

  /// The messenger wire sagging from the arm at [from] to the next, and
  /// the droppers that hang the contact wire beneath it.
  void _paintSpan(
    Canvas canvas,
    double from,
    _Train train,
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

  void _paintTrack(
    Canvas canvas,
    Size size,
    _Train train,
    LinkPalette palette,
  ) {
    canvas.drawRect(
      Rect.fromLTRB(0, train.rail, size.width, size.height),
      _fill(_shade(palette, _ballastShade)),
    );
    final sleeper = _fill(_tint(palette, .07));
    for (
      var x = -_wrap(_dist, _sleeperSpacing);
      x < size.width;
      x += _sleeperSpacing
    ) {
      canvas.drawRect(Offset(x, train.rail + 1.5) & _sleeperSize, sleeper);
    }
    canvas
      ..drawRect(
        Rect.fromLTWH(0, train.rail, size.width, 1.2),
        _fill(_tint(palette, _railTint)),
      )
      ..drawRect(
        Rect.fromLTWH(0, train.rail, size.width, .5),
        _fill(palette.foreground.withValues(alpha: .5)),
      );
  }

  /// The headlamp's beam, and the shine it lays along the rails ahead.
  void _paintBeam(Canvas canvas, _Train train, LinkPalette palette) {
    final lamp = Offset(train.front - 1, train.bottom - _lampRise);
    final light = _lampLight(palette);
    _shaded(
      ui.Gradient.linear(lamp, lamp + const Offset(_beamReach, 0), [
        light.withValues(alpha: _beamAlpha),
        light.withValues(alpha: 0),
      ]),
      (paint) => canvas.drawPath(
        Path()
          ..moveTo(lamp.dx, lamp.dy - 2)
          ..lineTo(lamp.dx + _beamReach, lamp.dy - _beamSpread)
          ..lineTo(lamp.dx + _beamReach, train.rail + 8)
          ..lineTo(lamp.dx, lamp.dy + 3)
          ..close(),
        paint,
      ),
    );
    _shaded(
      ui.Gradient.linear(Offset(lamp.dx, 0), Offset(lamp.dx + _railShine, 0), [
        light.withValues(alpha: _railShineAlpha),
        light.withValues(alpha: 0),
      ]),
      (paint) => canvas.drawRect(
        Rect.fromLTWH(lamp.dx, train.rail - .2, _railShine, 1.4),
        paint,
      ),
    );
  }

  void _paintCar(
    Canvas canvas,
    _Car car,
    double left,
    double top,
    _Train train,
    LinkPalette palette, {
    required bool hovered,
  }) {
    final width = train.carWidth;
    canvas.drawRect(
      Rect.fromLTWH(left + width, train.bottom - 9, _carGap, 2.5),
      _fill(_tint(palette, .1)),
    );
    _paintPantograph(canvas, car, left + width / 2, top, train, palette);
    _paintSpill(canvas, car, left, width, train, palette);
    final body = RRect.fromLTRBR(
      left,
      top,
      left + width,
      train.bottom,
      const Radius.circular(_corner),
    );
    _paintBody(canvas, car, body, train, palette);
    _paintWindows(canvas, car, body, palette);
    _paintLamps(canvas, car, body, train, palette);
    if (hovered) {
      canvas.drawRRect(
        body.inflate(.5),
        _stroke(palette.foreground.withValues(alpha: _hoverAlpha)),
      );
    }
    _paintSmoke(canvas, car, body, palette);
    _paintBogie(canvas, left + width * .24, train.bottom + 1, palette);
    _paintBogie(canvas, left + width * .76, train.bottom + 1, palette);
    if (car.pop > 0) {
      _paintPop(canvas, car.pop, Offset(left + width / 2, top), palette);
    }
  }

  /// A diamond pantograph standing up from the roof, as far toward the
  /// wire as [_Car.arm] lifts it, and the sparks an answer throws off.
  void _paintPantograph(
    Canvas canvas,
    _Car car,
    double x,
    double roof,
    _Train train,
    LinkPalette palette,
  ) {
    final working = car.member.state == ProgramState.working;
    final color = working ? palette.working : _tint(palette, .3);
    final height = (roof - train.wire) * car.arm + 3 * (1 - car.arm);
    final tip = roof - height;
    canvas
      ..drawPath(
        Path()
          ..moveTo(x - _pantoWidth, roof)
          ..lineTo(x - 1, roof - height / 2)
          ..lineTo(x - _pantoWidth, tip)
          ..moveTo(x + 2, roof)
          ..lineTo(x - 1, roof - height / 2),
        _stroke(color.withValues(alpha: working ? .85 : 1), width: 1.1),
      )
      ..drawRect(
        Rect.fromLTWH(x - _panHead, tip - 1, _panHead, 1.6),
        _fill(color),
      );
    final contact = Offset(x - 5, train.wire);
    if (working && car.arm > .95) {
      paintGlow(
        canvas,
        _brush,
        contact,
        _contactGlow,
        palette.working,
        strength: _contactStrength,
      );
    }
    if (car.spark > 0) _paintSparks(canvas, contact, car.spark, palette);
  }

  void _paintSparks(
    Canvas canvas,
    Offset at,
    double spark,
    LinkPalette palette,
  ) {
    paintGlow(
      canvas,
      _brush,
      at,
      _sparkGlow * spark,
      palette.working,
      strength: _sparkGlowStrength * spark,
    );
    final line = _stroke(
      Color.lerp(
        palette.working,
        palette.foreground,
        _sparkWhite,
      )!.withValues(alpha: _sparkAlpha * spark),
      width: .9,
    );
    for (var k = 0; k < _sparkLines; k++) {
      final angle = _flicker.nextDouble() * 2 * pi;
      final reach = 2 + _flicker.nextDouble() * _sparkReach * spark;
      canvas.drawLine(at, at + Offset(cos(angle), sin(angle)) * reach, line);
    }
  }

  /// The colour a carriage's [k]th window is lit, or null when it is dark.
  Color? _window(_Car car, int k, LinkPalette palette) =>
      switch (car.member.state) {
        ProgramState.working => palette.working.withValues(
          alpha:
              _shimmerBase +
              _shimmerDepth * sin(_clock * _shimmerSpeed + k + car.phase),
        ),
        ProgramState.blocked => palette.blocked.withValues(
          alpha: _waitBase + _waitDepth * sin(_clock * _waitSpeed),
        ),
        ProgramState.done => _warm(palette).withValues(alpha: _doneWindowAlpha),
        ProgramState.idle || ProgramState.error => null,
      };

  /// Lit windows cast a little of their light down onto the ballast.
  void _paintSpill(
    Canvas canvas,
    _Car car,
    double left,
    double width,
    _Train train,
    LinkPalette palette,
  ) {
    final light = _window(car, 0, palette);
    if (light == null) return;
    _shaded(
      ui.Gradient.linear(
        Offset(0, train.rail),
        Offset(0, train.rail + _spillDepth),
        [light.withValues(alpha: _spillAlpha), light.withValues(alpha: 0)],
      ),
      (paint) => canvas.drawRect(
        Rect.fromLTWH(left + 2, train.rail, width - 4, _spillDepth),
        paint,
      ),
    );
  }

  void _paintBody(
    Canvas canvas,
    _Car car,
    RRect body,
    _Train train,
    LinkPalette palette,
  ) {
    final state = car.member.state;
    _shaded(
      ui.Gradient.linear(Offset(0, body.top), Offset(0, body.bottom), [
        _tint(palette, state == ProgramState.idle ? _idleBodyTop : _bodyTop),
        _tint(palette, _bodyBottom),
      ]),
      (paint) => canvas.drawRRect(body, paint),
    );
    final Rect(:left, :top, :right, :bottom, :width) = body.outerRect;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          left + 1,
          top - 1.5,
          right - 1,
          top + 1.5,
          const Radius.circular(1.5),
        ),
        _fill(_tint(palette, _roofTint)),
      )
      ..drawRect(
        Rect.fromLTWH(left + 2, top + 1.5, width - 4, .8),
        _fill(palette.foreground.withValues(alpha: .1)),
      )
      ..drawRect(
        Rect.fromLTWH(left + 1, bottom - 7, width - 2, 1.3),
        _fill(_belt(state, palette)),
      )
      ..drawRect(
        Rect.fromLTWH(left + 1, bottom - 4, width - 2, 4),
        _fill(_shade(palette, _floorShade)),
      );
  }

  /// The thin line along a carriage's side, in its session's colour.
  Color _belt(ProgramState state, LinkPalette palette) => switch (state) {
    ProgramState.idle => _tint(palette, .14),
    ProgramState.done => palette.done.withValues(alpha: .55),
    _ => palette.color(state).withValues(alpha: _beltAlpha),
  };

  void _paintWindows(Canvas canvas, _Car car, RRect body, LinkPalette palette) {
    final Rect(:left, :top, :width, :height) = body.outerRect;
    final count = max(1, ((width - 2 * _windowInset) / _windowPitch).floor());
    final pitch = (width - 2 * _windowInset) / count;
    final pane = Size(pitch - 2.8, max(4, height * _windowShare));
    for (var k = 0; k < count; k++) {
      final rect =
          Offset(left + _windowInset + k * pitch + 1.4, top + _windowTop) &
          pane;
      final window = RRect.fromRectAndRadius(rect, const Radius.circular(1.2));
      canvas.drawRRect(
        window.inflate(.6),
        _fill(_shade(palette, _windowFrameShade)),
      );
      final light = _window(car, k, palette);
      if (light == null) {
        canvas.drawRRect(
          window,
          _fill(
            _tint(palette, car.member.state == ProgramState.error ? .02 : .05),
          ),
        );
        continue;
      }
      canvas
        ..drawRRect(
          window.inflate(1),
          _fill(light.withValues(alpha: light.a * _windowGlowAlpha))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _windowBlur),
        )
        ..drawRRect(window, _fill(light))
        ..drawRect(
          Rect.fromLTWH(
            rect.left + .6,
            rect.top + .6,
            rect.width * .35,
            rect.height - 1.2,
          ),
          _fill(palette.foreground.withValues(alpha: .18)),
        );
    }
  }

  void _paintLamps(
    Canvas canvas,
    _Car car,
    RRect body,
    _Train train,
    LinkPalette palette,
  ) {
    final Rect(:left, :top, :width) = body.outerRect;
    switch (car.member.state) {
      case ProgramState.blocked:
        final on = _clock % 1 < _blinkOn;
        final at = Offset(left + width * .18, top - 4);
        if (on) {
          paintGlow(canvas, _brush, at, 5, palette.blocked, strength: .55);
        }
        canvas.drawCircle(
          at,
          _lampRadius,
          _fill(
            on
                ? palette.blocked
                : palette.blocked.withValues(alpha: _lampAlphaOff),
          ),
        );
      case ProgramState.done:
        final at = Offset(left + 3, train.bottom - 10);
        paintGlow(canvas, _brush, at, 2.6, palette.done, strength: .5);
        canvas.drawCircle(at, _tailLamp, _fill(palette.done));
      case ProgramState.error:
        final dim = _chance(_flickerChance);
        canvas.drawRRect(
          body.deflate(.5),
          _stroke(palette.error.withValues(alpha: dim ? .25 : .8)),
        );
      case ProgramState.working || ProgramState.idle:
        break;
    }
  }

  void _paintSmoke(Canvas canvas, _Car car, RRect body, LinkPalette palette) {
    for (final puff in car.smoke) {
      final t = puff.age / _smokeLife;
      final at = Offset(
        body.left +
            body.width * puff.across -
            t * _speed * _smokeDrag +
            sin(t * 5) * 2,
        body.top - 2 - t * _smokeRise,
      );
      final radius = 2 + t * _smokeGrow;
      _shaded(
        ui.Gradient.radial(at, radius, [
          palette.idle.withValues(alpha: _smokeAlpha * (1 - t)),
          palette.idle.withValues(alpha: 0),
        ]),
        (paint) => canvas.drawCircle(at, radius, paint),
      );
    }
  }

  /// Two wheels under a frame, their spokes turning with the ground.
  void _paintBogie(Canvas canvas, double x, double y, LinkPalette palette) {
    const r = _wheelRadius;
    canvas.drawRect(
      Rect.fromLTWH(
        x - r * _frameReach,
        y - r - _frameHeight / 2,
        r * _frameReach * 2,
        _frameHeight,
      ),
      _fill(_shade(palette, _frameShade)),
    );
    final angle = _dist / r;
    final spoke = Offset(cos(angle), sin(angle)) * r * _spokeShare;
    for (final cx in [x - r * _wheelSpread, x + r * _wheelSpread]) {
      final hub = Offset(cx, y);
      canvas
        ..drawCircle(hub, r, _fill(_tint(palette, _wheelTint)))
        ..drawCircle(hub, r * _hubShare, _fill(_tint(palette, _hubTint)))
        ..drawLine(
          hub - spoke,
          hub + spoke,
          _stroke(_shade(palette, _frameShade), width: _hangerWidth),
        );
    }
  }

  void _paintLoco(
    Canvas canvas,
    _Train train,
    double top,
    LinkPalette palette,
  ) {
    final body = Rect.fromLTRB(
      train.front - train.loco,
      top,
      train.front,
      train.bottom,
    );
    _shaded(
      ui.Gradient.linear(Offset(0, top), Offset(0, body.bottom), [
        _tint(palette, _roofTint),
        _tint(palette, _bodyBottom),
      ]),
      (paint) => canvas.drawPath(_locoOutline(body), paint),
    );
    _paintCab(canvas, body.right, top, body.height, palette);
    canvas
      ..drawRect(
        Rect.fromLTWH(body.left + 1, body.bottom - 7, train.loco - 2, 1.3),
        _fill(palette.working.withValues(alpha: _beltAlpha)),
      )
      ..drawRect(
        Rect.fromLTWH(body.left + 1, body.bottom - 4, train.loco - 2, 4),
        _fill(_shade(palette, _floorShade)),
      );
    _paintHeadlamp(canvas, train, palette);
    _paintBogie(canvas, body.left + train.loco * .26, body.bottom + 1, palette);
    _paintBogie(canvas, body.left + train.loco * .74, body.bottom + 1, palette);
    _paintReadout(canvas, body.left, top, train, palette);
  }

  /// The locomotive's flat back and streamlined nose, filling [body].
  Path _locoOutline(Rect body) {
    final Rect(:left, :top, :right, :bottom, :height) = body;
    return Path()
      ..moveTo(left + _corner, top)
      ..lineTo(right - _noseLength, top)
      ..cubicTo(
        right - _noseCurve,
        top + 1,
        right,
        top + height * _noseRise,
        right,
        top + height * _noseFoot,
      )
      ..lineTo(right, bottom)
      ..lineTo(left, bottom)
      ..lineTo(left, top + _corner)
      ..quadraticBezierTo(left, top, left + _corner, top)
      ..close();
  }

  void _paintHeadlamp(Canvas canvas, _Train train, LinkPalette palette) {
    final lamp = Offset(train.front - 2, train.bottom - _lampRise);
    paintGlow(
      canvas,
      _brush,
      lamp,
      _headlampGlow,
      _lampLight(palette),
      strength: _headlampStrength,
    );
    canvas.drawCircle(lamp, 2, _fill(palette.foreground));
  }

  /// The headlamp's warm white.
  Color _lampLight(LinkPalette palette) =>
      Color.lerp(palette.foreground, palette.blocked, _lampWarmth)!;

  /// The driver's windscreen, a streak of reflection across it.
  void _paintCab(
    Canvas canvas,
    double right,
    double top,
    double height,
    LinkPalette palette,
  ) {
    canvas
      ..drawPath(
        Path()
          ..moveTo(right - 21, top + 4)
          ..lineTo(right - 10, top + 4)
          ..quadraticBezierTo(
            right - 3,
            top + height * .3,
            right - 3,
            top + height * .42,
          )
          ..lineTo(right - 21, top + height * .42)
          ..close(),
        _fill(_shade(palette, _floorShade)),
      )
      ..drawLine(
        Offset(right - 17, top + height * .38),
        Offset(right - 12, top + 6),
        _stroke(palette.foreground.withValues(alpha: .25)),
      );
  }

  /// The speed and how many carriages draw power, on the locomotive's
  /// side.
  void _paintReadout(
    Canvas canvas,
    double left,
    double top,
    _Train train,
    LinkPalette palette,
  ) {
    final room = max(train.loco - 28, 1.0);
    final speed = _speedLabel.of(
      '${_speed.round()} km/h',
      TextStyle(
        fontSize: _hudFontSize,
        fontWeight: FontWeight.w600,
        color: palette.working,
      ),
      room,
    );
    speed.paint(canvas, Offset(left + 5, top + 3));
    _pullLabel
        .of(
          '⚡$_working',
          TextStyle(
            fontSize: _hudFontSize,
            color: palette.foreground.withValues(alpha: .6),
          ),
          room,
        )
        .paint(canvas, Offset(left + 5, top + 3 + speed.height));
  }

  /// A "+1" rising over a carriage that just answered.
  void _paintPop(Canvas canvas, double pop, Offset roof, LinkPalette palette) {
    final text = _pop.of(
      '+1',
      TextStyle(
        fontSize: _popFontSize,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      double.infinity,
    );
    final origin = Offset(
      roof.dx - text.width / 2,
      roof.dy - _popGap - text.height - (1 - pop) * _popLift,
    );
    canvas.saveLayer(
      origin & text.size,
      Paint()..color = _black.withValues(alpha: pop),
    );
    text.paint(canvas, origin);
    canvas.restore();
  }

  void _paintName(
    Canvas canvas,
    _Car car,
    double left,
    _Train train,
    Size size,
    LinkPalette palette,
  ) {
    final name = car.member.name;
    final width = train.carWidth;
    final label = car.label.of(
      width >= _countSpacing ? '$name ${car.answers}' : name,
      linkNameStyle(car.member.state, palette, fontSize: _labelFontSize),
      width + _carGap,
    );
    paintLinkName(
      canvas,
      label,
      Offset(
        left + width / 2 - label.width / 2,
        size.height - _labelBottomInset - label.height,
      ),
      palette,
    );
  }

  /// The carriage whose column runs beneath [point], from the wire down.
  @override
  String? memberAt(Offset point, Size size) {
    final train = _trainIn(size);
    if (point.dy < train.wire) return null;
    for (final (index, id) in _cars.keys.indexed) {
      final left = train.carLeft(index);
      if (point.dx >= left && point.dx <= left + train.carWidth) return id;
    }
    return null;
  }

  @override
  void dispose() {
    for (final car in _cars.values) {
      car.label.dispose();
    }
    _cars.clear();
    _speedLabel.dispose();
    _pullLabel.dispose();
    _pop.dispose();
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

/// One session's carriage. A buffer: its state is what it is for.
class _Car {
  _Car(this.phase, {required this.arm});

  late LinkMember member;

  /// Where its windows' shimmer starts.
  final double phase;

  /// How far its pantograph stands raised, from 0 to 1.
  double arm;

  /// How freshly sparks flew off its pantograph, from 1 to 0.
  double spark = 0;

  /// How freshly its "+1" rose, from 1 to 0.
  double pop = 0;

  int answers = 0;

  final smoke = <_Puff>[];

  final label = LinkLabel();
}

/// A puff of smoke off a failed carriage's roof: where along the roof it
/// rose, and how long ago.
class _Puff {
  _Puff(this.across);

  final double across;
  double age = 0;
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

/// The train in one picture: the rail, the carriages' roofs and floors,
/// the wire overhead, the locomotive's nose and length, and the width each
/// carriage has.
class _Train {
  const _Train({
    required this.rail,
    required this.bottom,
    required this.top,
    required this.wire,
    required this.front,
    required this.loco,
    required this.carWidth,
  });

  final double rail;
  final double bottom;
  final double top;
  final double wire;
  final double front;
  final double loco;
  final double carWidth;

  /// The left edge of the [index]th carriage behind the locomotive.
  double carLeft(int index) =>
      front -
      loco -
      NightTrain._carGap -
      (index + 1) * (carWidth + NightTrain._carGap) +
      NightTrain._carGap;
}
