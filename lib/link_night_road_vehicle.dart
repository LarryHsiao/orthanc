import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_road_features.dart';
import 'link_night_road_fleet.dart';
import 'link_night_road_light.dart';
import 'program_status.dart';

/// A [Vehicle] set down in the picture: its tail at [left], its wheels on
/// the road at [base], [scale] pixels to the metre.
class Placement {
  const Placement(
    this.vehicle, {
    required this.left,
    required this.base,
    required this.scale,
  });

  final Vehicle vehicle;
  final double left;
  final double base;
  final double scale;

  /// The point [x] metres along the vehicle and [y] up from the road.
  Offset at(double x, double y) => Offset(left + x * scale, base - y * scale);

  Offset of(Offset metres) => at(metres.dx, metres.dy);

  Path outline(List<Offset> points) =>
      Path()..addPolygon([for (final p in points) of(p)], true);

  /// The outline through [points] with every corner rounded off, up to
  /// [radius] metres.
  Path rounded(List<Offset> points, double radius) {
    final path = Path();
    for (var k = 0; k < points.length; k++) {
      final corner = points[k];
      final before = points[(k - 1 + points.length) % points.length] - corner;
      final after = points[(k + 1) % points.length] - corner;
      final start = of(corner + _shortened(before, radius));
      final end = of(corner + _shortened(after, radius));
      final bend = of(corner);
      if (k == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      path.quadraticBezierTo(bend.dx, bend.dy, end.dx, end.dy);
    }
    return path..close();
  }

  /// [edge] no longer than [length], nor than half of itself, so the two
  /// corners it joins never meet.
  static Offset _shortened(Offset edge, double length) =>
      edge.distance == 0 ? edge : edge * min(.5, length / edge.distance);

  double get width => vehicle.length * scale;
}

/// How a vehicle looks this frame: its session's state, whether it has
/// pulled onto the shoulder, how far its wheels have turned, and the
/// answer's flash of its headlamp.
class VehicleLook {
  const VehicleLook({
    required this.state,
    required this.parked,
    required this.clock,
    required this.phase,
    required this.turn,
    required this.flash,
    required this.lead,
    required this.hovered,
    required this.flickerDim,
    this.lamplight = 0,
  });

  final ProgramState state;
  final bool parked;

  /// The picture's clock, in seconds, and where this vehicle's own
  /// shimmer starts.
  final double clock;
  final double phase;

  /// How far its wheels have rolled, in pixels.
  final double turn;

  /// How freshly it flashed its headlamp, from 1 to 0.
  final double flash;

  /// Whether it leads the convoy, its beam reaching on down the road.
  final bool lead;
  final bool hovered;

  /// Whether a failed vehicle's red outline dips this frame.
  final bool flickerDim;

  /// How brightly a street lamp lights it, from 0 to 1.
  final double lamplight;

  bool get driving => state == ProgramState.working && !parked;
}

/// What shadows darken toward, and the paint under any shader.
const roadBlack = Color(0xFF000000);

/// The pane's background, shaded [share] of the way to black.
Color roadShade(LinkPalette palette, double share) =>
    Color.lerp(palette.background, roadBlack, share)!;

/// The pane's background, tinted [share] of the way to its foreground.
Color roadTint(LinkPalette palette, double share) =>
    Color.lerp(palette.background, palette.foreground, share)!;

/// The warm white of a headlamp.
Color lampLight(LinkPalette palette) =>
    Color.lerp(palette.foreground, palette.blocked, .15)!;

/// The warm yellow of a lit room, a sign or a street lamp.
Color warmLight(LinkPalette palette) => Color.lerp(
  Color.lerp(palette.blocked, palette.error, .3)!,
  palette.foreground,
  .42,
)!;

const _beamReach = 5.0;
const _leadBeamReach = 15.0;
const _minBeamReach = 40.0;
const _flashReach = 5.0;
const _beamAlpha = .42;
const _flashAlpha = .25;
const _beamSpread = .17;
const _beamDip = .03;
const _beamPool = .3;
const _bodyCorner = .16;
const _glassCorner = .07;
const _bodyTop = .13;
const _idleBodyDip = .03;
const _bodyBottom = .05;
const _bodyWaist = .5;
const _toneSteps = 9;
const _toneBase = .23;
const _toneStep = .014;
const _leanShare = .22;
const _litBody = .22;
const _rimAlpha = .5;
const _idleRimAlpha = .3;
const _litRim = .45;
const _rimFootAlpha = .06;
const _shadowAlpha = .6;
const _reflectionAlpha = .5;
const _reflectionWidth = .2;
const _minReflection = 2.5;
const _stateGlowAlpha = .3;
const _shimmerBase = .5;
const _shimmerDepth = .22;
const _shimmerSpeed = 3.0;
const _waitBase = .5;
const _waitDepth = .2;
const _waitSpeed = 6.0;
const _doneWindowAlpha = .7;
const _windowFrameShade = .25;
const _darkWindow = .05;
const _deadWindow = .02;
const _blinkOn = .6;
const _lampShare = .09;
const _minLamp = 1.1;
const _tailAlpha = .55;
const _hoverAlpha = .5;
const _errorAlpha = .8;
const _errorDimAlpha = .25;
const _trackSlack = .08;
const _treadPitch = .32;
const _archSlack = .1;
const _rimShare = .64;
const _hubShare = .2;
const _spokes = 3;

/// Paints one vehicle as [look] says, where [at] sets it down.
void paintVehicle(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  _paintBody(canvas, brush, at, look, palette);
  _paintGlass(canvas, brush, at, look, palette);
  paintFeature(canvas, brush, at, look, palette);
  if (at.vehicle.tracked) _paintTrack(canvas, brush, at, look, palette);
  for (final wheel in at.vehicle.wheels) {
    _paintWheel(canvas, brush, at, wheel, look.turn, palette);
  }
  _paintLamps(canvas, brush, at, look, palette);
  _paintOutline(canvas, brush, at, look, palette);
}

/// What a vehicle throws on the road: its shadow, its state's colour
/// spilling from its windows and lamps, and its headlamp's beam. [floor]
/// is the road's near edge.
void paintGround(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  double floor,
  LinkPalette palette,
) {
  final middle = at.at(at.vehicle.length / 2, 0);
  final half = at.width / 2;
  if (stateSpill(look, palette) case final spill?) {
    paintPool(
      canvas,
      brush,
      middle,
      Size(half + at.scale * .9, max(7, at.scale * .6)),
      spill,
      spill.a,
    );
  }
  paintPool(
    canvas,
    brush,
    middle,
    Size(half * 1.12, max(3, at.scale * .22)),
    roadBlack,
    _shadowAlpha,
    core: .7,
  );
  if (!look.driving) return;
  _paintBeam(canvas, brush, at, look, palette);
  _paintReflections(canvas, brush, at, floor, palette);
}

/// The headlamp and the tail lamp shining back off the wet road.
void _paintReflections(
  Canvas canvas,
  Paint brush,
  Placement at,
  double floor,
  LinkPalette palette,
) {
  final width = max(_minReflection, at.scale * _reflectionWidth);
  for (final (lamp, color) in [
    (at.vehicle.head, lampLight(palette)),
    (at.vehicle.tail, palette.error),
  ]) {
    paintStreak(
      canvas,
      brush,
      at.of(lamp).dx,
      at.base,
      floor,
      width,
      color,
      _reflectionAlpha,
    );
  }
}

/// The light a vehicle's state spills on the road, or null for none.
Color? stateSpill(VehicleLook look, LinkPalette palette) =>
    switch (look.state) {
      ProgramState.working => palette.working.withValues(
        alpha: _stateGlowAlpha * .7,
      ),
      ProgramState.blocked => palette.blocked.withValues(
        alpha: _hazardOn(look) ? _stateGlowAlpha * 1.3 : _stateGlowAlpha * .3,
      ),
      ProgramState.error => palette.error.withValues(
        alpha: look.flickerDim ? _stateGlowAlpha * .4 : _stateGlowAlpha,
      ),
      ProgramState.done => warmLight(
        palette,
      ).withValues(alpha: _stateGlowAlpha * .6),
      ProgramState.idle => null,
    };

/// The headlamp's light through the air, and the pool it makes on the road
/// ahead.
void _paintBeam(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final lamp = at.of(at.vehicle.head);
  final metres =
      (look.lead ? _leadBeamReach : _beamReach) + look.flash * _flashReach;
  final reach = max(_minBeamReach, metres * at.scale);
  final light = lampLight(palette);
  paintCone(
    canvas,
    brush,
    lamp,
    lamp + Offset(reach, reach * (_beamDip - _beamSpread)),
    lamp + Offset(reach, reach * (_beamDip + _beamSpread)),
    light,
    _beamAlpha + look.flash * _flashAlpha,
  );
  paintPool(
    canvas,
    brush,
    Offset(lamp.dx + reach * .42, at.base),
    Size(reach * .5, max(5, at.scale * .42)),
    light,
    _beamPool + look.flash * _flashAlpha,
  );
}

/// Each kind of vehicle wears its own shade of grey, so neighbours part —
/// the same shade every run, as its name decides it.
double _tone(Vehicle vehicle) =>
    _toneBase +
    (vehicle.name.codeUnits.fold(0, (a, b) => a + b) % _toneSteps) * _toneStep;

/// Whether a kind of vehicle's grey leans cool rather than warm.
bool _leansCool(Vehicle vehicle) => vehicle.name.length.isEven;

void _paintBody(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final top = Offset(0, at.at(0, at.vehicle.height).dy);
  final foot = Offset(0, at.base);
  final body = ui.Gradient.linear(
    top,
    foot,
    _bodyShades(at.vehicle, look, palette),
    const [0, _bodyWaist, 1],
  );
  final rim = ui.Gradient.linear(top, foot, _rimShades(look, palette));
  for (final part in at.vehicle.body) {
    final outline = at.rounded(part, _bodyCorner);
    canvas
      ..drawPath(outline, _fill(brush, roadBlack)..shader = body)
      ..drawPath(outline, _stroke(brush, roadBlack)..shader = rim);
  }
  brush.shader = null;
  body.dispose();
  rim.dispose();
}

/// A body's paint at its roof, its waist and its sill, warmed from above
/// by the street lamp it stands under.
List<Color> _bodyShades(
  Vehicle vehicle,
  VehicleLook look,
  LinkPalette palette,
) {
  final tone =
      _tone(vehicle) - (look.state == ProgramState.idle ? _idleBodyDip : 0);
  final warm = warmLight(palette);
  final paintwork = Color.lerp(
    palette.foreground,
    _leansCool(vehicle) ? palette.working : warm,
    _leanShare,
  )!;
  Color shade(double share, double glow) => Color.lerp(
    Color.lerp(palette.background, paintwork, share),
    warm,
    glow * look.lamplight,
  )!;
  return [
    shade(tone + _bodyTop, _litBody),
    shade(tone, _litBody / 2),
    shade(_bodyBottom, 0),
  ];
}

/// The light caught along a body's edge, fading from its roof to its sill.
List<Color> _rimShades(VehicleLook look, LinkPalette palette) {
  final edge = Color.lerp(
    palette.foreground,
    warmLight(palette),
    look.lamplight,
  )!;
  final alpha = look.state == ProgramState.idle ? _idleRimAlpha : _rimAlpha;
  return [
    edge.withValues(alpha: alpha + _litRim * look.lamplight),
    edge.withValues(alpha: _rimFootAlpha),
  ];
}

/// The colour a vehicle's [k]th window is lit, or null when it is dark.
Color? windowLight(VehicleLook look, int k, LinkPalette palette) =>
    switch (look.state) {
      ProgramState.working => palette.working.withValues(
        alpha:
            _shimmerBase +
            _shimmerDepth * sin(look.clock * _shimmerSpeed + k + look.phase),
      ),
      ProgramState.blocked => palette.blocked.withValues(
        alpha: _waitBase + _waitDepth * sin(look.clock * _waitSpeed),
      ),
      ProgramState.done => warmLight(
        palette,
      ).withValues(alpha: _doneWindowAlpha),
      ProgramState.idle || ProgramState.error => null,
    };

void _paintGlass(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  for (final (k, pane) in at.vehicle.glass.indexed) {
    final path = at.rounded(pane, _glassCorner);
    canvas.drawPath(path, _fill(brush, roadShade(palette, _windowFrameShade)));
    final light = windowLight(look, k, palette);
    canvas.drawPath(
      path,
      _fill(
        brush,
        light ??
            palette.foreground.withValues(
              alpha: look.state == ProgramState.error
                  ? _deadWindow
                  : _darkWindow,
            ),
      ),
    );
  }
}

/// A tank's track, its treads creeping round as it rolls.
void _paintTrack(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final wheels = at.vehicle.wheels;
  final radius = wheels.map((w) => w.radius).reduce(max) + _trackSlack;
  final first = at.at(wheels.first.x, radius);
  final last = at.at(wheels.last.x, radius);
  final r = radius * at.scale;
  final band = Rect.fromLTRB(
    first.dx - r,
    first.dy - r,
    last.dx + r,
    first.dy + r,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(band, Radius.circular(r)),
    _fill(brush, roadShade(palette, .15)),
  );
  final pitch = _treadPitch * at.scale;
  final tread = _fill(brush, roadTint(palette, .1));
  for (var x = band.left + look.turn % pitch; x < band.right; x += pitch) {
    canvas
      ..drawRect(Rect.fromLTWH(x, band.top, 1, 1.2), tread)
      ..drawRect(Rect.fromLTWH(x, band.bottom - 1.2, 1, 1.2), tread);
  }
}

/// A wheel in its dark arch: the tyre, the rim, and spokes turned by how
/// far it has rolled.
void _paintWheel(
  Canvas canvas,
  Paint brush,
  Placement at,
  Wheel wheel,
  double turn,
  LinkPalette palette,
) {
  final hub = at.at(wheel.x, wheel.radius);
  final r = wheel.radius * at.scale;
  final rim = r * _rimShare;
  if (!at.vehicle.tracked && !at.vehicle.openSided) {
    final arch = Rect.fromCircle(
      center: hub,
      radius: r + _archSlack * at.scale,
    );
    canvas.drawArc(arch, pi, pi, true, _fill(brush, roadShade(palette, .55)));
  }
  canvas
    ..drawCircle(hub, r, _fill(brush, roadShade(palette, .45)))
    ..drawCircle(hub, r, _stroke(brush, roadTint(palette, .16), width: .7))
    ..drawCircle(hub, rim, _fill(brush, roadTint(palette, .34)));
  _paintSpokes(canvas, brush, hub, rim, turn / max(r, 1), palette);
  canvas.drawCircle(
    hub,
    max(.8, r * _hubShare),
    _fill(brush, roadTint(palette, .6)),
  );
}

/// The gaps between a wheel's spokes, turned to [angle].
void _paintSpokes(
  Canvas canvas,
  Paint brush,
  Offset hub,
  double rim,
  double angle,
  LinkPalette palette,
) {
  final gap = _stroke(brush, roadShade(palette, .3), width: max(.8, rim * .22));
  for (var k = 0; k < _spokes; k++) {
    final spoke = Offset.fromDirection(angle + k * pi / _spokes, rim * .86);
    canvas.drawLine(hub - spoke, hub + spoke, gap);
  }
}

void _paintLamps(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final head = at.of(at.vehicle.head);
  final tail = at.of(at.vehicle.tail);
  final r = max(_minLamp, _lampShare * at.scale);
  switch (look.state) {
    case ProgramState.working when look.driving:
      _paintRunningLamps(canvas, brush, head, tail, r, look.flash, palette);
    case ProgramState.blocked:
      _paintHazards(canvas, brush, [head, tail], r, look, palette);
    case ProgramState.done:
      paintGlow(canvas, brush, head, 1.5, palette.done, strength: .5);
      canvas.drawCircle(head, r * .8, _fill(brush, palette.done));
    case _:
      canvas.drawCircle(head, r * .8, _fill(brush, roadTint(palette, .25)));
  }
}

/// Headlamp lit and tail lamp glowing red, as a car under way.
void _paintRunningLamps(
  Canvas canvas,
  Paint brush,
  Offset head,
  Offset tail,
  double r,
  double flash,
  LinkPalette palette,
) {
  paintGlow(
    canvas,
    brush,
    head,
    2 + flash * 3,
    lampLight(palette),
    strength: .6,
  );
  canvas
    ..drawCircle(head, r, _fill(brush, lampLight(palette)))
    ..drawRect(
      Rect.fromLTWH(tail.dx - 1, tail.dy - r, 1.6, 2 * r),
      _fill(brush, palette.error.withValues(alpha: _tailAlpha)),
    );
}

/// Whether a waiting vehicle's hazard lamps are lit this frame.
bool _hazardOn(VehicleLook look) => look.clock % 1 < _blinkOn;

/// Both hazard lamps blinking together, as a car pulled over and waiting.
void _paintHazards(
  Canvas canvas,
  Paint brush,
  List<Offset> lamps,
  double r,
  VehicleLook look,
  LinkPalette palette,
) {
  final on = _hazardOn(look);
  for (final lamp in lamps) {
    if (on) paintGlow(canvas, brush, lamp, 2.2, palette.blocked, strength: .55);
    canvas.drawCircle(
      lamp,
      r,
      _fill(
        brush,
        on ? palette.blocked : palette.blocked.withValues(alpha: .3),
      ),
    );
  }
}

/// The hover ring, or a failed vehicle's flickering red edge.
void _paintOutline(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final Color? edge;
  if (look.state == ProgramState.error) {
    edge = palette.error.withValues(
      alpha: look.flickerDim ? _errorDimAlpha : _errorAlpha,
    );
  } else if (look.hovered) {
    edge = palette.foreground.withValues(alpha: _hoverAlpha);
  } else {
    return;
  }
  for (final part in at.vehicle.body) {
    final outline = at.rounded(part, _bodyCorner);
    canvas
      ..drawPath(
        outline,
        _stroke(brush, edge.withValues(alpha: edge.a * .25), width: 4),
      )
      ..drawPath(outline, _stroke(brush, edge, width: 1.2));
  }
}

Paint _fill(Paint brush, Color color) => brush
  ..color = color
  ..style = PaintingStyle.fill
  ..strokeWidth = 1
  ..strokeCap = StrokeCap.butt
  ..shader = null
  ..maskFilter = null;

Paint _stroke(Paint brush, Color color, {double width = 1}) =>
    _fill(brush, color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;

/// [brush] made ready to fill with [color].
Paint roadFill(Paint brush, Color color) => _fill(brush, color);

/// [brush] made ready to draw lines [width] wide in [color], their ends
/// rounded when [round].
Paint roadStroke(
  Paint brush,
  Color color, {
  double width = 1,
  bool round = false,
}) =>
    _stroke(brush, color, width: width)
      ..strokeCap = round ? StrokeCap.round : StrokeCap.butt;
