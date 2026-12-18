import 'dart:math';
import 'dart:ui';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_road_fleet.dart';
import 'link_night_road_vehicle.dart';

/// How long one draw on a cigarette and the wait after it take, in seconds,
/// and how much of that the hand is up at the mouth.
const smokeCycle = 4.0;
const _dragLength = .9;
const _handRise = .25;

/// When in a cycle the driver breathes out.
const exhaleAt = 1.0;

/// How high a standing person's hips ride, in metres.
const hipHeight = .85;
const _kneeHeight = .45;
const _neckHeight = 1.42;
const _headHeight = 1.6;
const _headRadius = .12;
const _standBeyondNose = .45;
const _standAlong = .62;
const _farSide = .25;
const _tallFarSide = .05;
const _kickSpeed = 4.0;
const _inkTint = .5;
const _emberGlow = 1.5;
const _emberDimGlow = 1.0;
const _driftBack = .8;
const _wispRise = 1.8;
const _breathRise = 1.0;
const _puffAlpha = .32;

/// The grey of a figure against the night.
Color personInk(LinkPalette palette) => roadTint(palette, _inkTint);

/// The glow of a lit cigarette's tip.
Color _ember(LinkPalette palette) =>
    Color.lerp(palette.blocked, palette.error, .5)!;

/// Where a finished vehicle's driver stands, in metres: beside it on the
/// far side, its body hiding their legs; by its nose when it is too tall
/// to see over; up in the hatch of a tank.
Offset driverFeet(Vehicle vehicle) {
  if (vehicle.hatch case final hatch?) {
    return Offset(hatch.dx, hatch.dy - hipHeight);
  }
  return vehicle.tall
      ? Offset(vehicle.length + _standBeyondNose, _tallFarSide)
      : Offset(vehicle.length * _standAlong, _farSide);
}

/// The line of a standing driver's legs, foot to hip to foot, in metres —
/// cut off at the knee where the vehicle's body hides the rest, so no feet
/// show beneath it.
List<Offset> driverLegs(Vehicle vehicle) {
  final feet = driverFeet(vehicle);
  final hidden = !vehicle.tall && !vehicle.openSided;
  final cut = hidden ? _kneeHeight : 0.0;
  return [
    feet + Offset(-.1, cut),
    feet + const Offset(0, hipHeight),
    feet + Offset(.1, cut),
  ];
}

/// How far the hand is raised toward the mouth at [time] seconds into the
/// driver's smoking, from 0 down to 1 at the lips.
double _lift(double time) {
  final t = time % smokeCycle;
  if (t >= _dragLength) return 0;
  return min(1.0, min(t, _dragLength - t) / _handRise);
}

/// Whether the driver is drawing on the cigarette at [time].
bool drawing(double time) => time % smokeCycle < _dragLength;

/// Where the cigarette's tip is at [time], in metres along the vehicle.
Offset emberAt(Vehicle vehicle, double time) {
  final feet = driverFeet(vehicle);
  final lift = _lift(time);
  return Offset(
    feet.dx + .44 - .18 * lift,
    feet.dy + _neckHeight - .35 + .48 * lift,
  );
}

/// Where the driver's mouth is, in metres along the vehicle.
Offset mouthAt(Vehicle vehicle) {
  final feet = driverFeet(vehicle);
  return Offset(feet.dx + .15, feet.dy + _headHeight);
}

/// A wisp off a cigarette or a breath of smoke: where it rose from, in
/// metres along its vehicle, and how far through its life it is.
class Puff {
  Puff(this.from, {required this.breath});

  final Offset from;
  final bool breath;

  /// From 0 as it rises to 1 as it is gone.
  double age = 0;
}

/// A driver out beside their vehicle, smoking — their legs hidden by it
/// unless they stand by its nose, and their smoke drifting back.
void paintDriver(
  Canvas canvas,
  Paint brush,
  Placement at,
  double time,
  List<Puff> puffs,
  LinkPalette palette,
) {
  final feet = driverFeet(at.vehicle);
  if (at.vehicle.hatch == null) _paintLegs(canvas, brush, at, palette);
  _paintTorso(canvas, brush, at, feet, time, palette);
  _paintCigarette(canvas, brush, at, time, palette);
  for (final puff in puffs) {
    paintPuff(canvas, brush, at, puff, palette);
  }
}

void _paintLegs(
  Canvas canvas,
  Paint brush,
  Placement at,
  LinkPalette palette,
) => _line(canvas, brush, at, driverLegs(at.vehicle), .16, palette);

void _paintTorso(
  Canvas canvas,
  Paint brush,
  Placement at,
  Offset feet,
  double time,
  LinkPalette palette,
) {
  final lift = _lift(time);
  final neck = feet + const Offset(0, _neckHeight);
  _line(
    canvas,
    brush,
    at,
    [feet + const Offset(0, hipHeight), neck],
    .3,
    palette,
  );
  _line(
    canvas,
    brush,
    at,
    [
      neck - const Offset(0, .1),
      neck + Offset(.25, -.35 + .25 * lift),
      emberAt(at.vehicle, time) - const Offset(.12, 0),
    ],
    .12,
    palette,
  );
  _head(canvas, brush, at, feet + const Offset(0, _headHeight), palette);
}

void _paintCigarette(
  Canvas canvas,
  Paint brush,
  Placement at,
  double time,
  LinkPalette palette,
) {
  final tip = at.of(emberAt(at.vehicle, time));
  final lit = drawing(time);
  paintGlow(
    canvas,
    brush,
    tip,
    lit ? _emberGlow : _emberDimGlow,
    _ember(palette),
    strength: lit ? .75 : .35,
  );
  canvas.drawCircle(
    tip,
    max(.7, .05 * at.scale),
    roadFill(brush, lit ? warmLight(palette) : _ember(palette)),
  );
}

/// A puff of smoke [puff] rising off [at]'s vehicle, drifting back and
/// thinning as it goes.
void paintPuff(
  Canvas canvas,
  Paint brush,
  Placement at,
  Puff puff,
  LinkPalette palette,
) {
  final t = puff.age;
  final rise = puff.breath ? _breathRise : _wispRise;
  final centre = at.of(puff.from + Offset(-t * _driftBack, t * rise));
  final radius = puff.breath ? 2.5 + t * 6 : .8 + t * 3;
  canvas.drawCircle(
    centre + Offset(sin(t * 6) * 1.5, 0),
    radius,
    roadFill(brush, palette.idle.withValues(alpha: _puffAlpha * (1 - t))),
  );
}

/// A driver sat in an open car: their head, and their shoulders over the
/// door.
void paintSeated(
  Canvas canvas,
  Paint brush,
  Placement at,
  LinkPalette palette,
) {
  _line(
    canvas,
    brush,
    at,
    const [Offset(2.12, 1.0), Offset(2.3, 1.0)],
    .2,
    palette,
  );
  _head(canvas, brush, at, const Offset(2.25, 1.24), palette);
}

/// A rider sat astride a motorbike, leaning to the bars.
void paintRider(Canvas canvas, Paint brush, Placement at, LinkPalette palette) {
  _line(
    canvas,
    brush,
    at,
    const [Offset(1.0, 1.0), Offset(1.4, .72), Offset(1.3, .42)],
    .14,
    palette,
  );
  _line(
    canvas,
    brush,
    at,
    const [Offset(1.0, 1.0), Offset(1.32, 1.5)],
    .3,
    palette,
  );
  _line(
    canvas,
    brush,
    at,
    const [Offset(1.3, 1.45), Offset(1.62, 1.2), Offset(1.8, 1.08)],
    .11,
    palette,
  );
  _head(canvas, brush, at, const Offset(1.45, 1.66), palette, radius: .14);
}

/// A rider stood on a kick scooter, pushing off with one foot while their
/// session works.
void paintSkater(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final push = look.driving
      ? max(0.0, sin(look.clock * _kickSpeed + look.phase))
      : 0.0;
  _line(
    canvas,
    brush,
    at,
    const [Offset(.45, .18), Offset(.48, .9)],
    .14,
    palette,
  );
  _line(
    canvas,
    brush,
    at,
    [
      const Offset(.48, .9),
      Offset(.3 - .25 * push, .4),
      Offset(.25 - .35 * push, .05 + .1 * push),
    ],
    .13,
    palette,
  );
  _line(
    canvas,
    brush,
    at,
    const [Offset(.48, .9), Offset(.5, 1.45)],
    .28,
    palette,
  );
  _line(
    canvas,
    brush,
    at,
    const [Offset(.5, 1.4), Offset(.7, 1.25), Offset(.86, 1.12)],
    .1,
    palette,
  );
  _head(canvas, brush, at, const Offset(.52, 1.62), palette);
}

/// A limb or a body: a round-ended line through [points], [width] metres
/// thick, and never thinner than a pixel.
void _line(
  Canvas canvas,
  Paint brush,
  Placement at,
  List<Offset> points,
  double width,
  LinkPalette palette,
) {
  final path = Path()..addPolygon([for (final p in points) at.of(p)], false);
  canvas.drawPath(
    path,
    roadStroke(
      brush,
      personInk(palette),
      width: max(1.0, width * at.scale),
      round: true,
    ),
  );
}

void _head(
  Canvas canvas,
  Paint brush,
  Placement at,
  Offset centre,
  LinkPalette palette, {
  double radius = _headRadius,
}) => canvas.drawCircle(
  at.of(centre),
  max(1.2, radius * at.scale),
  roadFill(brush, personInk(palette)),
);
