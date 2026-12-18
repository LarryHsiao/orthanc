import 'dart:ui';

/// One wheel of a [Vehicle]: where along it the axle sits and how big the
/// wheel is, in metres.
typedef Wheel = ({double x, double radius});

/// The one part a [Vehicle] carries besides its body, glass and wheels —
/// the roof sign that makes a taxi a taxi, the ladder of a fire engine.
enum VehicleFeature {
  openTop,
  spareWheel,
  cargoBed,
  slidingDoor,
  roofRails,
  roundFenders,
  taxiSign,
  lightBar,
  redCross,
  ladder,
  campDoor,
  destinationSign,
  container,
  runningBoards,
  towBoom,
  iceCreamCone,
  oldTurret,
  modernTurret,
  rider,
  skater,
}

/// A road vehicle in side view, facing right, in metres: x runs from its
/// tail (0) to its nose ([length]), y up from the road.
///
/// Every vehicle is a generic shape of its kind, not any maker's model.
class Vehicle {
  const Vehicle({
    required this.name,
    required this.length,
    required this.height,
    required this.body,
    required this.glass,
    required this.wheels,
    required this.head,
    required this.tail,
    this.feature,
    this.tracked = false,
    this.hatch,
  });

  /// What it is called, for a test or a reader of this file.
  final String name;
  final double length;

  /// How tall it stands, its roof sign or rider included.
  final double height;

  /// The outlines of its body, painted in order.
  final List<List<Offset>> body;

  /// Its windows, lit as its session works, waits or rests.
  final List<List<Offset>> glass;
  final List<Wheel> wheels;

  /// Where its headlamp and its tail lamp sit.
  final Offset head;
  final Offset tail;

  final VehicleFeature? feature;

  /// Whether its wheels run inside a track.
  final bool tracked;

  /// Where a tank's commander sits up out of the turret, in place of a
  /// driver stepping down beside it.
  final Offset? hatch;

  /// Whether a driver standing beside it would be hidden by its roof.
  bool get tall => height > Vehicle.personHeight - .15;

  /// Whether it is ridden rather than sat in, so it hides nobody's legs.
  bool get openSided =>
      feature == VehicleFeature.rider || feature == VehicleFeature.skater;

  static const personHeight = 1.75;
}

/// A window or panel from ([x0], [y0]) to ([x1], [y1]).
List<Offset> _box(double x0, double y0, double x1, double y1) => [
  Offset(x0, y0),
  Offset(x1, y0),
  Offset(x1, y1),
  Offset(x0, y1),
];

const _sedanBody = [
  Offset(0, .35),
  Offset(0, .85),
  Offset(.3, .95),
  Offset(1.2, 1.0),
  Offset(1.7, 1.42),
  Offset(3.0, 1.45),
  Offset(3.6, 1.0),
  Offset(4.6, .9),
  Offset(4.7, .7),
  Offset(4.7, .35),
];

const _sedanGlass = [
  [
    Offset(1.8, 1.02),
    Offset(2.35, 1.02),
    Offset(2.35, 1.35),
    Offset(1.95, 1.35),
  ],
  [
    Offset(2.45, 1.02),
    Offset(3.4, 1.02),
    Offset(2.95, 1.37),
    Offset(2.45, 1.37),
  ],
];

const List<Wheel> _sedanWheels = [
  (x: .95, radius: .33),
  (x: 3.75, radius: .33),
];

Vehicle _sedanShaped(
  String name, {
  required double height,
  VehicleFeature? feature,
}) => Vehicle(
  name: name,
  length: 4.7,
  height: height,
  body: const [_sedanBody],
  glass: _sedanGlass,
  wheels: _sedanWheels,
  head: const Offset(4.66, .72),
  tail: const Offset(.04, .78),
  feature: feature,
);

/// Every vehicle a session may drive.
final fleet = <Vehicle>[
  _sedanShaped('Sedan', height: 1.45),
  const Vehicle(
    name: 'Hatchback',
    length: 4.0,
    height: 1.48,
    body: [
      [
        Offset(0, .35),
        Offset(0, .95),
        Offset(.15, 1.4),
        Offset(2.4, 1.48),
        Offset(3.0, 1.0),
        Offset(3.9, .88),
        Offset(4.0, .7),
        Offset(4.0, .35),
      ],
    ],
    glass: [
      [
        Offset(.3, 1.02),
        Offset(.95, 1.02),
        Offset(.95, 1.35),
        Offset(.25, 1.32),
      ],
      [
        Offset(1.05, 1.02),
        Offset(2.85, 1.02),
        Offset(2.35, 1.4),
        Offset(1.05, 1.4),
      ],
    ],
    wheels: [(x: .75, radius: .32), (x: 3.25, radius: .32)],
    head: Offset(3.96, .72),
    tail: Offset(.04, .85),
  ),
  const Vehicle(
    name: 'Sports coupe',
    length: 4.4,
    height: 1.2,
    body: [
      [
        Offset(0, .3),
        Offset(0, .8),
        Offset(1.0, .9),
        Offset(1.9, 1.2),
        Offset(2.8, 1.18),
        Offset(3.5, .75),
        Offset(4.4, .55),
        Offset(4.4, .3),
      ],
    ],
    glass: [
      [
        Offset(2.0, .92),
        Offset(3.3, .8),
        Offset(2.75, 1.12),
        Offset(2.0, 1.14),
      ],
    ],
    wheels: [(x: .85, radius: .32), (x: 3.6, radius: .32)],
    head: Offset(4.35, .52),
    tail: Offset(.04, .7),
  ),
  const Vehicle(
    name: 'Convertible',
    length: 4.5,
    height: 1.28,
    body: [
      [
        Offset(0, .32),
        Offset(0, .9),
        Offset(2.95, .9),
        Offset(4.4, .78),
        Offset(4.5, .6),
        Offset(4.5, .32),
      ],
    ],
    glass: [
      [
        Offset(2.95, .9),
        Offset(3.1, .9),
        Offset(2.75, 1.28),
        Offset(2.62, 1.28),
      ],
    ],
    wheels: [(x: .95, radius: .33), (x: 3.7, radius: .33)],
    head: Offset(4.46, .62),
    tail: Offset(.04, .8),
    feature: VehicleFeature.openTop,
  ),
  const Vehicle(
    name: 'SUV',
    length: 4.8,
    height: 1.75,
    body: [
      [
        Offset(0, .45),
        Offset(0, 1.2),
        Offset(.1, 1.7),
        Offset(3.3, 1.75),
        Offset(3.9, 1.15),
        Offset(4.75, 1.05),
        Offset(4.8, .8),
        Offset(4.8, .45),
      ],
    ],
    glass: [
      [Offset(.25, 1.22), Offset(1.4, 1.22), Offset(1.4, 1.6), Offset(.2, 1.6)],
      [
        Offset(1.5, 1.22),
        Offset(3.75, 1.22),
        Offset(3.25, 1.65),
        Offset(1.5, 1.65),
      ],
    ],
    wheels: [(x: 1.0, radius: .38), (x: 3.85, radius: .38)],
    head: Offset(4.75, .88),
    tail: Offset(.04, 1.05),
  ),
  Vehicle(
    name: 'Off-roader',
    length: 4.2,
    height: 1.85,
    body: const [
      [
        Offset(0, .5),
        Offset(0, 1.85),
        Offset(2.6, 1.85),
        Offset(2.7, 1.25),
        Offset(4.1, 1.2),
        Offset(4.2, 1.0),
        Offset(4.2, .5),
      ],
    ],
    glass: [_box(.2, 1.3, 1.25, 1.72), _box(1.35, 1.3, 2.55, 1.72)],
    wheels: const [(x: .85, radius: .42), (x: 3.4, radius: .42)],
    head: const Offset(4.15, 1.0),
    tail: const Offset(.04, 1.1),
    feature: VehicleFeature.spareWheel,
  ),
  const Vehicle(
    name: 'Pickup',
    length: 5.3,
    height: 1.85,
    body: [
      [
        Offset(0, .5),
        Offset(0, 1.2),
        Offset(2.15, 1.2),
        Offset(2.2, 1.85),
        Offset(3.5, 1.85),
        Offset(4.1, 1.25),
        Offset(5.2, 1.15),
        Offset(5.3, .9),
        Offset(5.3, .5),
      ],
    ],
    glass: [
      [
        Offset(2.35, 1.3),
        Offset(3.95, 1.3),
        Offset(3.45, 1.75),
        Offset(2.35, 1.75),
      ],
    ],
    wheels: [(x: 1.0, radius: .4), (x: 4.2, radius: .4)],
    head: Offset(5.25, .95),
    tail: Offset(.04, 1.0),
    feature: VehicleFeature.cargoBed,
  ),
  Vehicle(
    name: 'Minivan',
    length: 4.9,
    height: 2.0,
    body: const [
      [
        Offset(0, .4),
        Offset(0, 1.95),
        Offset(3.6, 2.0),
        Offset(4.5, 1.15),
        Offset(4.9, 1.0),
        Offset(4.9, .4),
      ],
    ],
    glass: [
      _box(.3, 1.3, 1.6, 1.85),
      _box(1.7, 1.3, 2.9, 1.87),
      const [
        Offset(3.0, 1.25),
        Offset(4.3, 1.25),
        Offset(3.65, 1.9),
        Offset(3.0, 1.9),
      ],
    ],
    wheels: const [(x: .9, radius: .35), (x: 3.9, radius: .35)],
    head: const Offset(4.85, .85),
    tail: const Offset(.04, 1.0),
    feature: VehicleFeature.slidingDoor,
  ),
  const Vehicle(
    name: 'Estate',
    length: 4.9,
    height: 1.55,
    body: [
      [
        Offset(0, .35),
        Offset(0, 1.0),
        Offset(.1, 1.48),
        Offset(3.2, 1.5),
        Offset(3.8, 1.0),
        Offset(4.8, .9),
        Offset(4.9, .7),
        Offset(4.9, .35),
      ],
    ],
    glass: [
      [Offset(.25, 1.02), Offset(1.3, 1.02), Offset(1.3, 1.4), Offset(.2, 1.4)],
      [
        Offset(1.4, 1.02),
        Offset(3.65, 1.02),
        Offset(3.15, 1.42),
        Offset(1.4, 1.42),
      ],
    ],
    wheels: [(x: .95, radius: .33), (x: 3.95, radius: .33)],
    head: Offset(4.86, .72),
    tail: Offset(.04, .85),
    feature: VehicleFeature.roofRails,
  ),
  const Vehicle(
    name: 'Microcar',
    length: 2.7,
    height: 1.55,
    body: [
      [
        Offset(0, .35),
        Offset(0, 1.5),
        Offset(1.7, 1.55),
        Offset(2.4, .95),
        Offset(2.7, .8),
        Offset(2.7, .35),
      ],
    ],
    glass: [
      [
        Offset(.25, 1.0),
        Offset(2.05, 1.0),
        Offset(1.6, 1.45),
        Offset(.25, 1.45),
      ],
    ],
    wheels: [(x: .5, radius: .28), (x: 2.2, radius: .28)],
    head: Offset(2.66, .7),
    tail: Offset(.04, .9),
  ),
  const Vehicle(
    name: 'Bubble car',
    length: 3.9,
    height: 1.5,
    body: [
      [
        Offset(0, .35),
        Offset(.05, .6),
        Offset(.32, .91),
        Offset(.59, 1.1),
        Offset(.86, 1.25),
        Offset(1.14, 1.36),
        Offset(1.41, 1.44),
        Offset(1.68, 1.48),
        Offset(1.95, 1.5),
        Offset(2.22, 1.48),
        Offset(2.49, 1.44),
        Offset(2.76, 1.36),
        Offset(3.04, 1.25),
        Offset(3.31, 1.1),
        Offset(3.58, .91),
        Offset(3.85, .6),
        Offset(3.9, .35),
      ],
    ],
    glass: [
      [
        Offset(.95, 1.0),
        Offset(1.8, 1.0),
        Offset(1.8, 1.36),
        Offset(1.25, 1.3),
      ],
      [
        Offset(1.9, 1.0),
        Offset(2.8, 1.0),
        Offset(2.45, 1.33),
        Offset(1.9, 1.38),
      ],
    ],
    wheels: [(x: .75, radius: .32), (x: 3.1, radius: .32)],
    head: Offset(3.75, .75),
    tail: Offset(.1, .8),
    feature: VehicleFeature.roundFenders,
  ),
  _sedanShaped('Taxi', height: 1.72, feature: VehicleFeature.taxiSign),
  _sedanShaped('Police car', height: 1.62, feature: VehicleFeature.lightBar),
  Vehicle(
    name: 'Ambulance',
    length: 5.6,
    height: 2.75,
    body: const [
      [
        Offset(0, .45),
        Offset(0, 2.6),
        Offset(3.7, 2.6),
        Offset(3.75, 2.15),
        Offset(4.4, 2.1),
        Offset(5.3, 1.2),
        Offset(5.6, 1.05),
        Offset(5.6, .45),
      ],
    ],
    glass: [
      const [Offset(4.45, 1.3), Offset(5.15, 1.3), Offset(4.45, 1.98)],
      _box(.3, 1.65, .9, 2.2),
    ],
    wheels: const [(x: 1.0, radius: .38), (x: 4.4, radius: .38)],
    head: const Offset(5.55, .9),
    tail: const Offset(.04, 1.0),
    feature: VehicleFeature.redCross,
  ),
  Vehicle(
    name: 'Fire engine',
    length: 8.5,
    height: 3.0,
    body: const [
      [
        Offset(0, .5),
        Offset(0, 2.0),
        Offset(6.3, 2.0),
        Offset(6.4, 2.8),
        Offset(8.3, 2.8),
        Offset(8.5, 2.4),
        Offset(8.5, .5),
      ],
    ],
    glass: [_box(6.6, 1.6, 8.3, 2.6)],
    wheels: const [
      (x: 1.1, radius: .5),
      (x: 2.3, radius: .5),
      (x: 7.2, radius: .5),
    ],
    head: const Offset(8.45, 1.0),
    tail: const Offset(.04, 1.0),
    feature: VehicleFeature.ladder,
  ),
  Vehicle(
    name: 'Limousine',
    length: 6.6,
    height: 1.45,
    body: const [
      [
        Offset(0, .35),
        Offset(0, .85),
        Offset(.3, .95),
        Offset(1.2, 1.0),
        Offset(1.7, 1.42),
        Offset(4.9, 1.45),
        Offset(5.5, 1.0),
        Offset(6.5, .9),
        Offset(6.6, .7),
        Offset(6.6, .35),
      ],
    ],
    glass: [
      const [
        Offset(1.8, 1.02),
        Offset(2.6, 1.02),
        Offset(2.6, 1.35),
        Offset(1.95, 1.35),
      ],
      _box(2.7, 1.02, 4.2, 1.37),
      const [
        Offset(4.3, 1.02),
        Offset(5.3, 1.02),
        Offset(4.85, 1.37),
        Offset(4.3, 1.37),
      ],
    ],
    wheels: const [(x: .95, radius: .33), (x: 5.65, radius: .33)],
    head: const Offset(6.56, .72),
    tail: const Offset(.04, .78),
  ),
  Vehicle(
    name: 'Camper',
    length: 7.0,
    height: 3.05,
    body: const [
      [
        Offset(0, .5),
        Offset(0, 3.0),
        Offset(6.2, 3.05),
        Offset(6.3, 2.3),
        Offset(7.0, 1.25),
        Offset(7.0, .5),
      ],
    ],
    glass: [
      const [
        Offset(6.15, 1.3),
        Offset(6.85, 1.3),
        Offset(6.3, 1.95),
        Offset(6.15, 1.95),
      ],
      _box(1.0, 1.7, 2.3, 2.4),
      _box(3.5, 1.8, 4.4, 2.4),
    ],
    wheels: const [(x: 1.4, radius: .42), (x: 5.6, radius: .42)],
    head: const Offset(6.95, 1.0),
    tail: const Offset(.04, 1.0),
    feature: VehicleFeature.campDoor,
  ),
  Vehicle(
    name: 'Bus',
    length: 11,
    height: 3.2,
    body: const [
      [
        Offset(0, .45),
        Offset(0, 3.1),
        Offset(.2, 3.2),
        Offset(10.7, 3.2),
        Offset(11, 2.9),
        Offset(11, .45),
      ],
    ],
    glass: [
      _box(10.3, 1.2, 10.95, 2.9),
      for (var k = 0; k < 7; k++)
        _box(.6 + k * 1.35, 1.6, 1.8 + k * 1.35, 2.75),
    ],
    wheels: const [(x: 2.3, radius: .5), (x: 8.6, radius: .5)],
    head: const Offset(10.95, .85),
    tail: const Offset(.04, .9),
    feature: VehicleFeature.destinationSign,
  ),
  const Vehicle(
    name: 'Container truck',
    length: 16,
    height: 3.9,
    body: [
      [Offset(0, 1.2), Offset(0, 3.9), Offset(12.0, 3.9), Offset(12.0, 1.2)],
      [
        Offset(12.2, .6),
        Offset(12.2, 3.4),
        Offset(14.6, 3.5),
        Offset(15.8, 2.4),
        Offset(16, 1.0),
        Offset(16, .6),
      ],
    ],
    glass: [
      [Offset(14.7, 2.0), Offset(15.55, 2.0), Offset(14.7, 3.2)],
    ],
    wheels: [
      (x: 1.0, radius: .5),
      (x: 2.15, radius: .5),
      (x: 13.0, radius: .5),
      (x: 15.0, radius: .5),
    ],
    head: Offset(15.95, .9),
    tail: Offset(.04, 1.4),
    feature: VehicleFeature.container,
  ),
  Vehicle(
    name: 'Vintage car',
    length: 4.0,
    height: 1.75,
    body: const [
      [
        Offset(0, .55),
        Offset(0, 1.0),
        Offset(.4, 1.05),
        Offset(.5, 1.72),
        Offset(2.2, 1.75),
        Offset(2.3, 1.05),
        Offset(3.9, 1.0),
        Offset(4.0, .55),
      ],
    ],
    glass: [_box(.7, 1.15, 1.35, 1.6), _box(1.45, 1.15, 2.1, 1.6)],
    wheels: const [(x: .6, radius: .38), (x: 3.3, radius: .38)],
    head: const Offset(3.95, 1.1),
    tail: const Offset(.04, .9),
    feature: VehicleFeature.runningBoards,
  ),
  Vehicle(
    name: 'Tow truck',
    length: 6.4,
    height: 2.6,
    body: const [
      [
        Offset(0, .5),
        Offset(0, 1.1),
        Offset(3.8, 1.1),
        Offset(3.8, 2.3),
        Offset(5.3, 2.3),
        Offset(6.2, 1.3),
        Offset(6.4, 1.1),
        Offset(6.4, .5),
      ],
    ],
    glass: [_box(4.0, 1.4, 5.25, 2.15)],
    wheels: const [(x: 1.0, radius: .42), (x: 5.2, radius: .42)],
    head: const Offset(6.35, .9),
    tail: const Offset(.04, .9),
    feature: VehicleFeature.towBoom,
  ),
  Vehicle(
    name: 'Ice-cream van',
    length: 5.2,
    height: 2.85,
    body: const [
      [
        Offset(0, .4),
        Offset(0, 2.2),
        Offset(3.8, 2.25),
        Offset(4.7, 1.2),
        Offset(5.2, 1.0),
        Offset(5.2, .4),
      ],
    ],
    glass: [
      const [
        Offset(3.25, 1.3),
        Offset(4.6, 1.3),
        Offset(3.85, 2.15),
        Offset(3.25, 2.15),
      ],
      _box(.5, 1.3, 2.6, 1.95),
    ],
    wheels: const [(x: .95, radius: .36), (x: 4.15, radius: .36)],
    head: const Offset(5.15, .85),
    tail: const Offset(.04, 1.0),
    feature: VehicleFeature.iceCreamCone,
  ),
  const Vehicle(
    name: 'WWII tank',
    length: 7.4,
    height: 2.65,
    body: [
      [
        Offset(0, .45),
        Offset(0, 1.75),
        Offset(.4, 1.9),
        Offset(4.6, 1.9),
        Offset(5.9, 1.3),
        Offset(5.9, .75),
        Offset(5.4, .45),
      ],
      [
        Offset(1.6, 1.9),
        Offset(1.65, 1.9),
        Offset(1.92, 2.23),
        Offset(2.18, 2.42),
        Offset(2.44, 2.55),
        Offset(2.71, 2.62),
        Offset(2.97, 2.65),
        Offset(3.24, 2.62),
        Offset(3.5, 2.55),
        Offset(3.77, 2.42),
        Offset(4.04, 2.23),
        Offset(4.3, 1.9),
      ],
      [
        Offset(4.2, 2.2),
        Offset(7.4, 2.2),
        Offset(7.4, 2.34),
        Offset(4.2, 2.34),
      ],
    ],
    glass: [
      [
        Offset(4.95, 1.55),
        Offset(5.35, 1.42),
        Offset(5.4, 1.52),
        Offset(4.95, 1.66),
      ],
    ],
    wheels: [
      (x: .75, radius: .3),
      (x: 1.5, radius: .32),
      (x: 2.25, radius: .32),
      (x: 3.0, radius: .32),
      (x: 3.75, radius: .32),
      (x: 4.5, radius: .32),
      (x: 5.25, radius: .3),
    ],
    head: Offset(5.75, 1.4),
    tail: Offset(.04, 1.3),
    feature: VehicleFeature.oldTurret,
    tracked: true,
    hatch: Offset(2.95, 2.62),
  ),
  const Vehicle(
    name: 'Cold War tank',
    length: 9.6,
    height: 2.45,
    body: [
      [
        Offset(0, .5),
        Offset(0, 1.6),
        Offset(.3, 1.75),
        Offset(5.4, 1.75),
        Offset(6.9, 1.35),
        Offset(6.9, .9),
        Offset(6.4, .5),
      ],
      [
        Offset(1.8, 1.75),
        Offset(1.6, 2.2),
        Offset(2.0, 2.45),
        Offset(4.6, 2.45),
        Offset(5.4, 2.15),
        Offset(5.4, 1.75),
      ],
      [
        Offset(5.3, 2.05),
        Offset(9.6, 2.05),
        Offset(9.6, 2.17),
        Offset(5.3, 2.17),
      ],
    ],
    glass: [
      [
        Offset(4.7, 2.2),
        Offset(5.1, 2.05),
        Offset(5.15, 2.13),
        Offset(4.75, 2.3),
      ],
    ],
    wheels: [
      (x: .75, radius: .34),
      (x: 1.6, radius: .36),
      (x: 2.45, radius: .36),
      (x: 3.3, radius: .36),
      (x: 4.15, radius: .36),
      (x: 5.0, radius: .36),
      (x: 5.85, radius: .34),
    ],
    head: Offset(6.8, 1.4),
    tail: Offset(.04, 1.3),
    feature: VehicleFeature.modernTurret,
    tracked: true,
    hatch: Offset(3.0, 2.45),
  ),
  const Vehicle(
    name: 'Motorbike',
    length: 2.2,
    height: 1.55,
    body: [
      [
        Offset(.4, .72),
        Offset(.6, .95),
        Offset(1.0, .95),
        Offset(1.25, 1.05),
        Offset(1.55, 1.05),
        Offset(1.72, .85),
        Offset(1.4, .58),
        Offset(.8, .55),
      ],
    ],
    glass: [
      [Offset(1.82, 1.02), Offset(1.95, 1.02), Offset(1.84, 1.3)],
    ],
    wheels: [(x: .35, radius: .32), (x: 1.85, radius: .32)],
    head: Offset(2.0, .92),
    tail: Offset(.2, .86),
    feature: VehicleFeature.rider,
  ),
  Vehicle(
    name: 'Kick scooter',
    length: 1.1,
    height: 1.6,
    body: [
      _box(.05, .12, .95, .18),
      const [
        Offset(.88, .18),
        Offset(.97, .18),
        Offset(.93, 1.1),
        Offset(.86, 1.1),
      ],
      _box(.76, 1.08, 1.02, 1.14),
    ],
    glass: const [],
    wheels: const [(x: .1, radius: .09), (x: .98, radius: .09)],
    head: const Offset(.95, .98),
    tail: const Offset(.05, .24),
    feature: VehicleFeature.skater,
  ),
];
