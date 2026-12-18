import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_night_road_features.dart';
import 'link_night_road_fleet.dart';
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

  bool get driving => state == ProgramState.working && !parked;
}

const _black = Color(0xFF000000);

/// The pane's background, shaded [share] of the way to black.
Color roadShade(LinkPalette palette, double share) =>
    Color.lerp(palette.background, _black, share)!;

/// The pane's background, tinted [share] of the way to its foreground.
Color roadTint(LinkPalette palette, double share) =>
    Color.lerp(palette.background, palette.foreground, share)!;

/// The warm white of a headlamp.
Color lampLight(LinkPalette palette) =>
    Color.lerp(palette.foreground, palette.blocked, .15)!;

/// The warm yellow of a lit room, a sign or a street lamp.
Color warmLight(LinkPalette palette) =>
    Color.lerp(palette.blocked, palette.foreground, .45)!;

const _beamReach = 40.0;
const _leadBeamReach = 140.0;
const _flashReach = 60.0;
const _beamAlpha = .26;
const _flashAlpha = .4;
const _beamSpread = .12;
const _bodyTop = .04;
const _idleBodyDip = .03;
const _bodyBottom = .06;
const _toneSteps = 9;
const _toneBase = .11;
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
const _spokeShare = .8;
const _hubShare = .4;

/// Paints one vehicle as [look] says, where [at] sets it down.
void paintVehicle(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  if (look.driving) _paintBeam(canvas, brush, at, look, palette);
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

void _paintBeam(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final lamp = at.of(at.vehicle.head);
  final reach =
      (look.lead ? _leadBeamReach : _beamReach) + look.flash * _flashReach;
  final light = lampLight(palette);
  final shader = ui.Gradient.linear(lamp, lamp + Offset(reach, 0), [
    light.withValues(alpha: _beamAlpha + look.flash * _flashAlpha),
    light.withValues(alpha: 0),
  ]);
  canvas.drawPath(
    _beamCone(lamp, reach, at.base),
    _fill(brush, _black)..shader = shader,
  );
  brush.shader = null;
  shader.dispose();
}

Path _beamCone(Offset lamp, double reach, double base) => Path()
  ..moveTo(lamp.dx, lamp.dy - 1.5)
  ..lineTo(lamp.dx + reach, lamp.dy - reach * _beamSpread)
  ..lineTo(lamp.dx + reach, base + 5)
  ..lineTo(lamp.dx, lamp.dy + 2)
  ..close();

/// Each kind of vehicle wears its own shade of grey, so neighbours part —
/// the same shade every run, as its name decides it.
double _tone(Vehicle vehicle) =>
    _toneBase +
    (vehicle.name.codeUnits.fold(0, (a, b) => a + b) % _toneSteps) / 100;

void _paintBody(
  Canvas canvas,
  Paint brush,
  Placement at,
  VehicleLook look,
  LinkPalette palette,
) {
  final tone = _tone(at.vehicle);
  final top = at.at(0, at.vehicle.height).dy;
  final shader = ui.Gradient.linear(Offset(0, top), Offset(0, at.base), [
    roadTint(
      palette,
      tone + (look.state == ProgramState.idle ? -_idleBodyDip : _bodyTop),
    ),
    roadTint(palette, _bodyBottom),
  ]);
  for (final part in at.vehicle.body) {
    canvas.drawPath(at.outline(part), _fill(brush, _black)..shader = shader);
  }
  brush.shader = null;
  shader.dispose();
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
    final path = at.outline(pane);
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

/// A wheel and its hub, a spoke turned by how far it has rolled.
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
  final angle = turn / max(r, 1);
  final spoke = Offset(cos(angle), sin(angle)) * r * _spokeShare;
  canvas
    ..drawCircle(hub, r + .6, _fill(brush, roadShade(palette, .2)))
    ..drawCircle(hub, r, _fill(brush, roadTint(palette, .14)))
    ..drawCircle(hub, r * _hubShare, _fill(brush, roadTint(palette, .35)))
    ..drawLine(
      hub - spoke,
      hub + spoke,
      _stroke(brush, roadShade(palette, .2), width: .8),
    );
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
      _paintHazards(canvas, brush, [head, tail], r, look.clock, palette);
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

/// Both hazard lamps blinking together, as a car pulled over and waiting.
void _paintHazards(
  Canvas canvas,
  Paint brush,
  List<Offset> lamps,
  double r,
  double clock,
  LinkPalette palette,
) {
  final on = clock % 1 < _blinkOn;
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
    canvas.drawPath(at.outline(part), _stroke(brush, edge));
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
