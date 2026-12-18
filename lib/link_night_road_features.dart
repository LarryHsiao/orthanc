import 'dart:math';
import 'dart:ui';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_road_fleet.dart';
import 'link_night_road_people.dart';
import 'link_night_road_vehicle.dart';
import 'program_status.dart';

const _markAlpha = .3;
const _faintAlpha = .12;
const _partTint = .25;
const _ladderTint = .35;
const _beaconBlinks = 5.0;
const _lightBarBlinks = 6.0;
const _towBlinks = 3.0;

/// Paints the part that makes [at]'s vehicle what it is — a taxi's sign, a
/// fire engine's ladder, the rider on a motorbike.
void paintFeature(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final paint = switch (at.vehicle.feature) {
    null => null,
    VehicleFeature.openTop => _openTop,
    VehicleFeature.spareWheel => _spareWheel,
    VehicleFeature.cargoBed => _cargoBed,
    VehicleFeature.slidingDoor => _slidingDoor,
    VehicleFeature.roofRails => _roofRails,
    VehicleFeature.roundFenders => _roundFenders,
    VehicleFeature.taxiSign => _taxiSign,
    VehicleFeature.lightBar => _lightBar,
    VehicleFeature.redCross => _redCross,
    VehicleFeature.ladder => _ladder,
    VehicleFeature.campDoor => _campDoor,
    VehicleFeature.destinationSign => _destinationSign,
    VehicleFeature.container => _container,
    VehicleFeature.runningBoards => _runningBoards,
    VehicleFeature.towBoom => _towBoom,
    VehicleFeature.iceCreamCone => _iceCreamCone,
    VehicleFeature.oldTurret => _oldTurret,
    VehicleFeature.modernTurret => _modernTurret,
    VehicleFeature.rider => _rider,
    VehicleFeature.skater => _skater,
  };
  paint?.call(canvas, brush, at, look, palette);
}

/// A strip [height] metres tall from ([x], [y]) to [x] + [length].
Rect _strip(Placement at, double x, double y, double length, double height) =>
    Rect.fromPoints(at.at(x, y), at.at(x + length, y - height));

/// Whether a lamp that blinks [rate] times a second is lit now.
bool _blinking(VehicleLook look, double rate) =>
    look.driving && (look.clock * rate).floor().isOdd;

/// Whether its driver is still aboard — every state but finished.
bool _aboard(VehicleLook look) => look.state != ProgramState.done;

void _openTop(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  if (!_aboard(look)) return;
  c.drawCircle(at.at(2.25, 1.18), .13 * at.scale, roadFill(b, personInk(p)));
}

void _spareWheel(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) => c.drawCircle(
  at.at(-.12, 1.05),
  .33 * at.scale,
  roadFill(b, roadTint(p, .14)),
);

void _cargoBed(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) => c.drawLine(
  at.at(.1, 1.18),
  at.at(2.1, 1.18),
  roadStroke(b, _faint(p, .15)),
);

void _slidingDoor(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) => c.drawLine(at.at(1.65, 1.95), at.at(1.65, .6), roadStroke(b, _faint(p)));

void _roofRails(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) => c.drawRect(_strip(at, .4, 1.62, 2.6, .07), roadFill(b, roadTint(p, .3)));

void _roundFenders(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  for (final wheel in at.vehicle.wheels) {
    final hub = at.at(wheel.x, wheel.radius + .1);
    final arch = Rect.fromCenter(
      center: hub,
      width: 1.0 * at.scale,
      height: .84 * at.scale,
    );
    c.drawArc(arch, pi, pi, true, roadFill(b, roadTint(p, .17)));
  }
}

void _taxiSign(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  final sign = _strip(at, 1.95, 1.71, .7, .26);
  c.drawRect(
    sign,
    roadFill(
      b,
      look.driving
          ? warmLight(p).withValues(alpha: .9)
          : roadTint(p, _partTint),
    ),
  );
  if (look.driving) {
    paintGlow(c, b, sign.center, 1.8, warmLight(p), strength: .4);
  }
}

/// A police car's bar, its two halves flashing turn about while it drives.
void _lightBar(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  c
    ..drawRect(
      _strip(at, 1.85, 1.61, .9, .16),
      roadFill(b, roadTint(p, _partTint)),
    )
    ..drawRect(
      _strip(at, .6, .72, 3.6, .1),
      roadFill(b, _faint(p, _markAlpha)),
    );
  if (!look.driving) return;
  final left = _blinking(look, _lightBarBlinks);
  final half = _strip(at, left ? 1.85 : 2.3, 1.61, .45, .16);
  final light = left ? p.working : p.foreground;
  c.drawRect(half, roadFill(b, light));
  paintGlow(c, b, half.center, 2, light, strength: .45);
}

void _redCross(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  final centre = at.at(2.0, 1.75);
  final arm = .22 * at.scale;
  final mark = roadFill(b, p.foreground.withValues(alpha: .5));
  c
    ..drawRect(
      Rect.fromCenter(center: centre, width: arm * .7, height: arm * 2),
      mark,
    )
    ..drawRect(
      Rect.fromCenter(center: centre, width: arm * 2, height: arm * .7),
      mark,
    )
    ..drawRect(_strip(at, 0, 1.37, 3.7, .12), roadFill(b, _faint(p, .25)));
  _beacon(
    c,
    b,
    at.at(4.0, 2.28),
    at.scale,
    _blinking(look, _beaconBlinks),
    p.foreground,
    p,
  );
}

void _ladder(Canvas c, Paint b, Placement at, VehicleLook look, LinkPalette p) {
  final rail = _strip(at, .3, 2.55, 7.3, .4);
  final line = roadStroke(b, roadTint(p, _ladderTint));
  c.drawRect(rail, line);
  for (var x = .6; x < 7.6; x += .5) {
    c.drawLine(at.at(x, 2.55), at.at(x, 2.15), line);
  }
  for (var x = .3; x < 6.2; x += 1.55) {
    c.drawRect(_strip(at, x, 1.85, 1.3, 1.1), roadFill(b, _faint(p, .1)));
  }
}

void _campDoor(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) => c
  ..drawRect(_strip(at, 0, 1.45, 6.3, .15), roadFill(b, _faint(p)))
  ..drawRect(_strip(at, 5.0, 2.4, .7, 1.75), roadFill(b, roadShade(p, .15)))
  ..drawRect(_strip(at, .2, 3.0, 1.2, .1), roadFill(b, _faint(p, .08)));

void _destinationSign(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) => c
  ..drawRect(_strip(at, 0, 1.4, 11, .1), roadFill(b, _faint(p)))
  ..drawRect(
    _strip(at, 10.0, 3.1, .9, .25),
    roadFill(
      b,
      look.driving ? warmLight(p).withValues(alpha: .8) : roadTint(p, .2),
    ),
  );

void _container(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  final rib = roadStroke(b, p.foreground.withValues(alpha: .07));
  for (var x = .5; x < 12; x += .6) {
    c.drawLine(at.at(x, 1.3), at.at(x, 3.8), rib);
  }
  c.drawRect(_strip(at, 11.9, 1.2, .6, .2), roadFill(b, roadTint(p, .08)));
}

void _runningBoards(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  for (final wheel in at.vehicle.wheels) {
    final hub = at.at(wheel.x, wheel.radius + .25);
    final arch = Rect.fromCenter(
      center: hub,
      width: 1.1 * at.scale,
      height: .6 * at.scale,
    );
    c.drawArc(arch, pi, pi, true, roadFill(b, roadTint(p, .2)));
  }
  c.drawRect(_strip(at, 3.85, 1.4, .15, .4), roadFill(b, roadTint(p, .2)));
}

void _towBoom(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  final hook = at.at(-.2, .7);
  c
    ..drawPath(
      Path()
        ..moveTo(at.at(3.2, 1.1).dx, at.at(3.2, 1.1).dy)
        ..lineTo(at.at(.2, 2.2).dx, at.at(.2, 2.2).dy)
        ..lineTo(hook.dx, hook.dy),
      roadStroke(b, roadTint(p, _ladderTint), width: 1.3),
    )
    ..drawArc(
      Rect.fromCircle(center: hook + const Offset(0, 1.5), radius: 1.5),
      0,
      pi,
      false,
      roadStroke(b, roadTint(p, _ladderTint)),
    );
  _beacon(
    c,
    b,
    at.at(4.5, 2.38),
    at.scale,
    _blinking(look, _towBlinks),
    p.blocked,
    p,
  );
}

void _iceCreamCone(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  final tip = at.at(1.7, 2.2);
  final w = .22 * at.scale;
  c
    ..drawRect(_strip(at, .4, 1.35, 2.3, .1), roadFill(b, _faint(p, .1)))
    ..drawPath(
      Path()
        ..moveTo(tip.dx - w, tip.dy - .25 * at.scale)
        ..lineTo(tip.dx + w, tip.dy - .25 * at.scale)
        ..lineTo(tip.dx, tip.dy + .1 * at.scale)
        ..close(),
      roadFill(b, Color.lerp(p.blocked, p.foreground, .6)!),
    )
    ..drawCircle(
      tip - Offset(0, .37 * at.scale),
      .24 * at.scale,
      roadFill(b, p.foreground),
    );
}

/// The WWII tank's muzzle brake and its commander's hatch lid.
void _oldTurret(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) => c
  ..drawRect(_strip(at, 7.0, 2.38, .4, .22), roadFill(b, roadTint(p, .2)))
  ..drawRect(_strip(at, 2.7, 2.72, .5, .08), roadFill(b, roadTint(p, .2)));

/// The Cold War tank's bore evacuator half way down its gun, and the
/// skirt hung over its track.
void _modernTurret(
  Canvas c,
  Paint b,
  Placement at,
  VehicleLook look,
  LinkPalette p,
) {
  c.drawOval(
    Rect.fromCenter(
      center: at.at(7.3, 2.11),
      width: .9 * at.scale,
      height: .24 * at.scale,
    ),
    roadFill(b, roadTint(p, .2)),
  );
  final skirt = _strip(at, .3, 1.45, 6.2, .5);
  c.drawRect(skirt, roadFill(b, roadTint(p, .13)));
  final seam = roadStroke(b, roadShade(p, .2), width: .7);
  for (var x = 1.1; x < 6.5; x += .9) {
    c.drawLine(at.at(x, 1.45), at.at(x, .95), seam);
  }
}

void _rider(Canvas c, Paint b, Placement at, VehicleLook look, LinkPalette p) {
  if (_aboard(look)) paintRider(c, b, at, p);
}

void _skater(Canvas c, Paint b, Placement at, VehicleLook look, LinkPalette p) {
  if (_aboard(look)) paintSkater(c, b, at, look, p);
}

/// A roof lamp at [at], flashing [light] when [on].
void _beacon(
  Canvas c,
  Paint b,
  Offset at,
  double scale,
  bool on,
  Color light,
  LinkPalette p,
) {
  final lamp = Rect.fromCenter(
    center: at,
    width: .5 * scale,
    height: .18 * scale,
  );
  c.drawRect(lamp, roadFill(b, on ? light : roadTint(p, _partTint + .05)));
  if (on) paintGlow(c, b, lamp.center, 2, light, strength: .4);
}

Color _faint(LinkPalette p, [double alpha = _faintAlpha]) =>
    p.foreground.withValues(alpha: alpha);
