import 'dart:math';

import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'program_status.dart';

/// Rows stacked down a display, one per linked session: each an even share
/// of the height, but no taller than [maxHeight], so a lone session is not
/// one giant row.
class LinkRows {
  LinkRows(double height, this.count)
    : height = count == 0
          ? 0
          : min(max((height - 2 * inset) / count, 0), maxHeight);

  /// The margin above the first row and below the last.
  static const inset = 4.0;
  static const maxHeight = 56.0;

  final int count;
  final double height;

  double topOf(int index) => inset + height * index;

  double centerOf(int index) => topOf(index) + height / 2;

  /// The row under [y], or null between the rows and the edges.
  int? indexAt(double y) {
    if (height <= 0) return null;
    final index = ((y - inset) / height).floor();
    return index >= 0 && index < count ? index : null;
  }
}

/// A session's name, laid out once and kept between frames — laid out
/// again only when the name, the style or the width changes.
class LinkLabel {
  TextPainter? _painter;
  (String, TextStyle, double)? _laidOutFor;

  /// [name] in [style], ellipsized to [maxWidth].
  TextPainter of(String name, TextStyle style, double maxWidth) {
    final key = (name, style, maxWidth);
    if (_painter case final kept? when _laidOutFor == key) return kept;
    _painter?.dispose();
    _laidOutFor = key;
    return _painter = TextPainter(
      text: TextSpan(text: name, style: style),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
  }

  void dispose() {
    _painter?.dispose();
    _painter = null;
    _laidOutFor = null;
  }
}

/// A soft light at [at]: white at its heart, [color] around it, fading out
/// by three times [radius]. [strength] dims the whole light, from 0 to 1.
///
/// Drawn with [brush], whose shader is cleared again afterwards.
void paintGlow(
  Canvas canvas,
  Paint brush,
  Offset at,
  double radius,
  Color color, {
  double strength = 1,
}) {
  final reach = radius * _glowReach;
  final light = ui.Gradient.radial(
    at,
    reach,
    [
      const Color(0xFFFFFFFF).withValues(alpha: _glowHeartAlpha * strength),
      color.withValues(alpha: _glowBodyAlpha * strength),
      color.withValues(alpha: 0),
    ],
    const [0, _glowBodyStop, 1],
  );
  canvas.drawCircle(
    at,
    reach,
    brush
      ..color = color
      ..style = PaintingStyle.fill
      ..maskFilter = null
      ..shader = light,
  );
  brush.shader = null;
  light.dispose();
}

/// A glow's light reaches three times its radius.
const _glowReach = 3.0;

/// A glow is white at its heart, its colour by [_glowBodyStop] of the way
/// out, and gone at the edge.
const _glowHeartAlpha = .9;
const _glowBodyAlpha = .8;
const _glowBodyStop = .3;

/// How a session's name reads under its picture: bold in the blocked
/// colour while it waits on its reader, in the error colour once it has
/// failed, plain otherwise.
TextStyle linkNameStyle(
  ProgramState state,
  LinkPalette palette, {
  required double fontSize,
}) => TextStyle(
  fontSize: fontSize,
  fontWeight: state == ProgramState.blocked ? FontWeight.w700 : FontWeight.w400,
  color: switch (state) {
    ProgramState.blocked => palette.blocked,
    ProgramState.error => palette.error,
    _ => palette.foreground.withValues(alpha: _plainNameAlpha),
  },
);

/// A plain name is drawn a little softer than the text around the pane.
const _plainNameAlpha = .8;
