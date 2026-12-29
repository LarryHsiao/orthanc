import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_train_light.dart';
import 'link_night_train_scenery.dart';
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
/// red outline, smoke rising from its roof. Lit windows and the headlamp
/// pool their light on the ballast. Under each carriage are its session's
/// name and how many answers it has finished since the pane opened.
class NightTrain implements LinkDisplay {
  NightTrain({Random? random})
    : _random = random ?? Random(),
      _flicker = Random() {
    _scenery = TrainScenery(_random);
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

  /// The headlamp sits this far above the floor, a warm white glow.
  static const _lampRise = 10.0;
  static const _lampWarmth = .15;
  static const _headlampGlow = 5.0;
  static const _headlampStrength = .7;

  /// The locomotive's nose starts this far back from its front and curves
  /// down to [_noseFoot] of its height.
  static const _noseLength = 26.0;
  static const _noseCurve = 7.0;
  static const _noseRise = .35;
  static const _noseFoot = .62;

  /// The beam reaches [_beamReach] ahead, spreading [_beamAbove] over the
  /// lamp; it lays a pool [_groundPool] long on the ballast and a shine
  /// [_railShine] long on the rail.
  static const _beamReach = 180.0;
  static const _beamAbove = 16.0;
  static const _beamAlpha = .42;
  static const _groundPool = Size(80, 6);
  static const _groundPoolAlpha = .3;
  static const _railShine = 140.0;
  static const _railShineAlpha = .55;

  static const _railInset = 26.0;
  static const _wheelDrop = 7.0;
  static const _minCarHeight = 22.0;
  static const _maxCarHeight = 44.0;
  static const _carHeightShare = .22;
  static const _carGap = 5.0;

  /// A carriage is never narrower than this; past about forty sessions on
  /// a pane a thousand pixels wide, the rearmost run off its left edge.
  static const _minCarWidth = 16.0;

  /// Room the train leaves before the locomotive when it shares the pane
  /// out among the carriages.
  static const _locoGap = 12.0;
  static const _maxCarWidth = 84.0;
  static const _trainShare = .9;
  static const _frontShare = .93;
  static const _locoMax = 112.0;
  static const _locoShare = .12;
  static const _minWireRise = 16.0;
  static const _wireRiseShare = .55;

  static const _bodyTop = .2;
  static const _idleBodyTop = .14;
  static const _bodyBottom = .08;
  static const _roofTint = .26;
  static const _roofHeight = 3.0;
  static const _corner = 5.0;
  static const _foot = 2.0;
  static const _rimAlpha = .16;
  static const _ventPitch = 16.0;
  static const _ventSize = Size(5, 1.6);

  /// From this width a carriage has a door at each end, [_doorWidth] wide
  /// and [_doorInset] in from its end.
  static const _doorFrom = 46.0;
  static const _doorWidth = 6.0;
  static const _doorInset = 3.0;
  static const _doorShade = .3;

  static const _windowPitch = 11.0;
  static const _windowInset = 4.0;
  static const _windowTop = 6.0;
  static const _windowShare = .32;
  static const _windowBlur = 4.0;
  static const _windowGlowAlpha = .55;
  static const _doneWindowAlpha = .75;

  /// A working carriage's windows shimmer about [_shimmerBase]; a blocked
  /// one's pulse quicker about [_waitBase].
  static const _shimmerBase = .6;
  static const _shimmerDepth = .22;
  static const _shimmerSpeed = 3.0;
  static const _waitBase = .5;
  static const _waitDepth = .2;
  static const _waitSpeed = 6.0;

  /// Lit windows pool their light on the ballast beneath, [_spillDepth]
  /// deep; every carriage casts a shadow there too.
  static const _spillDepth = 7.0;
  static const _spillAlpha = .4;
  static const _shadowAlpha = .45;
  static const _beltHeight = 1.8;
  static const _beltAlpha = .85;
  static const _beltGlow = 2.5;
  static const _hoverAlpha = .55;

  /// The bellows joining a carriage to the next, as shares of its height.
  static const _gangwayTop = .22;
  static const _gangwayShade = .1;

  static const _pantoWidth = 6.0;
  static const _pantoStroke = 1.4;
  static const _panHead = 12.0;
  static const _contactGlow = 2.5;
  static const _contactStrength = .4;
  static const _sparkFade = 2.2;
  static const _sparkLines = 8;
  static const _sparkReach = 10.0;
  static const _sparkGlow = 7.5;
  static const _sparkGlowStrength = .65;
  static const _sparkWhite = .7;
  static const _sparkAlpha = .9;
  static const _arcRate = 2.4;

  static const _blinkOn = .6;
  static const _lampRadius = 2.8;
  static const _lampAlphaOff = .35;
  static const _tailLamp = 1.8;

  static const _flickerChance = .15;
  static const _smokeRate = 12.0;
  static const _smokeLife = 1 / .6;
  static const _smokeRise = 30.0;
  static const _smokeGrow = 8.0;
  static const _smokeDrag = .35;
  static const _smokeAlpha = .42;

  static const _wheelRadius = 3.6;

  /// The rail's head stands this far above the line [TrainLayout.rail].
  static const _railTop = .9;

  /// A carriage narrower than this rides on smaller bogies, down to
  /// [_minBogie] of their size, so crowded wheels do not run together.
  static const _bogieWidth = 72.0;
  static const _minBogie = .6;

  /// A bogie's frame reaches [_frameReach] wheel radii either side; its
  /// wheels sit [_wheelSpread] radii out.
  static const _frameReach = 2.6;
  static const _frameHeight = 2.6;
  static const _wheelSpread = 1.35;
  static const _spokeShare = .8;
  static const _hubShare = .35;
  static const _wheelTint = .16;
  static const _rimTint = .32;
  static const _hubTint = .38;

  /// How far toward black the floors, frames and window frames are drawn.
  static const _floorShade = .3;
  static const _frameShade = .2;
  static const _windowFrameShade = .25;
  static const _bobSpeed = 13.0;
  static const _bobHeight = .6;
  static const _bobFull = 120.0;

  static const _labelFontSize = 10.0;
  static const _labelBottomInset = 5.0;
  static const _countSpacing = 54.0;

  /// Neighbouring name plates keep at least this far apart.
  static const _plateGap = 2.0;

  /// The locomotive's readout: the speed large, the carriages drawing
  /// power beneath it, on a dark panel [_panelPad] around them.
  static const _speedFontSize = 12.0;
  static const _pullFontSize = 9.5;
  static const _panelPad = 3.0;
  static const _panelShade = .45;
  static const _cabRoom = 34.0;

  /// A locomotive with less room than this beside its cab shows no
  /// readout: it would hold no more than an ellipsis.
  static const _readoutMin = 30.0;

  static const _popFontSize = 11.0;
  static const _popFade = .9;
  static const _popLift = 14.0;
  static const _popGap = 12.0;

  static const _black = Color(0xFF000000);

  final Random _random;

  /// For sparks, smoke and flicker, so they never shift the [_random]
  /// sequence a test seeds.
  final Random _flicker;
  late final TrainScenery _scenery;
  final _cars = <String, _Car>{};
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
  void answer(String id, {Duration took = Duration.zero}) {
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

  TrainLayout _trainIn(Size size) {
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
    return TrainLayout(
      rail: rail,
      bottom: bottom,
      top: top,
      wire: top - max(_minWireRise, carHeight * _wireRiseShare),
      front: size.width * _frontShare,
      loco: loco,
      carWidth: room.clamp(_minCarWidth, _maxCarWidth),
      gap: _carGap,
    );
  }

  /// The middle of session [id]'s carriage in a picture of [size].
  @visibleForTesting
  Offset carAt(String id, Size size) {
    final train = _trainIn(size);
    final left = train.carLeft(_cars.keys.toList().indexOf(id));
    return Offset(left + train.carWidth / 2, (train.top + train.bottom) / 2);
  }

  /// The plate session [id]'s name sits on in a picture of [size].
  @visibleForTesting
  Rect plateOf(String id, Size size, LinkPalette palette) {
    final train = _trainIn(size);
    final car = _cars[id]!;
    final left = train.carLeft(_cars.keys.toList().indexOf(id));
    final label = _label(car, train, palette);
    return linkNamePlate(_nameAt(label, left, train, size), label.size);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    final train = _trainIn(size);
    _scenery
      ..paintBack(
        canvas,
        size,
        train,
        palette,
        clock: _clock,
        dist: _dist,
        speed: _speed,
      )
      ..paintTrack(canvas, size, train, palette, _dist);
    _paintBeam(canvas, train, palette);
    for (final (index, car) in _cars.values.indexed) {
      _paintGround(canvas, car, train.carLeft(index), train, palette);
    }
    _paintGround(canvas, null, train.front - train.loco, train, palette);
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

  /// The headlamp's warm white.
  Color _lampLight(LinkPalette palette) =>
      Color.lerp(palette.foreground, palette.blocked, _lampWarmth)!;

  /// The headlamp's beam, the pool it lays on the ballast ahead and the
  /// shine it lays along the rail.
  void _paintBeam(Canvas canvas, TrainLayout train, LinkPalette palette) {
    final lamp = Offset(train.front - 1, train.bottom - _lampRise);
    final light = _lampLight(palette);
    paintTrainBeam(
      canvas,
      _brush,
      lamp,
      _beamReach,
      _beamAbove,
      train.rail - lamp.dy + 6,
      light,
      _beamAlpha,
    );
    paintTrainPool(
      canvas,
      _brush,
      Offset(lamp.dx + _groundPool.width * .8, train.rail + 2),
      _groundPool,
      light,
      _groundPoolAlpha,
    );
    _shaded(
      ui.Gradient.linear(Offset(lamp.dx, 0), Offset(lamp.dx + _railShine, 0), [
        light.withValues(alpha: _railShineAlpha),
        light.withValues(alpha: 0),
      ]),
      (paint) => canvas.drawRect(
        Rect.fromLTWH(lamp.dx, train.rail - .9, _railShine, 1),
        paint,
      ),
    );
  }

  /// Under the carriage [car] at [left] — or the locomotive, when [car] is
  /// null — its shadow on the ballast and the light its windows spill.
  void _paintGround(
    Canvas canvas,
    _Car? car,
    double left,
    TrainLayout train,
    LinkPalette palette,
  ) {
    final width = car == null ? train.loco : train.carWidth;
    final middle = left + width / 2;
    paintTrainPool(
      canvas,
      _brush,
      Offset(middle, train.rail + 1.5),
      Size(width * .6, 3.5),
      _black,
      _shadowAlpha,
      core: .4,
    );
    final light = car == null ? null : _window(car, 0, palette);
    if (light == null) return;
    paintTrainPool(
      canvas,
      _brush,
      Offset(middle, train.rail + 3),
      Size(width * .62, _spillDepth),
      light.withValues(alpha: 1),
      _spillAlpha * light.a,
      core: .2,
    );
  }

  void _paintCar(
    Canvas canvas,
    _Car car,
    double left,
    double top,
    TrainLayout train,
    LinkPalette palette, {
    required bool hovered,
  }) {
    final width = train.carWidth;
    _paintGangway(canvas, left + width, top, train, palette);
    _paintPantograph(canvas, car, left + width / 2, top, train, palette);
    final body = RRect.fromLTRBAndCorners(
      left,
      top,
      left + width,
      train.bottom,
      topLeft: const Radius.circular(_corner),
      topRight: const Radius.circular(_corner),
      bottomLeft: const Radius.circular(_foot),
      bottomRight: const Radius.circular(_foot),
    );
    _paintBody(canvas, car.member.state, body, palette);
    _paintWindows(canvas, car, body, palette);
    _paintLamps(canvas, car, body, train, palette);
    if (hovered) {
      canvas.drawRRect(
        body.inflate(1),
        _stroke(palette.foreground.withValues(alpha: _hoverAlpha), width: 1.2),
      );
    }
    _paintSmoke(canvas, car, body, palette);
    _paintUnderframe(canvas, left, width, train.bottom, train.rail, palette);
    if (car.pop > 0) {
      _paintPop(canvas, car.pop, Offset(left + width / 2, top), palette);
    }
  }

  /// The bellows between the carriage ending at [left] and whatever runs
  /// ahead of it.
  void _paintGangway(
    Canvas canvas,
    double left,
    double top,
    TrainLayout train,
    LinkPalette palette,
  ) {
    final rect = Rect.fromLTRB(
      left,
      top + (train.bottom - top) * _gangwayTop,
      left + _carGap + 1,
      train.bottom - 3,
    );
    canvas.drawRect(rect, _fill(trainShade(palette, _gangwayShade)));
    final fold = _stroke(trainShade(palette, _floorShade), width: .6);
    for (var x = rect.left + 1.5; x < rect.right; x += 1.6) {
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), fold);
    }
  }

  /// A diamond pantograph standing up from the roof on its insulators, as
  /// far toward the wire as [_Car.arm] lifts it, and the sparks an answer
  /// throws off.
  void _paintPantograph(
    Canvas canvas,
    _Car car,
    double x,
    double roof,
    TrainLayout train,
    LinkPalette palette,
  ) {
    final working = car.member.state == ProgramState.working;
    final color = working ? palette.working : trainTint(palette, .32);
    final base = roof - _roofHeight;
    final height = (base - train.wire) * car.arm + 3 * (1 - car.arm);
    final tip = base - height;
    final insulator = _fill(trainTint(palette, .3));
    canvas
      ..drawRect(
        Rect.fromLTWH(x - _pantoWidth - 1, base - 1, 2.5, 1.6),
        insulator,
      )
      ..drawRect(Rect.fromLTWH(x + 1, base - 1, 2.5, 1.6), insulator)
      ..drawPath(
        Path()
          ..moveTo(x - _pantoWidth, base)
          ..lineTo(x - 1, base - height / 2)
          ..lineTo(x - _pantoWidth, tip)
          ..moveTo(x + 2, base)
          ..lineTo(x - 1, base - height / 2),
        _stroke(color.withValues(alpha: working ? .9 : 1), width: _pantoStroke),
      )
      ..drawPath(
        Path()
          ..moveTo(x - _pantoWidth - _panHead / 2 - 1.5, tip + 1.5)
          ..lineTo(x - _pantoWidth - _panHead / 2, tip)
          ..lineTo(x - _pantoWidth + _panHead / 2, tip)
          ..lineTo(x - _pantoWidth + _panHead / 2 + 1.5, tip + 1.5),
        _stroke(color, width: 1.6),
      );
    final contact = Offset(x - _pantoWidth, train.wire);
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
        ProgramState.done => trainWarm(
          palette,
        ).withValues(alpha: _doneWindowAlpha),
        ProgramState.idle || ProgramState.error => null,
      };

  /// The body, its curved roof with vents along it, the moonlight on its
  /// upper edge, its belt line in the session's colour and its floor.
  void _paintBody(
    Canvas canvas,
    ProgramState state,
    RRect body,
    LinkPalette palette,
  ) {
    final Rect(:left, :top, :right, :bottom, :width) = body.outerRect;
    _shaded(
      ui.Gradient.linear(Offset(0, top), Offset(0, bottom), [
        trainTint(
          palette,
          state == ProgramState.idle ? _idleBodyTop : _bodyTop,
        ),
        trainTint(palette, _bodyBottom),
      ]),
      (paint) => canvas.drawRRect(body, paint),
    );
    final roof = RRect.fromLTRBR(
      left + 2,
      top - _roofHeight,
      right - 2,
      top + 2,
      const Radius.circular(_roofHeight),
    );
    canvas.drawRRect(roof, _fill(trainTint(palette, _roofTint)));
    if (width >= 2 * _ventPitch) {
      final vent = _fill(trainTint(palette, _roofTint * 1.3));
      for (
        var x = left + _ventPitch * .7;
        x < right - _ventPitch * .6;
        x += _ventPitch
      ) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Offset(
                  x - _ventSize.width / 2,
                  top - _roofHeight - _ventSize.height + .4,
                ) &
                _ventSize,
            const Radius.circular(.8),
          ),
          vent,
        );
      }
    }
    canvas.drawLine(
      Offset(left + _corner, top + .6),
      Offset(right - _corner, top + .6),
      _stroke(palette.foreground.withValues(alpha: _rimAlpha), width: .8),
    );
    _paintBelt(
      canvas,
      state,
      Rect.fromLTWH(left + 1, bottom - 8, width - 2, _beltHeight),
      palette,
    );
    canvas.drawRect(
      Rect.fromLTWH(left, bottom - 4, width, 4),
      _fill(trainShade(palette, _floorShade)),
    );
  }

  /// The line along a side in its session's colour, glowing while it works.
  void _paintBelt(
    Canvas canvas,
    ProgramState state,
    Rect belt,
    LinkPalette palette,
  ) {
    final colour = _belt(state, palette);
    if (state == ProgramState.working) {
      canvas.drawRect(
        belt.inflate(.5),
        _fill(colour.withValues(alpha: .5))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _beltGlow),
      );
    }
    canvas.drawRect(belt, _fill(colour));
  }

  /// The thin line along a carriage's side, in its session's colour.
  Color _belt(ProgramState state, LinkPalette palette) => switch (state) {
    ProgramState.idle => trainTint(palette, .16),
    ProgramState.done => palette.done.withValues(alpha: .6),
    _ => palette.color(state).withValues(alpha: _beltAlpha),
  };

  /// The windows along the side and, on a carriage wide enough, a door at
  /// each end with a small window of its own.
  void _paintWindows(Canvas canvas, _Car car, RRect body, LinkPalette palette) {
    final Rect(:left, :right, :top, :bottom, :width, :height) = body.outerRect;
    final doors = width >= _doorFrom;
    final inset = doors ? _doorInset + _doorWidth + 2 : _windowInset;
    final count = max(1, ((width - 2 * inset) / _windowPitch).floor());
    final pitch = (width - 2 * inset) / count;
    final pane = Size(pitch - 2.8, max(4, height * _windowShare));
    for (var k = 0; k < count; k++) {
      final rect =
          Offset(left + inset + k * pitch + 1.4, top + _windowTop) & pane;
      _paintWindow(canvas, car, rect, k, palette);
    }
    if (!doors) return;
    for (final x in [left + _doorInset, right - _doorInset - _doorWidth]) {
      final door = Rect.fromLTRB(
        x,
        top + _windowTop - 1.5,
        x + _doorWidth,
        bottom - 4.5,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(door, const Radius.circular(1)),
        _stroke(trainShade(palette, _doorShade), width: .8),
      );
      _paintWindow(
        canvas,
        car,
        Rect.fromLTWH(
          door.left + 1.4,
          top + _windowTop,
          _doorWidth - 2.8,
          pane.height * .8,
        ),
        count,
        palette,
      );
    }
  }

  /// One window at [rect], the [k]th along: dark glass, or lit glass
  /// glowing out into the night with a streak of reflection across it.
  void _paintWindow(
    Canvas canvas,
    _Car car,
    Rect rect,
    int k,
    LinkPalette palette,
  ) {
    final window = RRect.fromRectAndRadius(rect, const Radius.circular(1.4));
    canvas.drawRRect(
      window.inflate(.7),
      _fill(trainShade(palette, _windowFrameShade)),
    );
    final light = _window(car, k, palette);
    if (light == null) {
      canvas.drawRRect(
        window,
        _fill(
          trainTint(
            palette,
            car.member.state == ProgramState.error ? .02 : .06,
          ),
        ),
      );
      return;
    }
    canvas.drawRRect(
      window.inflate(1.2),
      _fill(light.withValues(alpha: light.a * _windowGlowAlpha))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _windowBlur),
    );
    _shaded(
      ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
        Color.lerp(light, palette.foreground, .35)!.withValues(alpha: light.a),
        light,
      ]),
      (paint) => canvas.drawRRect(window, paint),
    );
    canvas.drawLine(
      Offset(rect.left + rect.width * .25, rect.bottom - .8),
      Offset(rect.left + rect.width * .6, rect.top + .8),
      _stroke(palette.foreground.withValues(alpha: .22), width: .7),
    );
  }

  void _paintLamps(
    Canvas canvas,
    _Car car,
    RRect body,
    TrainLayout train,
    LinkPalette palette,
  ) {
    final Rect(:left, :top, :width) = body.outerRect;
    switch (car.member.state) {
      case ProgramState.blocked:
        final on = _clock % 1 < _blinkOn;
        final at = Offset(left + width * .18, top - _roofHeight - 2.5);
        if (on) {
          paintGlow(canvas, _brush, at, 5.5, palette.blocked, strength: .6);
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
        final at = Offset(left + 2.5, train.bottom - 11);
        paintGlow(canvas, _brush, at, 2.8, palette.done, strength: .6);
        canvas.drawCircle(at, _tailLamp, _fill(palette.done));
      case ProgramState.error:
        final dim = _chance(_flickerChance);
        canvas.drawRRect(
          body.deflate(.5),
          _stroke(palette.error.withValues(alpha: dim ? .25 : .85), width: 1.2),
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
        body.top - _roofHeight - 1 - t * _smokeRise,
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

  /// The equipment slung between the bogies, and the bogies themselves,
  /// their wheels standing on the [rail].
  void _paintUnderframe(
    Canvas canvas,
    double left,
    double width,
    double bottom,
    double rail,
    LinkPalette palette,
  ) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        left + width * .36,
        bottom,
        left + width * .64,
        bottom + 3,
        const Radius.circular(1),
      ),
      _fill(trainShade(palette, _frameShade)),
    );
    final scale = (width / _bogieWidth).clamp(_minBogie, 1.0);
    final hub = rail - _railTop - _wheelRadius * scale;
    _paintBogie(canvas, left + width * .2, hub, scale, palette);
    _paintBogie(canvas, left + width * .8, hub, scale, palette);
  }

  /// Two wheels under a frame, [scale] of their full size, their spokes
  /// turning with the ground, the moon catching their rims.
  void _paintBogie(
    Canvas canvas,
    double x,
    double y,
    double scale,
    LinkPalette palette,
  ) {
    final r = _wheelRadius * scale;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x - r * _frameReach,
          y - r - _frameHeight / 2,
          r * _frameReach * 2,
          _frameHeight,
        ),
        const Radius.circular(1.2),
      ),
      _fill(trainShade(palette, _frameShade)),
    );
    final angle = _dist / r;
    final spoke = Offset(cos(angle), sin(angle)) * r * _spokeShare;
    final across = Offset(-spoke.dy, spoke.dx);
    for (final cx in [x - r * _wheelSpread, x + r * _wheelSpread]) {
      final hub = Offset(cx, y);
      final spokes = _stroke(trainShade(palette, _frameShade), width: .7);
      canvas
        ..drawCircle(hub, r, _fill(trainTint(palette, _wheelTint)))
        ..drawCircle(
          hub,
          r - .5,
          _stroke(trainTint(palette, _rimTint), width: .8),
        )
        ..drawLine(hub - spoke, hub + spoke, spokes)
        ..drawLine(hub - across, hub + across, spokes)
        ..drawCircle(hub, r * _hubShare, _fill(trainTint(palette, _hubTint)))
        ..drawArc(
          Rect.fromCircle(center: hub, radius: r - .5),
          -pi * .85,
          pi * .5,
          false,
          _stroke(palette.foreground.withValues(alpha: .3), width: .7),
        );
    }
  }

  void _paintLoco(
    Canvas canvas,
    TrainLayout train,
    double top,
    LinkPalette palette,
  ) {
    final body = Rect.fromLTRB(
      train.front - train.loco,
      top,
      train.front,
      train.bottom,
    );
    final outline = _locoOutline(body);
    _shaded(
      ui.Gradient.linear(Offset(0, top), Offset(0, body.bottom), [
        trainTint(palette, _roofTint),
        trainTint(palette, _bodyBottom),
      ]),
      (paint) => canvas.drawPath(outline, paint),
    );
    _paintLocoRoof(canvas, body, palette);
    canvas.drawLine(
      Offset(body.left + _corner, top + .6),
      Offset(body.right - _noseLength, top + .6),
      _stroke(palette.foreground.withValues(alpha: _rimAlpha), width: .8),
    );
    _paintCab(canvas, body, palette);
    canvas
      ..save()
      ..clipPath(outline);
    _paintBelt(
      canvas,
      _working > 0 ? ProgramState.working : ProgramState.idle,
      Rect.fromLTWH(body.left + 1, body.bottom - 8, train.loco, _beltHeight),
      palette,
    );
    canvas
      ..drawRect(
        Rect.fromLTWH(body.left, body.bottom - 4, train.loco, 4),
        _fill(trainShade(palette, _floorShade)),
      )
      ..restore();
    _paintHeadlamp(canvas, train, palette);
    _paintUnderframe(
      canvas,
      body.left,
      train.loco,
      body.bottom,
      train.rail,
      palette,
    );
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
      ..lineTo(right, bottom - _foot)
      ..quadraticBezierTo(right, bottom, right - _foot, bottom)
      ..lineTo(left, bottom)
      ..lineTo(left, top + _corner)
      ..quadraticBezierTo(left, top, left + _corner, top)
      ..close();
  }

  /// The equipment along the locomotive's roof.
  void _paintLocoRoof(Canvas canvas, Rect body, LinkPalette palette) {
    final box = _fill(trainTint(palette, _roofTint * 1.2));
    final room = body.width - _noseLength;
    for (final (from, to) in const [(.08, .3), (.38, .7)]) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          body.left + room * from,
          body.top - _roofHeight,
          body.left + room * to,
          body.top + 1,
          const Radius.circular(1.5),
        ),
        box,
      );
    }
  }

  void _paintHeadlamp(Canvas canvas, TrainLayout train, LinkPalette palette) {
    final lamp = Offset(train.front - 2, train.bottom - _lampRise);
    paintGlow(
      canvas,
      _brush,
      lamp,
      _headlampGlow,
      _lampLight(palette),
      strength: _headlampStrength,
    );
    canvas.drawCircle(lamp, 2.2, _fill(palette.foreground));
  }

  /// The driver's windscreen sweeping down the nose, lit faintly by the
  /// instruments while any carriage draws power, a streak of reflection
  /// across it.
  void _paintCab(Canvas canvas, Rect body, LinkPalette palette) {
    final Rect(:right, :top, :height) = body;
    final glass = Path()
      ..moveTo(right - _noseLength + 1, top + 4)
      ..lineTo(right - _noseCurve - 4, top + 4)
      ..quadraticBezierTo(
        right - 3,
        top + height * .28,
        right - 2.5,
        top + height * .44,
      )
      ..lineTo(right - _noseLength + 1, top + height * .44)
      ..close();
    final instruments = _working > 0 ? palette.working : palette.idle;
    _shaded(
      ui.Gradient.linear(
        Offset(right - _noseLength, top),
        Offset(right, top + height * .44),
        [
          trainShade(palette, _floorShade),
          Color.lerp(trainShade(palette, _floorShade), instruments, .25)!,
        ],
      ),
      (paint) => canvas.drawPath(glass, paint),
    );
    canvas
      ..drawPath(glass, _stroke(trainTint(palette, .3), width: .6))
      ..drawLine(
        Offset(right - _noseLength + 6, top + height * .4),
        Offset(right - _noseLength + 12, top + 5),
        _stroke(palette.foreground.withValues(alpha: .3)),
      );
  }

  /// The speed and how many carriages draw power, on a panel along the
  /// locomotive's side.
  void _paintReadout(
    Canvas canvas,
    double left,
    double top,
    TrainLayout train,
    LinkPalette palette,
  ) {
    final room = train.loco - _cabRoom - 2 * _panelPad;
    if (room < _readoutMin) return;
    final speed = _speedLabel.of(
      '${_speed.round()} km/h',
      TextStyle(
        fontSize: _speedFontSize,
        fontWeight: FontWeight.w700,
        color: palette.working,
      ),
      room,
    );
    final pull = _pullLabel.of(
      '⚡ $_working of ${_cars.length}',
      TextStyle(
        fontSize: _pullFontSize,
        color: palette.foreground.withValues(alpha: .65),
      ),
      room,
    );
    final at = Offset(left + 5 + _panelPad, top + 4 + _panelPad);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          at.dx - _panelPad,
          at.dy - _panelPad,
          max(speed.width, pull.width) + 2 * _panelPad,
          speed.height + pull.height + 2 * _panelPad,
        ),
        const Radius.circular(2.5),
      ),
      _fill(trainShade(palette, _panelShade)),
    );
    speed.paint(canvas, at);
    pull.paint(canvas, at + Offset(0, speed.height));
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

  /// Session [car]'s name — and its answers, when the carriage has room —
  /// no wider than its plate can be without reaching the next one's.
  TextPainter _label(_Car car, TrainLayout train, LinkPalette palette) {
    final name = car.member.name;
    final width = train.carWidth;
    final margins = linkNamePlate(Offset.zero, Size.zero).width;
    return car.label.of(
      width >= _countSpacing ? '$name ${car.answers}' : name,
      linkNameStyle(car.member.state, palette, fontSize: _labelFontSize),
      max(width + _carGap - margins - _plateGap, 1),
    );
  }

  Offset _nameAt(
    TextPainter label,
    double left,
    TrainLayout train,
    Size size,
  ) => Offset(
    left + train.carWidth / 2 - label.width / 2,
    size.height - _labelBottomInset - label.height,
  );

  void _paintName(
    Canvas canvas,
    _Car car,
    double left,
    TrainLayout train,
    Size size,
    LinkPalette palette,
  ) {
    final label = _label(car, train, palette);
    paintLinkName(canvas, label, _nameAt(label, left, train, size), palette);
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
