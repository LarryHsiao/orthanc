import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_night_road.dart';
import 'package:orthanc/link_night_road_fleet.dart';
import 'package:orthanc/link_night_road_people.dart';
import 'package:orthanc/link_night_road_scenery.dart';
import 'package:orthanc/link_night_road_vehicle.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _second = Duration(seconds: 1);
const _size = Size(1060, 200);

LinkMember _member(String id, ProgramState state) =>
    LinkMember(id: id, name: 'session $id', state: state);

NightRoad _driving(List<LinkMember> members, {int seed = 3}) =>
    NightRoad(seed: seed, random: Random(7))..sync(members);

/// [road] after [seconds] one-second steps.
NightRoad _after(NightRoad road, int seconds) {
  for (var k = 0; k < seconds; k++) {
    road.advance(_second);
  }
  return road;
}

/// Pixels to the metre in [_size] while few vehicles are on the road: the
/// painter's cap, a share of the height.
final _fewVehiclesScale = _size.height * .105;

/// The farthest the shoulder may begin from the lane, in metres.
const _nearShoulder = 3.0;

void _paintFrames(NightRoad road, Size size, int frames) {
  final palette = LinkPalette.of(
    terminalThemeFor(TerminalColorScheme.defaultScheme),
  );
  for (var k = 0; k < frames; k++) {
    road.advance(const Duration(milliseconds: 300));
    final recorder = PictureRecorder();
    road.paint(Canvas(recorder), size, palette);
    recorder.endRecording().dispose();
  }
}

const _road = RoadLayout(
  laneY: 160,
  shoulderY: 174,
  top: 140,
  floor: 179,
  front: 980,
  scale: 20,
);

LinkPalette _paletteOf(TerminalColorScheme scheme) =>
    LinkPalette.of(terminalThemeFor(scheme));

/// The luminance at [spots] of whatever [paint] draws in [size].
Future<List<double>> _luminances(
  Size size,
  List<Offset> spots,
  void Function(Canvas canvas) paint,
) async {
  final recorder = PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.ceil(), size.height.ceil());
  final bytes = (await image.toByteData())!;
  final found = [
    for (final spot in spots)
      _luminanceAt(
        bytes,
        (spot.dy.round() * image.width + spot.dx.round()) * 4,
      ),
  ];
  picture.dispose();
  image.dispose();
  return found;
}

double _luminanceAt(ByteData bytes, int at) => Color.fromARGB(
  255,
  bytes.getUint8(at),
  bytes.getUint8(at + 1),
  bytes.getUint8(at + 2),
).computeLuminance();

void main() {
  test('the convoy settles at its pace for each working session', () {
    const expected = 3 * NightRoad.perWorking;
    final road = _driving([
      for (var i = 0; i < 3; i++) _member('$i', ProgramState.working),
      for (var i = 3; i < 8; i++) _member('$i', ProgramState.idle),
    ]);

    expect(_after(road, 40).speed.roundToDouble(), expected);
  });

  test('a convoy with no working session rolls to a stop', () {
    const expected = 0;
    final road = _after(_driving([_member('0', ProgramState.working)]), 30);

    road.sync([_member('0', ProgramState.done)]);

    expect(_after(road, 60).speed.round(), expected);
  });

  test('an answer kicks the convoy faster for a while', () {
    const expected = true;
    final calm = _after(_driving([_member('0', ProgramState.working)]), 30);
    final kicked = _after(_driving([_member('0', ProgramState.working)]), 30);

    kicked.answer('0');
    calm.advance(_second);
    kicked.advance(_second);

    expect(kicked.speed > calm.speed, expected);
  });

  test('answers in a burst kick the convoy no further than the cap', () {
    const expected = true;
    const ceiling = NightRoad.perWorking + NightRoad.kickCap;
    final road = _after(_driving([_member('0', ProgramState.working)]), 40);

    for (var k = 0; k < 10; k++) {
      road.answer('0');
    }
    for (var k = 0; k < 60; k++) {
      road.advance(const Duration(milliseconds: 100));
    }

    expect(road.speed <= ceiling, expected);
  });

  test('an answer counts for its session', () {
    const expected = 2;
    final road = _driving([_member('0', ProgramState.working)]);

    road
      ..answer('0')
      ..answer('0');

    expect(road.answers('0'), expected);
  });

  test('a failed session does not count an answer', () {
    const expected = 0;
    final road = _driving([_member('0', ProgramState.error)]);

    road.answer('0');

    expect(road.answers('0'), expected);
  });

  test('an answer for a session not linked is ignored', () {
    const expected = 0;
    final road = _driving([_member('0', ProgramState.working)]);

    road.answer('gone');

    expect(road.answers('0'), expected);
  });

  test('a working vehicle keeps to the lane', () {
    const expected = 0;
    final road = _driving([_member('0', ProgramState.working)]);

    expect(_after(road, 5).shoulder('0').round(), expected);
  });

  for (final state in [
    ProgramState.blocked,
    ProgramState.done,
    ProgramState.idle,
    ProgramState.error,
  ]) {
    test('a ${state.name} vehicle pulls onto the shoulder', () {
      const expected = 1;
      final road = _driving([_member('0', ProgramState.working)]);

      road.sync([_member('0', state)]);

      expect(_after(road, 5).shoulder('0').round(), expected);
    });
  }

  test('a vehicle pulled over leaves the lane to those behind it', () {
    const expected = ['1', '2'];
    final road = _driving([
      for (var i = 0; i < 3; i++) _member('$i', ProgramState.working),
    ]);

    road.sync([
      _member('0', ProgramState.done),
      _member('1', ProgramState.working),
      _member('2', ProgramState.working),
    ]);

    expect(road.lane, expected);
  });

  test('the vehicle behind closes up to the front', () {
    const expected = true;
    final road = _driving([
      _member('0', ProgramState.working),
      _member('1', ProgramState.working),
    ]);
    _after(road, 2);
    final before = road.carAt('1', _size).dx;

    road.sync([
      _member('0', ProgramState.done),
      _member('1', ProgramState.working),
    ]);

    expect(_after(road, 5).carAt('1', _size).dx > before, expected);
  });

  test('a vehicle that starts working again rejoins at the tail', () {
    const expected = ['1', '0'];
    final road = _driving([
      _member('0', ProgramState.done),
      _member('1', ProgramState.working),
    ]);

    road.sync([
      _member('0', ProgramState.working),
      _member('1', ProgramState.working),
    ]);

    expect(road.lane, expected);
  });

  test('a vehicle stopped on the shoulder keeps its wheels still', () {
    const expected = true;
    final road = _driving([
      _member('0', ProgramState.working),
      _member('1', ProgramState.idle),
    ]);
    _after(road, 10);
    final parked = road.turn('1');
    final driving = road.turn('0');

    _after(road, 5);

    expect(road.turn('1') == parked && road.turn('0') > driving, expected);
  });

  test('a session drives the same vehicle when the pane opens again', () {
    final members = [_member('4', ProgramState.working)];
    final expected = _driving(members, seed: 11).vehicle('4');

    final reopened = _driving(members, seed: 11);

    expect(reopened.vehicle('4'), expected);
  });

  test('another seed hands the sessions other vehicles', () {
    const expected = true;
    final members = [
      for (var i = 0; i < 6; i++) _member('$i', ProgramState.working),
    ];
    final one = _driving(members, seed: 1);
    final other = _driving(members, seed: 2);

    expect(
      [
        for (var i = 0; i < 6; i++) one.vehicle('$i') != other.vehicle('$i'),
      ].contains(true),
      expected,
    );
  });

  test('the first sessions each drive a different vehicle', () {
    final expected = fleet.length;
    final road = _driving([
      for (var i = 0; i < fleet.length; i++) _member('$i', ProgramState.idle),
    ]);

    final driven = {for (var i = 0; i < fleet.length; i++) road.vehicle('$i')};

    expect(driven.length, expected);
  });

  test('a session whose id is not a counter still drives a vehicle', () {
    const expected = true;
    final road = _driving([_member('quake', ProgramState.working)]);

    expect(fleet.contains(road.vehicle('quake')), expected);
  });

  test('a point on a vehicle finds its session', () {
    const expected = '1';
    final road = _after(
      _driving([
        _member('0', ProgramState.working),
        _member('1', ProgramState.working),
        _member('2', ProgramState.done),
      ]),
      5,
    );

    expect(road.memberAt(road.carAt('1', _size), _size), expected);
  });

  test('a vehicle on the shoulder is found too', () {
    const expected = '2';
    final road = _after(
      _driving([
        _member('0', ProgramState.working),
        _member('2', ProgramState.blocked),
      ]),
      5,
    );

    expect(road.memberAt(road.carAt('2', _size), _size), expected);
  });

  test('a vehicle pulled over sits well below the lane', () {
    const expected = true;
    final road = _driving([_member('0', ProgramState.working)]);
    final driving = road.carAt('0', _size).dy;
    road.sync([_member('0', ProgramState.blocked)]);
    _after(road, 5);

    final drop = road.carAt('0', _size).dy - driving;

    expect(drop >= 18, expected);
  });

  test('the shoulder starts within a vehicle of the lane', () {
    const expected = true;
    final road = _after(
      _driving([
        _member('0', ProgramState.working),
        _member('1', ProgramState.blocked),
      ]),
      10,
    );
    final lane = road.vehicle('0');
    final parked = road.vehicle('1');

    final centres = road.carAt('0', _size).dx - road.carAt('1', _size).dx;
    final gap = centres - (lane.length + parked.length) / 2 * _fewVehiclesScale;

    expect(gap / _fewVehiclesScale <= _nearShoulder, expected);
  });

  test('twelve parked vehicles shrink the road to fit', () {
    const expected = true;
    double spacing(int parked) {
      final road = _after(
        _driving([
          for (var k = 0; k < parked; k++) _member('$k', ProgramState.idle),
        ]),
        10,
      );
      return (road.carAt('0', _size).dx - road.carAt('1', _size).dx).abs();
    }

    final crowded = spacing(12);
    final sparse = spacing(2);

    expect(crowded < sparse, expected);
  });

  test('the lane runs ahead of the shoulder', () {
    const expected = true;
    final road = _after(
      _driving([
        _member('0', ProgramState.idle),
        _member('1', ProgramState.working),
      ]),
      5,
    );

    expect(road.carAt('1', _size).dx > road.carAt('0', _size).dx, expected);
  });

  test('a point up in the sky finds no session', () {
    const expected = null;
    final road = _driving([_member('0', ProgramState.working)]);

    expect(
      road.memberAt(Offset(road.carAt('0', _size).dx, 4), _size),
      expected,
    );
  });

  test('a point on open road ahead of the convoy finds no session', () {
    const expected = null;
    final road = _driving([_member('0', ProgramState.working)]);

    expect(
      road.memberAt(Offset(_size.width - 2, road.carAt('0', _size).dy), _size),
      expected,
    );
  });

  test('a session that leaves is dropped', () {
    const expected = null;
    final road = _driving([
      _member('0', ProgramState.working),
      _member('1', ProgramState.idle),
    ]);
    final wasOne = road.carAt('1', _size);

    road.sync([_member('0', ProgramState.working)]);

    expect(road.memberAt(wasOne, _size), expected);
  });

  test('the rearmost of a long roster stays in the pane', () {
    const expected = true;
    const narrow = Size(560, 200);
    final road = _driving([
      for (var i = 0; i < 14; i++) _member('$i', ProgramState.idle),
    ]);

    expect(road.carAt('13', narrow).dx > 0, expected);
  });

  testWidgets('paints every vehicle in every state without fault', (
    tester,
  ) async {
    const expected = null;
    final road = _driving([
      for (var i = 0; i < fleet.length; i++)
        LinkMember(
          id: '$i',
          name: 'a session name long enough to need an ellipsis $i',
          state: ProgramState.values[i % ProgramState.values.length],
        ),
    ]);
    road
      ..answer('0')
      ..hover('6');

    _paintFrames(road, const Size(560, 200), 20);
    road.dispose();

    expect(tester.takeException(), expected);
  });

  testWidgets('paints an empty roster without fault', (tester) async {
    const expected = null;
    final road = _driving([]);

    _paintFrames(road, _size, 2);
    road.dispose();

    expect(tester.takeException(), expected);
  });

  test('every vehicle in the fleet has its own name', () {
    final expected = fleet.length;

    expect({for (final vehicle in fleet) vehicle.name}.length, expected);
  });

  test('every vehicle stays within its length and height', () {
    const expected = <String>[];

    final strays = [
      for (final vehicle in fleet)
        for (final point in [
          for (final part in [...vehicle.body, ...vehicle.glass]) ...part,
        ])
          if (point.dx < 0 ||
              point.dx > vehicle.length ||
              point.dy < 0 ||
              point.dy > vehicle.height)
            '${vehicle.name} $point',
    ];

    expect(strays, expected);
  });

  test('a finished driver smokes once they have stepped out', () {
    final road = _after(_driving([_member('0', ProgramState.working)]), 5);

    road.sync([_member('0', ProgramState.done)]);
    _after(road, 10);

    expect(road.smoke('0'), greaterThan(0));
  });

  test('a working car gives off no smoke', () {
    const expected = 0;
    final road = _after(_driving([_member('0', ProgramState.working)]), 10);

    expect(road.smoke('0'), expected);
  });

  test('a failed car smokes from under its bonnet', () {
    final road = _driving([_member('0', ProgramState.error)]);
    for (var k = 0; k < 20; k++) {
      road.advance(const Duration(milliseconds: 100));
    }

    expect(road.smoke('0'), greaterThan(0));
  });

  test('a tank commander stands in the hatch, hips below its rim', () {
    final tank = fleet.firstWhere((v) => v.name == 'WWII tank');
    final hatch = tank.hatch!;
    final expected = Offset(hatch.dx, hatch.dy - hipHeight);

    expect(driverFeet(tank), expected);
  });

  test('a tall vehicle\'s driver stands out beyond its nose', () {
    final bus = fleet.firstWhere((v) => v.name == 'Bus');

    expect(bus.tall, isTrue);
    expect(driverFeet(bus).dx, greaterThan(bus.length));
  });

  test('a low car\'s driver stands alongside it', () {
    final sedan = fleet.firstWhere((v) => v.name == 'Sedan');
    final feet = driverFeet(sedan);

    expect(sedan.tall, isFalse);
    expect(feet.dx, inExclusiveRange(0, sedan.length));
  });

  test('a blocked car\'s windows pulse as it waits', () {
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );
    VehicleLook at(double clock) => VehicleLook(
      state: ProgramState.blocked,
      parked: true,
      clock: clock,
      phase: 0,
      turn: 0,
      flash: 0,
      lead: false,
      hovered: false,
      flickerDim: false,
    );
    final alphas = {
      for (var t = 0.0; t < 3; t += .25) windowLight(at(t), 0, palette)!.a,
    };

    expect(alphas.length, greaterThan(1));
  });

  test('a stopped car keeps its place on the shoulder as it changes', () {
    const expected = ['0', '1'];
    final road = _driving([
      _member('0', ProgramState.blocked),
      _member('1', ProgramState.done),
    ]);

    road.sync([
      _member('0', ProgramState.idle),
      _member('1', ProgramState.done),
    ]);

    expect(road.parked, expected);
  });

  test('a car back from the shoulder rejoins at the tail', () {
    const expected = ['1', '2', '0'];
    final road = _driving([
      for (var i = 0; i < 3; i++) _member('$i', ProgramState.working),
    ]);

    road.sync([
      _member('0', ProgramState.error),
      _member('1', ProgramState.working),
      _member('2', ProgramState.working),
    ]);
    road.sync([
      for (var i = 0; i < 3; i++) _member('$i', ProgramState.working),
    ]);

    expect(road.lane, expected);
  });

  test('no driver\'s feet show beneath the car they stand behind', () {
    const expected = <String>[];
    final showing = [
      for (final vehicle in fleet)
        if (!vehicle.tall && vehicle.hatch == null && !vehicle.openSided)
          for (final foot in driverLegs(vehicle))
            if (foot.dy < vehicle.body.first.map((p) => p.dy).reduce(min) + .05)
              '${vehicle.name} $foot',
    ];

    expect(showing, expected);
  });

  test('a driver beside a motorbike stands on the road', () {
    final bike = fleet.firstWhere((v) => v.name == 'Motorbike');
    final expected = driverFeet(bike).dy;

    expect(driverLegs(bike).first.dy, expected);
  });

  for (final (count, size) in [
    (6, const Size(420, 160)),
    (16, const Size(1060, 200)),
  ]) {
    test('$count names keep clear of each other at ${size.width} wide', () {
      const expected = <String>[];
      final palette = LinkPalette.of(
        terminalThemeFor(TerminalColorScheme.defaultScheme),
      );
      final overlaps = <String>[];
      for (var seed = 0; seed < 20; seed++) {
        final road = _driving([
          for (var i = 0; i < count; i++)
            LinkMember(
              id: '$i',
              name: 'a rather long session name $i',
              state: ProgramState.values[i % ProgramState.values.length],
            ),
        ], seed: seed);
        final plates = [
          for (final id in [...road.lane, ...road.parked])
            road.plateOf(id, size, palette),
        ];
        for (var k = 1; k < plates.length; k++) {
          if (plates[k].right > plates[k - 1].left) overlaps.add('$seed:$k');
        }
      }

      expect(overlaps, expected);
    });
  }

  test('a street lamp lights a vehicle most when it stands beneath', () {
    const expected = (brightest: 1.0, darkest: 0.0);
    final scenery = RoadScenery(Random(7));
    final lights = [
      for (var x = 300.0; x < 560; x++) scenery.lamplight(x, _size, _road, 0),
    ];

    expect(lights.reduce(max), closeTo(expected.brightest, .01));
    expect(lights.reduce(min), closeTo(expected.darkest, .1));
  });

  test('a street lamp\'s light moves back as the convoy drives on', () {
    const expected = 1.0;
    const driven = 40.0;
    final scenery = RoadScenery(Random(7));
    double brightestAt(double dist) {
      final spots = [for (var x = 200.0; x < 340; x++) x];
      double light(double x) => scenery.lamplight(x, _size, _road, dist);
      return spots.reduce((a, b) => light(a) >= light(b) ? a : b);
    }

    expect(brightestAt(0) - brightestAt(driven), closeTo(driven, expected));
  });

  test('the edge line lies a third of the way down to the shoulder', () {
    const expected = 164.9;

    expect(_road.edge, closeTo(expected, .01));
  });

  testWidgets('the shoulder band stands still as the convoy drives on', (
    tester,
  ) async {
    final palette = _paletteOf(TerminalColorScheme.defaultScheme);
    final scenery = RoadScenery(Random(7));
    final spots = [for (var x = 0.0; x < _size.width; x += 20) Offset(x, 172)];
    Future<List<double>> band(double dist) async => (await tester.runAsync(
      () => _luminances(
        _size,
        spots,
        (canvas) =>
            scenery.paint(canvas, _size, _road, palette, clock: 0, dist: dist),
      ),
    ))!;

    final expected = await band(0);

    expect(await band(137), expected);
  });

  testWidgets('a vehicle on the shoulder is not lit by passing lamps', (
    tester,
  ) async {
    final palette = _paletteOf(TerminalColorScheme.defaultScheme);
    final road = _driving([
      _member('0', ProgramState.working),
      _member('1', ProgramState.idle),
    ]);
    final middle = _after(road, 2).carAt('1', _size);
    // The parked body from its tail to just short of its nose, and from the
    // middle of it down past the wheels — below the lane's moving backdrop.
    final spot = [
      for (var dx = -50.0; dx <= 34; dx += 4)
        for (var dy = -4.0; dy <= 24; dy += 4) middle.translate(dx, dy),
    ];
    Future<List<double>> roof() async => (await tester.runAsync(
      () => _luminances(
        _size,
        spot,
        (canvas) => road.paint(canvas, _size, palette),
      ),
    ))!;

    final expected = await roof();
    _after(road, 1);
    final later = await roof();
    road.dispose();

    expect(later, expected);
  });

  for (final scheme in TerminalColorScheme.values) {
    final palette = _paletteOf(scheme);
    if (palette.background.computeLuminance() > .5) continue;

    testWidgets('a dark vehicle stands clear of the road in ${scheme.name}', (
      tester,
    ) async {
      const leastContrast = 1.3;
      const shadowed = true;
      final road = _driving([_member('0', ProgramState.idle)]);
      final middle = road.carAt('0', _size);
      final spots = [
        middle,
        Offset(_size.width * .45, middle.dy),
        Offset(middle.dx, _size.height - 26),
        Offset(_size.width * .45, _size.height - 26),
      ];
      final [body, behind, beneath, open] = (await tester.runAsync(
        () => _luminances(
          _size,
          spots,
          (canvas) => road.paint(canvas, _size, palette),
        ),
      ))!;
      road.dispose();

      expect((body + .05) / (behind + .05), greaterThan(leastContrast));
      expect(beneath < open, shadowed);
    });
  }

  testWidgets('a vehicle brightens under a street lamp', (tester) async {
    const expected = true;
    final palette = _paletteOf(TerminalColorScheme.defaultScheme);
    final at = Placement(
      fleet.firstWhere((v) => v.name == 'Sedan'),
      left: 10,
      base: 80,
      scale: 20,
    );
    Future<double> roof(double lamplight) async => (await tester.runAsync(
      () => _luminances(
        const Size(120, 100),
        [at.at(2.4, 1.4)],
        (canvas) => paintVehicle(
          canvas,
          Paint(),
          at,
          VehicleLook(
            state: ProgramState.idle,
            parked: true,
            clock: 0,
            phase: 0,
            turn: 0,
            flash: 0,
            lead: false,
            hovered: false,
            flickerDim: false,
            lamplight: lamplight,
          ),
          palette,
        ),
      ),
    ))!.single;

    expect(await roof(1) > await roof(0), expected);
  });

  test('only an idle vehicle spills no colour on the road', () {
    const expected = [ProgramState.idle];
    final palette = _paletteOf(TerminalColorScheme.defaultScheme);
    final dark = [
      for (final state in ProgramState.values)
        if (stateSpill(
              VehicleLook(
                state: state,
                parked: true,
                clock: 0,
                phase: 0,
                turn: 0,
                flash: 0,
                lead: false,
                hovered: false,
                flickerDim: false,
              ),
              palette,
            ) ==
            null)
          state,
    ];

    expect(dark, expected);
  });

  test('a body\'s corners are rounded off and its sides kept', () {
    const expected = (corner: false, side: true);
    final at = Placement(fleet.first, left: 0, base: 100, scale: 10);
    final square = at.rounded(const [
      Offset(0, 0),
      Offset(4, 0),
      Offset(4, 4),
      Offset(0, 4),
    ], 1);

    expect(square.contains(at.at(.1, .1)), expected.corner);
    expect(square.contains(at.at(.1, 2)), expected.side);
  });
}
