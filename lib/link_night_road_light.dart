import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'link_night_road_vehicle.dart';

/// How far down a streak it is brightest.
const _streakMiddle = .35;

const _coneRows = 7;
const _coneColumns = 11;

/// The triangles of a cone's grid, two to each of its cells.
final _coneMesh = Uint16List.fromList([
  for (var row = 0; row < _coneRows - 1; row++)
    for (var column = 0; column < _coneColumns - 1; column++)
      for (final (down, over) in const [
        (0, 0),
        (0, 1),
        (1, 0),
        (0, 1),
        (1, 1),
        (1, 0),
      ])
        (row + down) * _coneColumns + column + over,
]);

/// A soft ellipse of [color] around [at], [reach] wide and tall from its
/// middle, [alpha] strong as far as [core] of the way out and then fading.
void paintPool(
  Canvas canvas,
  Paint brush,
  Offset at,
  Size reach,
  Color color,
  double alpha, {
  double core = 0,
}) {
  if (reach.width <= 0 || reach.height <= 0) return;
  final light = ui.Gradient.radial(
    Offset.zero,
    1,
    [
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha * .35),
      color.withValues(alpha: 0),
    ],
    [0, core, core + (1 - core) * .5, 1],
  );
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(reach.width, reach.height)
    ..drawCircle(Offset.zero, 1, roadFill(brush, roadBlack)..shader = light)
    ..restore();
  brush.shader = null;
  light.dispose();
}

/// A light's reflection in the wet road: a soft streak [width] wide at
/// [x], from [top] down to [bottom].
void paintStreak(
  Canvas canvas,
  Paint brush,
  double x,
  double top,
  double bottom,
  double width,
  Color color,
  double alpha,
) {
  final deep = bottom - top;
  paintPool(
    canvas,
    brush,
    Offset(x, top + deep * _streakMiddle),
    Size(width, deep * (1 - _streakMiddle)),
    color,
    alpha,
  );
}

/// Light thrown from [lamp] between [from] and [to]: [alpha] strong at the
/// lamp and along its middle, gone at its far end and at both its sides.
void paintCone(
  Canvas canvas,
  Paint brush,
  Offset lamp,
  Offset from,
  Offset to,
  Color color,
  double alpha,
) {
  final points = Float32List(_coneRows * _coneColumns * 2);
  final colors = Int32List(_coneRows * _coneColumns);
  for (var row = 0; row < _coneRows; row++) {
    final along = row / (_coneRows - 1);
    final fade = (1 - along) * (1 - along);
    for (var column = 0; column < _coneColumns; column++) {
      final across = column / (_coneColumns - 1);
      final k = row * _coneColumns + column;
      final at = Offset.lerp(lamp, Offset.lerp(from, to, across), along)!;
      points[k * 2] = at.dx;
      points[k * 2 + 1] = at.dy;
      final middle = sin(across * pi);
      colors[k] = color
          .withValues(alpha: (alpha * fade * middle * middle).clamp(0, 1))
          .toARGB32();
    }
  }
  final mesh = ui.Vertices.raw(
    ui.VertexMode.triangles,
    points,
    colors: colors,
    indices: _coneMesh,
  );
  canvas.drawVertices(mesh, BlendMode.dst, roadFill(brush, roadBlack));
  mesh.dispose();
}
