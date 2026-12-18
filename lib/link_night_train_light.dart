import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// The colour a shader is painted through; the shader decides the rest.
const _black = Color(0xFF000000);

/// How far out a pool keeps its full strength before it starts to fade,
/// and how much of it is left halfway through the fade.
const _poolHalfway = .35;

/// How soft a beam's edges are, in pixels of blur.
const _beamSoftness = 6.0;

/// A soft ellipse of [color] around [at], [reach] wide and tall from its
/// middle, [alpha] strong as far as [core] of the way out and then fading.
///
/// Drawn with [brush], whose shader is cleared again afterwards.
void paintTrainPool(
  Canvas canvas,
  Paint brush,
  Offset at,
  Size reach,
  Color color,
  double alpha, {
  double core = 0,
}) {
  if (reach.width <= 0 || reach.height <= 0 || alpha <= 0) return;
  final light = ui.Gradient.radial(
    Offset.zero,
    1,
    [
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha * _poolHalfway),
      color.withValues(alpha: 0),
    ],
    [0, core, core + (1 - core) * .5, 1],
  );
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(reach.width, reach.height)
    ..drawCircle(Offset.zero, 1, _plain(brush)..shader = light)
    ..restore();
  brush.shader = null;
  light.dispose();
}

/// A beam thrown forward from [lamp] for [reach] pixels, spreading to
/// [above] over the lamp and [below] beneath it at its far end: [alpha]
/// strong at the lamp, gone at the far end, its edges blurred soft.
void paintTrainBeam(
  Canvas canvas,
  Paint brush,
  Offset lamp,
  double reach,
  double above,
  double below,
  Color color,
  double alpha,
) {
  final light = ui.Gradient.linear(
    lamp,
    lamp + Offset(reach, 0),
    [
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha * _poolHalfway),
      color.withValues(alpha: 0),
    ],
    const [0, .45, 1],
  );
  canvas.drawPath(
    Path()
      ..moveTo(lamp.dx, lamp.dy - 1.5)
      ..lineTo(lamp.dx + reach, lamp.dy - above)
      ..lineTo(lamp.dx + reach, lamp.dy + below)
      ..lineTo(lamp.dx, lamp.dy + 1.5)
      ..close(),
    _plain(brush)
      ..shader = light
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _beamSoftness),
  );
  brush
    ..shader = null
    ..maskFilter = null;
  light.dispose();
}

Paint _plain(Paint brush) => brush
  ..color = _black
  ..style = PaintingStyle.fill
  ..strokeWidth = 1
  ..shader = null
  ..maskFilter = null;
