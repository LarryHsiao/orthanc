import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_road_fleet.dart';
import 'link_night_road_people.dart';
import 'link_night_road_scenery.dart';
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
/// edge. A vehicle that starts working again rejoins at the tail. The wet
/// road carries each one's colour beneath it, and the street lamps light
/// them as they pass.
///
/// Which vehicle a session drives is rolled from [seed]: the same session
/// drives the same vehicle for as long as the seed holds, and the first
/// [fleet] sessions each drive a different one.
class NightRoad implements LinkDisplay {
  NightRoad({required int seed, Random? random})
    : _order = _shuffled(seed),
      _random = random ?? Random(),
      _flicker = Random() {
    _scenery = RoadScenery(_random);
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
  static const _split = 1.0;

  /// The clear space kept between two names' plates, in pixels.
  static const _nameSpacing = 3.0;

  /// Pixels to the metre: as many as fit the convoy into [_roadShare] of
  /// the width, never fewer than [_minScale] — past that the rearmost run
  /// off the left edge — nor more than [_scaleShare] of the height.
  static const _roadShare = .9;
  static const _minScale = 3.0;
  static const _scaleShare = .105;
  static const _frontShare = .93;

  static const _labelBand = 20.0;
  static const _shoulderInset = 6.0;

  /// How deep the lane lies beyond a vehicle's wheels, and how far nearer
  /// the shoulder is, in metres — and never less than this many pixels.
  static const _roadAbove = .95;
  static const _minRoadAbove = 12.0;
  static const _shoulderDrop = 1.0;
  static const _minShoulderDrop = 16.0;

  /// How brightly the street lamps light a vehicle that has stopped on the
  /// shoulder, from 0 to 1. Fixed, since the lamps slide past it.
  static const _shoulderLamplight = .25;

  /// How far the road runs on below a stopped vehicle's wheels, in pixels.
  static const _roadBelow = 5.0;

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
  static const _speedFontSize = 22.0;
  static const _hudGap = 4.0;
  static const _hudInset = 10.0;
  static const _popFontSize = 11.0;
  static const _popFade = .9;
  static const _flashFade = 2.0;
  static const _popLift = 14.0;
  static const _popGap = 10.0;
  static const _hitReach = 6.0;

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
  late final RoadScenery _scenery;
  final _brush = Paint();
  final _speedLabel = LinkLabel();
  final _unitLabel = LinkLabel();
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
  void answer(String id, {Duration took = Duration.zero}) {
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
  /// its nose: the lane front first, then a gap, then the shoulder. One
  /// shorter than its room stands in the middle of it.
  Map<String, double> _places() {
    final places = <String, double>{};
    var at = 0.0;
    for (final id in _lane) {
      places[id] = at + _margin(_cars[id]!.vehicle);
      at += _slot(_cars[id]!.vehicle);
    }
    if (_shoulder.isNotEmpty) at += _split;
    for (final id in _shoulder) {
      places[id] = at + _margin(_cars[id]!.vehicle);
      at += _slot(_cars[id]!.vehicle);
    }
    return places;
  }

  static double _slot(Vehicle vehicle) => max(vehicle.length, _minSlot) + _gap;

  /// The room left ahead of [vehicle], and behind it, when it is shorter
  /// than [_minSlot].
  static double _margin(Vehicle vehicle) =>
      max(0, _minSlot - vehicle.length) / 2;

  RoadLayout _roadIn(Size size) {
    final metres =
        _cars.values.fold(0.0, (sum, car) => sum + _slot(car.vehicle)) +
        (_shoulder.isEmpty ? 0 : _split);
    final scale = (size.width * _roadShare / max(metres, 1))
        .clamp(_minScale, max(_minScale, size.height * _scaleShare))
        .toDouble();
    final shoulderY = size.height - _labelBand - _shoulderInset;
    final laneY = shoulderY - max(_minShoulderDrop, _shoulderDrop * scale);
    return RoadLayout(
      laneY: laneY,
      shoulderY: shoulderY,
      top: laneY - max(_minRoadAbove, _roadAbove * scale),
      floor: shoulderY + _roadBelow,
      front: size.width * _frontShare,
      scale: scale,
    );
  }

  /// [car]'s vehicle set down on [road], lifted by [bob].
  Placement _placementOf(_Car car, RoadLayout road, {double bob = 0}) {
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
    _scenery.paint(canvas, size, road, palette, clock: _clock, dist: _dist);
    final cars = [
      for (final (index, id) in [..._lane, ..._shoulder].indexed)
        _carOn(road, _cars[id]!, index, size),
    ];
    for (final (car: _, :at, :look) in cars) {
      paintGround(canvas, _brush, at, look, road.floor, palette);
    }
    for (final (:car, :at, :look) in cars) {
      _paintCar(canvas, car, at, look, palette);
    }
    for (final (:car, :at, look: _) in cars) {
      _paintName(canvas, car, at, size, palette);
    }
    _paintReadout(canvas, size, palette);
  }

  void _paintCar(
    Canvas canvas,
    _Car car,
    Placement at,
    VehicleLook look,
    LinkPalette palette,
  ) {
    final state = car.member.state;
    if (state == ProgramState.done && car.side > _stopped) {
      paintDriver(canvas, _brush, at, _clock + car.phase, car.smoke, palette);
    }
    paintVehicle(canvas, _brush, at, look, palette);
    if (state == ProgramState.error) {
      for (final puff in car.smoke) {
        paintPuff(canvas, _brush, at, puff, palette);
      }
    }
    if (car.pop > 0) _paintPop(canvas, car.pop, at, palette);
  }

  /// [car], [index]th in the convoy, set down on [road] as it looks now.
  ({_Car car, Placement at, VehicleLook look}) _carOn(
    RoadLayout road,
    _Car car,
    int index,
    Size size,
  ) {
    final at = _placementOf(car, road, bob: _bob(index, car));
    final middle = at.left + at.width / 2;
    final lamplight = lerpDouble(
      _scenery.lamplight(middle, size, road, _dist),
      _shoulderLamplight,
      car.side,
    )!;
    return (car: car, at: at, look: _lookOf(car, index, lamplight));
  }

  VehicleLook _lookOf(_Car car, int index, double lamplight) => VehicleLook(
    state: car.member.state,
    parked: car.side > .5,
    clock: _clock,
    phase: car.phase,
    turn: car.turn,
    flash: car.flash,
    lead: index == 0,
    hovered: car.member.id == _hovered,
    lamplight: lamplight,
    flickerDim:
        car.member.state == ProgramState.error && _chance(_flickerChance),
  );

  /// The lane's vehicles rock a little on the road as the convoy runs.
  double _bob(int index, _Car car) => _speed > 2 && car.side < .5
      ? sin(_clock * _bobSpeed + index * 1.7) *
            _bobHeight *
            min(1, _speed / _bobFull)
      : 0;

  /// The speed and how many vehicles are driving, top right.
  void _paintReadout(Canvas canvas, Size size, LinkPalette palette) {
    final room = max(size.width / 3, 1.0);
    final below = _paintSpeed(canvas, size, room, palette);
    final pull = _pullLabel.of(
      '⚡$_working',
      TextStyle(fontSize: _hudFontSize, color: palette.working),
      room,
    );
    pull.paint(canvas, Offset(size.width - _hudInset - pull.width, below));
  }

  /// The speed, its unit standing on the same line, and where its foot is.
  double _paintSpeed(
    Canvas canvas,
    Size size,
    double room,
    LinkPalette palette,
  ) {
    final unit = _unitLabel.of(
      'km/h',
      TextStyle(
        fontSize: _hudFontSize,
        color: palette.foreground.withValues(alpha: .6),
      ),
      room,
    );
    final speed = _speedLabel.of(
      '${_speed.round()}',
      TextStyle(
        fontSize: _speedFontSize,
        fontWeight: FontWeight.w300,
        height: 1,
        color: palette.foreground,
      ),
      room,
    );
    final unitLeft = size.width - _hudInset - unit.width;
    final baseline =
        _hudInset +
        speed.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    speed.paint(canvas, Offset(unitLeft - _hudGap - speed.width, _hudInset));
    unit.paint(
      canvas,
      Offset(
        unitLeft,
        baseline -
            unit.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
    return _hudInset + speed.height;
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
      Paint()..color = roadBlack.withValues(alpha: pop),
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
    final (label, origin) = _nameOf(car, at, size, palette);
    paintLinkName(canvas, label, origin, palette);
  }

  /// [car]'s name laid out in the room it has, and where it is drawn.
  (TextPainter, Offset) _nameOf(
    _Car car,
    Placement at,
    Size size,
    LinkPalette palette,
  ) {
    final name = car.member.name;
    final plate = linkNamePlate(Offset.zero, Size.zero).width;
    final room = _slot(car.vehicle) * at.scale - plate - _nameSpacing;
    final label = car.label.of(
      at.width >= _countSpacing ? '$name ${car.answers}' : name,
      linkNameStyle(car.member.state, palette, fontSize: _labelFontSize),
      max(room, 1),
    );
    final origin = Offset(
      at.left + at.width / 2 - label.width / 2,
      size.height - _labelBottomInset - label.height,
    );
    return (label, origin);
  }

  /// The plate session [id]'s name is drawn on, in a picture of [size].
  @visibleForTesting
  Rect plateOf(String id, Size size, LinkPalette palette) {
    final car = _cars[id]!;
    final at = _placementOf(car, _roadIn(size));
    final (label, origin) = _nameOf(car, at, size, palette);
    return linkNamePlate(origin, label.size);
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
    _unitLabel.dispose();
    _pullLabel.dispose();
    _pop.dispose();
  }
}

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
