import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_road_fleet.dart';
import 'link_night_road_people.dart';
import 'link_night_road_vehicle.dart';
import 'program_status.dart';

/// A convoy driving a road at night: each session drives one vehicle, and
/// the convoy runs as fast as its working sessions drive it —
/// [perWorking] km/h for each — the lamps and lane markings sliding past
/// the quicker the more are working.
///
/// Only a working vehicle keeps to the lane, its headlamps lit; every
/// other one pulls onto the shoulder behind the convoy and stops, those
/// behind it closing up. A blocked one blinks its hazard lamps; a finished
/// one's driver stands out on its far side having a smoke; an idle one is
/// dark; a failed one smokes from under its bonnet inside a flickering red
/// edge. A vehicle that starts working again rejoins at the tail.
///
/// Which vehicle a session drives is rolled from [seed]: the same session
/// drives the same vehicle for as long as the seed holds, and the first
/// [fleet] sessions each drive a different one.
class NightRoad implements LinkDisplay {
  NightRoad({required int seed, Random? random})
    : _order = _shuffled(seed),
      _random = random ?? Random(),
      _flicker = Random() {
    List<double> range() => [
      for (var k = 0; k < _ridgePoints; k++) _random.nextDouble(),
    ];
    _far = range();
    _ridge = range();
    _stars = [
      for (var k = 0; k < _starCount; k++)
        (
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

  /// How fast each working vehicle drives the convoy, in km/h.
  static const perWorking = 30.0;

  /// How much an answer's kick adds, and the most kicks can add up to.
  static const kick = 18.0;
  static const kickCap = 40.0;
  static const _kickFade = 12.0;
  static const _speedUp = .9;
  static const _slowDown = .5;

  /// How far the road slides per km/h each second, in pixels.
  static const _travel = 1.4;

  /// How fast a vehicle closes up or drops back to its place, and pulls
  /// onto the shoulder or off it, as a share of the way a second.
  static const _closeUp = 2.5;
  static const _pullOver = 3.0;

  /// Past this share of the way onto the shoulder a vehicle has stopped.
  static const _stopped = .9;

  /// The gap behind each vehicle, the room a bike or scooter still takes,
  /// and the gap between the convoy and the first vehicle pulled over, in
  /// metres.
  static const _gap = 1.2;
  static const _minSlot = 3.2;
  static const _split = 3.0;

  /// Pixels to the metre: as many as fit the convoy into [_roadShare] of
  /// the width, never fewer than [_minScale] — past that the rearmost run
  /// off the left edge — nor more than [_scaleShare] of the height.
  static const _roadShare = .9;
  static const _minScale = 3.0;
  static const _scaleShare = .075;
  static const _frontShare = .93;

  static const _labelBand = 20.0;
  static const _shoulderInset = 6.0;
  static const _shoulderDrop = 9.0;
  static const _roadAbove = 12.0;

  static const _ridgePoints = 40;
  static const _starCount = 80;
  static const _starBand = .5;
  static const _townCount = 30;
  static const _starDrift = .01;
  static const _farDrift = .06;
  static const _ridgeDrift = .22;
  static const _farPeriod = 150.0;
  static const _ridgePeriod = 95.0;
  static const _farHeight = .3;
  static const _ridgeHeight = .18;
  static const _farTint = .2;
  static const _ridgeTint = .13;
  static const _nightCool = .06;
  static const _hillStep = 6.0;
  static const _townSpread = 1.6;
  static const _townDepth = 8.0;
  static const _townSize = 1.4;
  static const _townAlpha = .35;

  static const _moonX = .17;
  static const _moonY = .16;
  static const _moonRadius = 10.0;
  static const _moonBite = Offset(5, -3);
  static const _moonBiteRadius = 9.5;

  static const _lampSpacing = 210.0;
  static const _lampMetres = 6.5;
  static const _minLampHeight = 34.0;
  static const _lampArm = 12.0;
  static const _poolSpread = 30.0;
  static const _poolAlpha = .16;
  static const _dashSpacing = 26.0;
  static const _dashLength = 12.0;

  static const _bobSpeed = 13.0;
  static const _bobHeight = .6;
  static const _bobFull = 120.0;

  static const _smokeRate = 6.0;
  static const _wispRate = 8.0;
  static const _wispLife = 1.4;
  static const _breathLife = 2.0;
  static const _flickerChance = .15;

  static const _labelFontSize = 10.0;
  static const _labelBottomInset = 4.0;
  static const _countSpacing = 54.0;
  static const _hudFontSize = 10.0;
  static const _hudInset = 10.0;
  static const _popFontSize = 11.0;
  static const _popFade = .9;
  static const _flashFade = 2.0;
  static const _popLift = 14.0;
  static const _popGap = 10.0;
  static const _hitReach = 6.0;

  static const _black = Color(0xFF000000);

  /// The run's shuffle of the fleet: a session's ordinal picks its place.
  final List<int> _order;
  final Random _random;

  /// For smoke and flicker, so they never shift the [_random] sequence a
  /// test seeds.
  final Random _flicker;
  final _cars = <String, _Car>{};

  /// The working vehicles front first, and those pulled over in the order
  /// they stopped.
  final _lane = <String>[];
  final _shoulder = <String>[];
  late final List<double> _far;
  late final List<double> _ridge;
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

  static List<int> _shuffled(int seed) =>
      [for (var k = 0; k < fleet.length; k++) k]..shuffle(Random(seed));

  /// The vehicle session [id] drives: its ordinal — the counter its id
  /// carries — picks its place in this run's shuffle.
  Vehicle _vehicleFor(String id) {
    final ordinal = int.tryParse(id) ?? id.hashCode;
    return fleet[_order[ordinal.abs() % fleet.length]];
  }

  /// How fast the convoy runs, in km/h.
  @visibleForTesting
  double get speed => _speed;

  @visibleForTesting
  int answers(String id) => _cars[id]!.answers;

  @visibleForTesting
  Vehicle vehicle(String id) => _cars[id]!.vehicle;

  /// How far session [id] has pulled onto the shoulder, from 0 in the lane
  /// to 1 stopped beside it.
  @visibleForTesting
  double shoulder(String id) => _cars[id]!.side;

  /// How far session [id]'s wheels have rolled, in pixels.
  @visibleForTesting
  double turn(String id) => _cars[id]!.turn;

  /// The sessions driving in the lane, front first.
  @visibleForTesting
  List<String> get lane => List.unmodifiable(_lane);

  /// The sessions pulled onto the shoulder, in the order they stopped.
  @visibleForTesting
  List<String> get parked => List.unmodifiable(_shoulder);

  /// How many puffs of smoke hang about session [id]'s vehicle.
  @visibleForTesting
  int smoke(String id) => _cars[id]!.smoke.length;

  static bool _parks(ProgramState state) => state != ProgramState.working;

  int get _working => _lane.length;

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_cars);
    _cars.clear();
    for (final member in members) {
      final car = kept.remove(member.id);
      if (car == null) {
        _queue(member.id, member.state);
      } else if (_parks(car.member.state) != _parks(member.state)) {
        _lane.remove(member.id);
        _shoulder.remove(member.id);
        _queue(member.id, member.state);
      }
      _cars[member.id] = (car ?? _arrive(member))..member = member;
    }
    for (final MapEntry(key: id, value: gone) in kept.entries) {
      _lane.remove(id);
      _shoulder.remove(id);
      gone.label.dispose();
    }
  }

  /// Puts session [id] at the tail of the lane or the shoulder.
  void _queue(String id, ProgramState state) =>
      (_parks(state) ? _shoulder : _lane).add(id);

  _Car _arrive(LinkMember member) => _Car(
    _vehicleFor(member.id),
    phase: _random.nextDouble() * 2 * pi,
    side: _parks(member.state) ? 1 : 0,
  );

  @override
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id) {
    final car = _cars[id];
    if (car == null || car.member.state == ProgramState.error) return;
    car
      ..answers += 1
      ..flash = 1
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
    final step = _speed * seconds * _travel;
    _dist += step;
    final places = _places();
    for (final MapEntry(key: id, value: car) in _cars.entries) {
      _advanceCar(car, places[id]!, seconds, step);
    }
  }

  void _advanceCar(_Car car, double place, double seconds, double step) {
    final parked = _parks(car.member.state);
    car
      ..slide = car.slide == null
          ? place
          : car.slide! + (place - car.slide!) * min(1, seconds * _closeUp)
      ..side += ((parked ? 1 : 0) - car.side) * min(1, seconds * _pullOver)
      ..flash = max(0, car.flash - seconds * _flashFade)
      ..pop = max(0, car.pop - seconds * _popFade);
    if (!parked || car.side < _stopped) car.turn += step;
    _advanceSmoke(car, seconds);
  }

  /// A failed vehicle's engine smoke, and a finished one's driver's
  /// cigarette and breath, rising and thinning.
  void _advanceSmoke(_Car car, double seconds) {
    final vehicle = car.vehicle;
    final time = _clock + car.phase;
    switch (car.member.state) {
      case ProgramState.error when _chance(seconds * _smokeRate):
        final across = .75 + _flicker.nextDouble() * .2;
        car.smoke.add(
          Puff(
            Offset(vehicle.length * across, vehicle.height * .7),
            breath: true,
          ),
        );
      case ProgramState.done when car.side > _stopped:
        if (_chance(seconds * _wispRate)) {
          car.smoke.add(Puff(emberAt(vehicle, time), breath: false));
        }
        if ((time - seconds) % smokeCycle < exhaleAt &&
            time % smokeCycle >= exhaleAt) {
          car.smoke.add(Puff(mouthAt(vehicle), breath: true));
        }
      case _:
        break;
    }
    _age(car.smoke, seconds);
  }

  void _age(List<Puff> puffs, double seconds) {
    for (final puff in puffs) {
      final life = puff.breath ? _breathLife : _wispLife;
      puff.age += seconds / life;
    }
    puffs.removeWhere((p) => p.age >= 1);
  }

  bool _chance(double p) => _flicker.nextDouble() < p;

  /// Where each vehicle belongs, as metres from the convoy's front back to
  /// its nose: the lane front first, then a gap, then the shoulder.
  Map<String, double> _places() {
    final places = <String, double>{};
    var at = 0.0;
    for (final id in _lane) {
      places[id] = at;
      at += _slot(_cars[id]!.vehicle);
    }
    if (_shoulder.isNotEmpty) at += _split;
    for (final id in _shoulder) {
      places[id] = at;
      at += _slot(_cars[id]!.vehicle);
    }
    return places;
  }

  static double _slot(Vehicle vehicle) => max(vehicle.length, _minSlot) + _gap;

  _Road _roadIn(Size size) {
    final metres =
        _cars.values.fold(0.0, (sum, car) => sum + _slot(car.vehicle)) +
        (_shoulder.isEmpty ? 0 : _split);
    final shoulderY = size.height - _labelBand - _shoulderInset;
    final laneY = shoulderY - _shoulderDrop;
    return _Road(
      laneY: laneY,
      shoulderY: shoulderY,
      top: laneY - _roadAbove,
      front: size.width * _frontShare,
      scale: (size.width * _roadShare / max(metres, 1)).clamp(
        _minScale,
        max(_minScale, size.height * _scaleShare),
      ),
    );
  }

  /// [car]'s vehicle set down on [road], lifted by [bob].
  Placement _placementOf(_Car car, _Road road, {double bob = 0}) {
    final slide = car.slide ?? _places()[car.member.id]!;
    final width = car.vehicle.length * road.scale;
    return Placement(
      car.vehicle,
      left: road.front - slide * road.scale - width,
      base: road.laneY + (road.shoulderY - road.laneY) * car.side + bob,
      scale: road.scale,
    );
  }

  /// The middle of session [id]'s vehicle in a picture of [size].
  @visibleForTesting
  Offset carAt(String id, Size size) {
    final at = _placementOf(_cars[id]!, _roadIn(size));
    return at.at(at.vehicle.length / 2, at.vehicle.height / 2);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    final road = _roadIn(size);
    _paintSky(canvas, size, road, palette);
    _paintMoon(canvas, size, palette);
    _paintHills(canvas, size, road, palette);
    _paintLamps(canvas, size, road, palette);
    _paintRoad(canvas, size, road, palette);
    for (final (index, id) in [..._lane, ..._shoulder].indexed) {
      _paintCar(canvas, _cars[id]!, index, road, size, palette);
    }
    _paintReadout(canvas, size, palette);
  }

  void _paintCar(
    Canvas canvas,
    _Car car,
    int index,
    _Road road,
    Size size,
    LinkPalette palette,
  ) {
    final state = car.member.state;
    final at = _placementOf(car, road, bob: _bob(index, car));
    if (state == ProgramState.done && car.side > _stopped) {
      paintDriver(canvas, _brush, at, _clock + car.phase, car.smoke, palette);
    }
    paintVehicle(canvas, _brush, at, _lookOf(car, index), palette);
    if (state == ProgramState.error) {
      for (final puff in car.smoke) {
        paintPuff(canvas, _brush, at, puff, palette);
      }
    }
    if (car.pop > 0) _paintPop(canvas, car.pop, at, palette);
    _paintName(canvas, car, at, size, palette);
  }

  VehicleLook _lookOf(_Car car, int index) => VehicleLook(
    state: car.member.state,
    parked: car.side > .5,
    clock: _clock,
    phase: car.phase,
    turn: car.turn,
    flash: car.flash,
    lead: index == 0,
    hovered: car.member.id == _hovered,
    flickerDim:
        car.member.state == ProgramState.error && _chance(_flickerChance),
  );

  /// The lane's vehicles rock a little on the road as the convoy runs.
  double _bob(int index, _Car car) => _speed > 2 && car.side < .5
      ? sin(_clock * _bobSpeed + index * 1.7) *
            _bobHeight *
            min(1, _speed / _bobFull)
      : 0;

  Paint _fill(Color color) => roadFill(_brush, color);

  /// Paints with [shader], then lets it go.
  void _shaded(ui.Shader shader, void Function(Paint) draw) {
    draw(_fill(_black)..shader = shader);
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

  void _paintSky(Canvas canvas, Size size, _Road road, LinkPalette palette) {
    _shaded(
      ui.Gradient.linear(
        Offset.zero,
        Offset(0, road.shoulderY),
        [
          Color.lerp(_haze(palette, 0), _black, .3)!,
          _haze(palette, 0),
          _haze(palette, .28),
        ],
        const [0, .75, 1],
      ),
      (paint) => canvas.drawRect(Offset.zero & size, paint),
    );
    _paintStars(canvas, size, palette);
  }

  void _paintStars(Canvas canvas, Size size, LinkPalette palette) {
    for (final star in _stars) {
      final twinkle =
          .5 + .5 * sin(_clock * (1.2 + star.size * 2) + star.phase);
      canvas.drawCircle(
        Offset(
          _wrap(star.x * size.width - _dist * _starDrift, size.width),
          star.y * size.height,
        ),
        .4 + star.size * .8,
        _fill(
          palette.foreground.withValues(
            alpha: .7 * twinkle * (.5 + star.size * .5),
          ),
        ),
      );
    }
  }

  void _paintMoon(Canvas canvas, Size size, LinkPalette palette) {
    final at = Offset(size.width * _moonX, size.height * _moonY);
    paintGlow(canvas, _brush, at, 15, palette.foreground, strength: .12);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: at, radius: _moonRadius)),
        Path()..addOval(
          Rect.fromCircle(center: at + _moonBite, radius: _moonBiteRadius),
        ),
      ),
      _fill(Color.lerp(palette.foreground, warmLight(palette), .2)!),
    );
  }

  void _paintHills(Canvas canvas, Size size, _Road road, LinkPalette palette) {
    final h = size.height;
    _paintRange(
      canvas,
      size,
      _far,
      road.top - 2,
      h * _farHeight,
      _farPeriod,
      _dist * _farDrift,
      _haze(palette, _farTint),
    );
    _paintTown(canvas, size, road, palette);
    _paintRange(
      canvas,
      size,
      _ridge,
      road.top + 2,
      h * _ridgeHeight,
      _ridgePeriod,
      _dist * _ridgeDrift,
      _haze(palette, _ridgeTint),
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
  void _paintTown(Canvas canvas, Size size, _Road road, LinkPalette palette) {
    final spread = size.width * _townSpread;
    final shift = _dist * _farDrift;
    for (final (x, depth) in _town) {
      final at = _wrap(x * spread - shift, spread);
      if (at > size.width) continue;
      final ridge =
          road.top -
          2 -
          size.height * _farHeight * _smooth(_far, (at + shift) / _farPeriod);
      final glow = _townAlpha + .25 * sin(_clock * .7 + depth * 9);
      canvas.drawRect(
        Rect.fromLTWH(at, ridge + 3 + depth * _townDepth, _townSize, _townSize),
        _fill(warmLight(palette).withValues(alpha: glow.clamp(0, 1))),
      );
    }
  }

  /// Street lamps along the far verge, each throwing a pool of light down
  /// across the road.
  void _paintLamps(Canvas canvas, Size size, _Road road, LinkPalette palette) {
    final height = max(_minLampHeight, road.scale * _lampMetres);
    final warm = warmLight(palette);
    for (
      var x = -_wrap(_dist, _lampSpacing);
      x < size.width + _lampSpacing;
      x += _lampSpacing
    ) {
      _paintLampPost(canvas, x, height, road, warm, palette);
    }
  }

  void _paintLampPost(
    Canvas canvas,
    double x,
    double height,
    _Road road,
    Color warm,
    LinkPalette palette,
  ) {
    final top = road.top - height;
    final lamp = Offset(x + _lampArm - 2, top + 3);
    canvas
      ..drawRect(
        Rect.fromLTWH(x - 1, top, 2, height),
        _fill(roadTint(palette, .12)),
      )
      ..drawRect(
        Rect.fromLTWH(x - 1, top, _lampArm, 1.6),
        _fill(roadTint(palette, .12)),
      );
    _shaded(
      ui.Gradient.linear(lamp, Offset(lamp.dx, road.shoulderY), [
        warm.withValues(alpha: _poolAlpha),
        warm.withValues(alpha: 0),
      ]),
      (paint) => canvas.drawPath(_pool(lamp, road.shoulderY), paint),
    );
    canvas.drawCircle(lamp, 1.6, _fill(warm));
  }

  static Path _pool(Offset lamp, double floor) => Path()
    ..moveTo(lamp.dx - 2, lamp.dy)
    ..lineTo(lamp.dx + 2, lamp.dy)
    ..lineTo(lamp.dx + _poolSpread, floor)
    ..lineTo(lamp.dx - _poolSpread, floor)
    ..close();

  /// The asphalt with the far lane's dashes sliding along it, the solid
  /// edge line, and the shoulder — which does not slide, for what stands
  /// on it has stopped.
  void _paintRoad(Canvas canvas, Size size, _Road road, LinkPalette palette) {
    final floor = road.shoulderY + 4;
    canvas.drawRect(
      Rect.fromLTRB(0, road.top, size.width, floor),
      _fill(roadShade(palette, .3)),
    );
    final dash = _fill(palette.foreground.withValues(alpha: .4));
    for (
      var x = -_wrap(_dist, _dashSpacing);
      x < size.width;
      x += _dashSpacing
    ) {
      canvas.drawRect(Rect.fromLTWH(x, road.top + 2, _dashLength, 1.2), dash);
    }
    canvas
      ..drawRect(
        Rect.fromLTWH(0, road.laneY + 3, size.width, 1.1),
        _fill(palette.foreground.withValues(alpha: .35)),
      )
      ..drawRect(
        Rect.fromLTRB(0, road.laneY + 4.1, size.width, floor),
        _fill(Color.lerp(palette.background, palette.idle, .1)!),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor, size.width, size.height),
        _fill(roadShade(palette, .4)),
      );
  }

  /// The speed and how many vehicles are driving, top right.
  void _paintReadout(Canvas canvas, Size size, LinkPalette palette) {
    final room = max(size.width / 3, 1.0);
    final speed = _speedLabel.of(
      '${_speed.round()} km/h',
      TextStyle(
        fontSize: _hudFontSize,
        fontWeight: FontWeight.w600,
        color: palette.working,
      ),
      room,
    );
    speed.paint(
      canvas,
      Offset(size.width - _hudInset - speed.width, _hudInset),
    );
    final pull = _pullLabel.of(
      '⚡$_working',
      TextStyle(
        fontSize: _hudFontSize,
        color: palette.foreground.withValues(alpha: .6),
      ),
      room,
    );
    pull.paint(
      canvas,
      Offset(size.width - _hudInset - pull.width, _hudInset + speed.height),
    );
  }

  /// A "+1" rising over a vehicle that just answered.
  void _paintPop(Canvas canvas, double pop, Placement at, LinkPalette palette) {
    final text = _pop.of(
      '+1',
      TextStyle(
        fontSize: _popFontSize,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      double.infinity,
    );
    final roof = at.at(at.vehicle.length / 2, at.vehicle.height);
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
    Placement at,
    Size size,
    LinkPalette palette,
  ) {
    final name = car.member.name;
    final room = max(at.width, _minSlot * at.scale);
    final label = car.label.of(
      at.width >= _countSpacing ? '$name ${car.answers}' : name,
      linkNameStyle(car.member.state, palette, fontSize: _labelFontSize),
      room + _gap * at.scale,
    );
    paintLinkName(
      canvas,
      label,
      Offset(
        at.left + at.width / 2 - label.width / 2,
        size.height - _labelBottomInset - label.height,
      ),
      palette,
    );
  }

  /// The vehicle standing over [point], from its roof down to its name.
  @override
  String? memberAt(Offset point, Size size) {
    final road = _roadIn(size);
    for (final id in [..._lane, ..._shoulder].reversed) {
      final at = _placementOf(_cars[id]!, road);
      final room = max(at.width, _minSlot * at.scale);
      final top = at.at(0, at.vehicle.height).dy - _hitReach;
      final left = at.left + at.width / 2 - room / 2;
      if (point.dx >= left && point.dx <= left + room && point.dy >= top) {
        return id;
      }
    }
    return null;
  }

  @override
  void dispose() {
    for (final car in _cars.values) {
      car.label.dispose();
    }
    _cars.clear();
    _lane.clear();
    _shoulder.clear();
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

/// A star: where it hangs, as shares of the pane, when its twinkle starts,
/// and how big and bright it is, from 0 to 1.
typedef _Star = ({double x, double y, double phase, double size});

/// One session's vehicle. A buffer: its state is what it is for.
class _Car {
  _Car(this.vehicle, {required this.phase, required this.side});

  late LinkMember member;
  final Vehicle vehicle;

  /// Where its shimmer and its driver's smoking start.
  final double phase;

  /// Metres back from the convoy's front to its nose, easing toward its
  /// place; null until it is first placed.
  double? slide;

  /// From 0 in the lane to 1 stopped on the shoulder.
  double side;

  /// How far its wheels have rolled, in pixels.
  double turn = 0;

  /// How freshly it flashed its headlamp, and its "+1" rose, from 1 to 0.
  double flash = 0;
  double pop = 0;

  int answers = 0;

  /// Its engine's smoke when it has failed, or its driver's when it has
  /// finished.
  final smoke = <Puff>[];

  final label = LinkLabel();
}

/// The road in one picture: where a lane vehicle's wheels and a stopped
/// one's stand, the road's far edge, the convoy's front, and pixels to the
/// metre.
class _Road {
  const _Road({
    required this.laneY,
    required this.shoulderY,
    required this.top,
    required this.front,
    required this.scale,
  });

  final double laneY;
  final double shoulderY;
  final double top;
  final double front;
  final double scale;
}
