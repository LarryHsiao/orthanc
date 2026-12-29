import 'dart:math';
import 'dart:ui';

import 'link_cat_art.dart';

/// The room the cat lives in, for a pane of one [size]: a bar along the top
/// for the names and their lines, and below it a floor seen from above at a
/// slant.
///
/// A place on the floor is kept as a spot — how far across and how far down
/// the floor it is, each from 0 to 1 — so a resized pane moves it along.
class CatRoom {
  CatRoom(this.size) : scale = _scaleFor(size.height);

  final Size size;

  /// How many logical pixels each pixel of the cat covers.
  final double scale;

  static const barHeight = 30.0;

  /// Room left at either end of the bar.
  static const barInset = 12.0;

  /// A step towards the viewer covers this much of what one sideways does.
  static const lean = .5;

  /// Where the cat sleeps.
  static const rug = Offset(.7, .5);

  /// Below the nearest place anything stands.
  static const _front = 8.0;

  /// What falls keeps this far from the sides, in a pane wide enough.
  static const _side = 64.0;

  /// The plant and the lamp keep this much of either side.
  static const _furniture = 28.0;

  static const _fullScale = 3.0;

  /// The least floor, front to back, the cat needs.
  static const _leastWalk = 16.0;

  /// The largest scale, up to the full one, at which the cat has its ears
  /// below the bar and floor left to walk on.
  static double _scaleFor(double height) {
    var scale = _fullScale;
    while (scale > 1 && _backFor(scale) > height - _front - _leastWalk) {
      scale--;
    }
    return scale;
  }

  static double _backFor(double scale) => barHeight + CatArt.height * scale;

  double get nearest => max(size.height - _front, barHeight);

  /// The far end of the floor: a cat standing there just clears the bar.
  double get farthest => min(_backFor(scale), nearest);

  double get _inset => min(_side, size.width / 4);
  double get _across => max(size.width - 2 * _inset, 1);

  Offset at(Offset spot) => Offset(
    _inset + spot.dx * _across,
    farthest + spot.dy * (nearest - farthest),
  );

  Offset spotAt(Offset point) {
    final depth = nearest - farthest;
    return Offset(
      (point.dx - _inset) / _across,
      depth == 0 ? 0 : ((point.dy - farthest) / depth).clamp(0, 1),
    );
  }

  /// [x] moved in from the sides as far as the cat needs, clear of the
  /// furniture; the middle where the pane is too narrow for that.
  double clear(double x) {
    final half = CatArt.width / 2 * scale + _furniture;
    if (half * 2 >= size.width) return size.width / 2;
    return x.clamp(half, size.width - half);
  }

  /// How far [a] is from [b] over the floor, rather than over the screen.
  static double apart(Offset a, Offset b) =>
      Offset(a.dx - b.dx, (a.dy - b.dy) / lean).distance;
}
