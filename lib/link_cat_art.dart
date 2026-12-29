import 'dart:math';
import 'dart:ui';

import 'link_cat_coat.dart';
import 'link_cat_pixels.dart';

/// What the cat is doing, as it is drawn.
enum CatPose {
  walk,
  run,
  eat,
  sit,
  sleep,
  crouch,
  leap,
  bat,
  meow,
  scared;

  /// Whether the cat is going somewhere, and so is drawn from the side it
  /// shows on the way.
  bool get moves => this == walk || this == run || this == leap;

  /// Whether the cat is sitting, whatever else it does.
  bool get sits => this == sit || this == bat || this == meow;
}

/// Which side of the cat shows as it goes across, down or up the floor.
enum CatView { side, front, back }

/// How the cat looks at things; it opens its eyes wide at what it hunts,
/// plays with or fears.
enum _Eyes { open, shut, wide }

/// An oval of the cat's body: its middle, and how far it reaches sideways
/// and up and down.
typedef _Ball = ({double x, double y, double rx, double ry});

/// Where a foot is on one beat of a gait: ahead of its hip, and off the
/// floor.
typedef _Step = (int reach, int lift);

/// How the body lies in one [CatView], and where its legs hang.
typedef _Build = ({
  _Ball hip,
  _Ball middle,
  _Ball chest,
  _Ball neck,
  Point<int> head,
  List<Point<double>> tail,
  Point<int> hind,
  Point<int> fore,
  int apart,
  double rise,
});

/// The pixel cat: drawn on a small grid, a few rounded shapes at a time,
/// then lit, striped and outlined.
///
/// Fur comes lit, plain, shaded and in full shade — `h b d D`; a calico's
/// orange patches are `H c C` and its dark ones `K k J`. `O` is the
/// outline, `s` a stripe, `w v` white and its shade, `p` pink, `e E g` an
/// eye, its pupil and its glint, `n` the line of the nose and of a shut eye,
/// `m` an open mouth.
class CatArt {
  CatArt._(this._coat, this._view);

  static const width = 34;
  static const height = 25;

  /// Every pose comes round in this many beats.
  static const beats = 8;

  /// The cat of [coat] in [pose] on [beat], facing right.
  static PixelArt of(CatPose pose, int beat, CatView view, CatCoat coat) {
    final art = CatArt._(coat, view);
    switch (pose) {
      case CatPose.walk:
        art._walk(beat);
      case CatPose.run:
        art._run(beat);
      case CatPose.eat:
        art._eat(beat);
      case CatPose.sit:
        art._sit(beat);
      case CatPose.sleep:
        art._sleep(beat);
      case CatPose.crouch:
        art._crouch(beat);
      case CatPose.leap:
        art._leap();
      case CatPose.bat:
        art._bat(beat);
      case CatPose.meow:
        art._meow(beat);
      case CatPose.scared:
        art._scared(beat);
    }
    art._outline();
    return PixelArt([for (final row in art._grid) row.join()], _inks[coat]!);
  }

  final CatCoat _coat;
  final CatView _view;
  final _grid = [for (var y = 0; y < height; y++) List.filled(width, _clear)];

  bool get _patched => _coat == CatCoat.calico;

  static const _clear = '.';

  /// The row the feet stand on.
  static const _floor = 22;

  // ---------------------------------------------------------------- poses

  /// One row for each beat: a planted foot slides back as far as the cat
  /// goes forward, so it stays where it stands — one cell a beat walking,
  /// three running. See [cellsABeat].
  static const _stride = <_Step>[
    (2, 0),
    (1, 0),
    (0, 0),
    (-1, 0),
    (-2, 0),
    (-2, 1),
    (0, 2),
    (2, 1),
  ];
  static const _bound = <_Step>[
    (4, 0),
    (1, 0),
    (-2, 0),
    (-4, 2),
    (-3, 4),
    (0, 5),
    (2, 4),
    (3, 2),
  ];

  /// How much floor the cat covers in one beat of [pose], in its own
  /// pixels; null for a pose that stays where it is.
  static double? cellsABeat(CatPose pose) => switch (pose) {
    CatPose.walk => 1,
    CatPose.run => 3,
    _ => null,
  };

  static const _builds = <CatView, _Build>{
    CatView.side: (
      hip: (x: 9.5, y: 14.2, rx: 4.6, ry: 4.7),
      middle: (x: 14.5, y: 14, rx: 5, ry: 3.8),
      chest: (x: 19.5, y: 14, rx: 4.4, ry: 4.6),
      neck: (x: 22, y: 11.5, rx: 3.4, ry: 3.4),
      head: Point(20, 2),
      tail: [Point(6, 12), Point(1, 11), Point(3, 3)],
      hind: Point(8, 22),
      fore: Point(19, 22),
      apart: 3,
      rise: 0,
    ),
    CatView.front: (
      hip: (x: 11, y: 12.3, rx: 4.4, ry: 4.6),
      middle: (x: 14, y: 13.6, rx: 4.4, ry: 4.4),
      chest: (x: 17.5, y: 15, rx: 4.8, ry: 5),
      neck: (x: 19, y: 12, rx: 3.6, ry: 3.6),
      head: Point(15, 4),
      tail: [Point(8, 9), Point(3, 9), Point(5, 2)],
      hind: Point(9, 19),
      fore: Point(16, 21),
      apart: 4,
      rise: .5,
    ),
    CatView.back: (
      hip: (x: 12.5, y: 15.2, rx: 5.2, ry: 5.3),
      middle: (x: 15, y: 13.6, rx: 4.6, ry: 4.6),
      chest: (x: 18.5, y: 12, rx: 4.6, ry: 4.8),
      neck: (x: 20, y: 9.5, rx: 3.6, ry: 3.4),
      head: Point(16, 1),
      tail: [Point(10, 11), Point(4, 11), Point(6, 3)],
      hind: Point(10, 21),
      fore: Point(17, 19),
      apart: 4,
      rise: -.5,
    ),
  };

  void _walk(int beat) {
    const sway = [0, 1, 1, 1, 0, -1, -1, -1];
    final head = _moving(beat, _stride, (
      nearHind: 0,
      farHind: 4,
      nearFore: 6,
      farFore: 2,
    ), sway: sway[beat]);
    _head(head.x, head.y + (beat % 4 > 1 ? 1 : 0));
  }

  void _run(int beat) {
    const stretch = [0, 1, 1, 1, 0, -1, -1, 0];
    const dip = [-1, 0, 1, 1, 1, 0, -1, -1];
    final head = _moving(
      beat,
      _bound,
      (nearHind: 0, farHind: 1, nearFore: 5, farFore: 6),
      stretch: stretch[beat],
      dip: dip[beat],
    );
    _head(head.x, head.y + 1);
  }

  void _eat(int beat) {
    const hip = (x: 9.5, y: 14.2, rx: 4.6, ry: 4.7);
    const chest = (x: 19.0, y: 15.0, rx: 4.4, ry: 4.6);
    _tail([const Point(6, 12), const Point(1, 11), Point(beat < 4 ? 3 : 4, 4)]);
    _leg(const Point(11, 16), const Point(11, 21), far: true);
    _leg(const Point(22, 16), const Point(22, 21), far: true);
    final top = _body([
      hip,
      (x: 14.5, y: 14.4, rx: 5, ry: 3.8),
      chest,
      (x: 22, y: 16.5, rx: 3.4, ry: 3.4),
    ]);
    _coatOver(top, hip, chest);
    _thigh(hip);
    _leg(const Point(8, 16), const Point(8, 22));
    _leg(const Point(18, 16), const Point(18, 22));
    _head(20, 12 + (beat % 4 > 1 ? 1 : 0), eyes: _Eyes.shut);
  }

  void _sit(int beat) {
    _sitting(flick: beat > 2 && beat < 6);
    _head(10, 2, eyes: beat == beats - 1 ? _Eyes.shut : _Eyes.open);
  }

  /// Sitting, a paw going out at what is before it and down again.
  void _bat(int beat) {
    const paws = [
      Point(21.0, 12.0),
      Point(23.0, 13.0),
      Point(23.0, 17.0),
      Point(21.0, 16.0),
    ];
    _sitting(flick: beat < beats ~/ 2);
    _head(10, 2, eyes: _Eyes.wide);
    _limb(const Point(17, 15), paws[beat % paws.length], far: false);
  }

  /// Sitting, crying out for half of the beats.
  void _meow(int beat) {
    final cries = beat < beats ~/ 2;
    _sitting(flick: cries);
    _head(10, cries ? 1 : 2, mouth: cries);
  }

  /// Bristling, its back arched and its tail up, all of it shaking.
  void _scared(int beat) {
    final shake = beat % 2;
    const hip = (x: 9.5, y: 12.4, rx: 4.0, ry: 4.4);
    const chest = (x: 19.5, y: 12.4, rx: 4.0, ry: 4.4);
    _tail(
      [const Point(5, 10), Point(1.0 + shake, 9), Point(2.0 + shake, 1)],
      ringed: false,
      thick: 4,
    );
    _leg(const Point(11, 13), const Point(12, 21), far: true);
    _leg(const Point(21, 13), const Point(20, 21), far: true);
    final top = _body([hip, (x: 14.5, y: 9.6, rx: 5, ry: 3.8), chest]);
    _coatOver(top, hip, chest);
    _thigh(hip);
    _bristles(top, shake);
    _leg(const Point(8, 13), const Point(7, 22));
    _leg(const Point(18, 13), const Point(17, 22));
    _head(20, 6, eyes: _Eyes.wide, mouth: true);
  }

  /// The hair on end along the back, whose rows are [top], and the tail.
  void _bristles(Map<int, int> top, int shake) {
    for (var x = 7 + shake; x < 21; x += 2) {
      if (top[x] case final back?) _fill(x, back - 1, 1, 1, 's');
    }
    for (var y = 3 + shake; y < 10; y += 2) {
      _fill(1 + shake, y, 6, 1, 's');
    }
  }

  /// All of a sitting cat but its head; a [flick] lifts the tip of its tail.
  void _sitting({required bool flick}) {
    _tail([const Point(8, 20), const Point(1, 24), Point(2, flick ? 15 : 17)]);
    final top = _body([
      (x: 11, y: 18, rx: 5.2, ry: 5.2),
      (x: 13, y: 14.5, rx: 4.6, ry: 5),
      (x: 14.5, y: 17, rx: 4.2, ry: 6),
    ]);
    _tabby(top, [7, 10]);
    _patch(_orange, [
      (x: 8.5, y: 16, rx: 2.6, ry: 3),
      (x: 11, y: 14.5, rx: 2.2, ry: 2.4),
      (x: 7.5, y: 19, rx: 1.6, ry: 2),
    ]);
    _patch(_dark, [(x: 8, y: 21.5, rx: 2.4, ry: 1.6)]);
    _thigh((x: 10.5, y: 19, rx: 4, ry: 4));
    _chestAndForelegs();
  }

  void _chestAndForelegs() {
    _fill(14, 12, 4, 6, 'w');
    _fill(15, 18, 2, 1, 'v');
    _fill(17, 13, 1, 5, 'v');
    _fill(13, 18, 3, 4, 'b');
    _fill(13, 18, 1, 4, 'd');
    _fill(16, 18, 1, 4, 'd');
    _fill(17, 17, 2, 5, 'b');
    for (final (x, wide) in [(13, 3), (17, 3), (8, 4)]) {
      _fill(x, _floor, wide, 1, 'w');
    }
  }

  void _sleep(int beat) {
    const breath = [0, 0, .4, .8, 1, 1, .7, .3];
    final up = breath[beat] / 2;
    final top = _body([
      (x: 13, y: 18.4 - up, rx: 8.8, ry: 4.8 + up),
      (x: 10, y: 18 - up, rx: 6, ry: 5.2 + up),
    ]);
    _tabby(top, [7, 10, 13, 16]);
    _patch(_orange, [
      (x: 7, y: 16, rx: 3.4, ry: 2.6),
      (x: 10.5, y: 14.8, rx: 2.2, ry: 2),
      (x: 6, y: 18.5, rx: 2, ry: 1.6),
    ]);
    _patch(_dark, [
      (x: 14, y: 14.5, rx: 2.4, ry: 2.4),
      (x: 15.5, y: 16.5, rx: 1.8, ry: 2),
    ]);
    _thigh((x: 9.5, y: 19.5, rx: 4.6, ry: 3.6));
    _head(17, 13, eyes: _Eyes.shut);
    _tail(const [Point(5, 20), Point(9, 22), Point(17, 21)], ringed: false);
  }

  /// Low on the floor, its hips and the tip of its tail wagging.
  void _crouch(int beat) {
    final wag = beat % 2;
    final hip = (x: 9 + wag * .6, y: 15.4 - wag * .6, rx: 4.8, ry: 5.0);
    const chest = (x: 18.5, y: 18.2, rx: 4.6, ry: 4.2);
    _tail([
      const Point(5, 15),
      const Point(1, 17),
      Point(1.0 + wag, 11.0 - wag),
    ]);
    _fill(11, 21, 5, 2, 'd');
    _fill(22, 21, 6, 1, 'd');
    _fill(26, 21, 2, 1, 'v');
    final top = _body([hip, (x: 13.5, y: 17, rx: 5, ry: 4), chest]);
    _coatOver(top, hip, chest);
    _thigh(hip);
    _fill(6, 21, 5, 2, 'b');
    _fill(8, _floor, 4, 1, 'w');
    _fill(19, 21, 5, 2, 'b');
    _fill(23, _floor, 4, 1, 'w');
    _fill(23, 21, 3, 1, 'w');
    _head(19, 11, eyes: _Eyes.wide);
  }

  /// Stretched out in the air, all four legs reaching.
  void _leap() {
    // Low enough that a leap never lifts the ears into the bar.
    const headRow = 5;
    final build = _builds[_view]!;
    final lean = build.rise * 4;
    final hip = _shift(build.hip, -1, 1 - lean / 4);
    final chest = _shift(build.chest, 1, -1);
    _tail([
      Point(hip.x - 4, hip.y - 2),
      Point(hip.x - 9, hip.y - 1),
      Point(max(1, hip.x - 9), hip.y - 6),
    ]);
    _leapingLegs(hip, chest, lean, far: true);
    final top = _body([
      hip,
      build.middle,
      chest,
      (x: build.neck.x + 1, y: max(build.neck.y, 11.5), rx: 3.4, ry: 3.4),
    ]);
    _coatOver(top, hip, chest);
    _thigh(hip);
    _leapingLegs(hip, chest, lean);
    _head(build.head.x + 1, headRow, eyes: _Eyes.wide);
  }

  /// One hind leg stretched back from [hip] and one foreleg out from
  /// [chest], for a body that leans [lean] towards the viewer or away.
  void _leapingLegs(_Ball hip, _Ball chest, double lean, {bool far = false}) {
    final back = lean == 0 ? 7 : 7 * .6;
    final hind = Point(hip.x - back, min(20.0, hip.y + 5 - lean));
    final fore = Point(chest.x + 9, chest.y + 4 + lean.abs());
    _limb(
      Point(hip.x - 1, hip.y + 2),
      far ? hind + const Point(2.0, 1.0) : hind,
      far: far,
    );
    _limb(
      Point(chest.x + 1, chest.y + 2),
      far ? fore + const Point(-1.0, 2.0) : fore,
      far: far,
    );
  }

  /// Draws the body and legs of a cat on its way, and answers where its
  /// head goes. Each leg keeps its own beat of [gait]; [stretch] draws the
  /// body out, [dip] lowers it and [sway] swings the tail.
  Point<int> _moving(
    int beat,
    List<_Step> gait,
    ({int nearHind, int farHind, int nearFore, int farFore}) legs, {
    int stretch = 0,
    int dip = 0,
    int sway = 0,
  }) {
    final build = _builds[_view]!;
    final hip = _shift(build.hip, -stretch, dip);
    final chest = _shift(build.chest, stretch, dip);
    void swing(Point<int> from, int lead, {bool far = false}) =>
        _swing(build, from, gait[(beat + lead) % beats], far: far);
    void tail() => _swungTail(build, stretch, dip, sway);

    if (_view != CatView.back) tail();
    swing(build.hind, legs.farHind, far: true);
    swing(build.fore, legs.farFore, far: true);
    final top = _body([
      hip,
      _shift(build.middle, 0, dip),
      chest,
      _shift(build.neck, stretch, dip),
    ]);
    _coatOver(top, hip, chest);
    _thigh(hip);
    swing(build.hind, legs.nearHind);
    swing(build.fore, legs.nearFore);
    if (_view == CatView.back) tail();
    return build.head + Point(stretch, dip);
  }

  /// The tail of a cat on its way: its root goes with the hips and its tip
  /// swings.
  void _swungTail(_Build build, int stretch, int dip, int sway) {
    final [root, middle, tip] = build.tail;
    final drop = Point(0.0, dip / 1);
    final pull = Point(stretch / 1, 0.0);
    _tail([
      root + drop - pull,
      middle + drop - pull,
      tip + drop + Point(sway / 1, sway.abs() / 2),
    ]);
  }

  static _Ball _shift(_Ball ball, num dx, num dy) =>
      (x: ball.x + dx, y: ball.y + dy, rx: ball.rx, ry: ball.ry);

  /// The leg standing at [at] when still, taking [step].
  void _swing(_Build build, Point<int> at, _Step step, {required bool far}) {
    final (reach, lift) = step;
    final hip = at.x + (far ? build.apart : 0);
    final farther = far && build.rise == 0 ? 1 : 0;
    final y = min(_floor, at.y + _round(reach * build.rise)) - lift - farther;
    final top = min(build.rise < 0 ? 13 : 16, y - 3);
    _leg(Point(hip, top), Point(hip + reach, y), far: far);
  }

  // --------------------------------------------------------------- shapes

  void _fill(int x, int y, int wide, int tall, String ink) {
    for (var j = max(0, y); j < min(height, y + tall); j++) {
      for (var i = max(0, x); i < min(width, x + wide); i++) {
        _grid[j][i] = ink;
      }
    }
  }

  static Iterable<Point<int>> _cells(_Ball ball) sync* {
    for (var y = (ball.y - ball.ry).floor(); y <= ball.y + ball.ry; y++) {
      for (var x = (ball.x - ball.rx).floor(); x <= ball.x + ball.rx; x++) {
        if (x < 0 || x >= width || y < 0 || y >= height) continue;
        final dx = (x + .5 - ball.x) / ball.rx;
        final dy = (y + .5 - ball.y) / ball.ry;
        if (dx * dx + dy * dy <= 1) yield Point(x, y);
      }
    }
  }

  /// Joins [balls] into one body, lit along its back and shaded below.
  /// Answers the topmost row of each column it fills.
  Map<int, int> _body(List<_Ball> balls) {
    const shareLit = .25;
    final top = <int, int>{};
    final bottom = <int, int>{};
    for (final cell in balls.expand(_cells)) {
      top[cell.x] = min(top[cell.x] ?? height, cell.y);
      bottom[cell.x] = max(bottom[cell.x] ?? 0, cell.y);
    }
    top.forEach((x, y) {
      final tall = bottom[x]! - y + 1;
      final band = _round(tall * shareLit);
      _fill(x, y, 1, tall, 'b');
      _fill(x, y, 1, max(1, band), 'h');
      _fill(x, y + tall - band, 1, band, 'd');
    });
    return top;
  }

  /// Stripes run down from the back at each of [columns], leaning with the
  /// curve of the ribs. A calico has patches instead.
  void _tabby(Map<int, int> top, Iterable<int> columns) {
    const length = 4;
    if (_patched) return;
    for (final column in columns) {
      final back = top[column];
      if (back == null) continue;
      for (var k = 0; k < length; k++) {
        final (x, y) = (column - k ~/ 2, back + k);
        if (_inkAt(x, y) != _clear) _fill(x, y, 1, 1, 's');
      }
    }
  }

  String _inkAt(int x, int y) =>
      x < 0 || x >= width || y < 0 || y >= height ? _clear : _grid[y][x];

  static const _orange = {'h': 'H', 'b': 'c', 'd': 'C'};
  static const _dark = {'h': 'K', 'b': 'k', 'd': 'J'};

  /// Recolours a calico's fur under [blobs], keeping its light and shade.
  void _patch(Map<String, String> inks, List<_Ball> blobs) {
    if (!_patched) return;
    for (final cell in blobs.expand(_cells)) {
      final fur = _grid[cell.y][cell.x];
      _grid[cell.y][cell.x] = inks[fur] ?? fur;
    }
  }

  void _coatOver(Map<int, int> top, _Ball hip, _Ball chest) {
    const between = 4;
    _tabby(top, [
      for (var x = _round(hip.x - 1); x <= _round(chest.x); x += between) x,
    ]);
    final middle = (hip.x + chest.x) / 2;
    _patch(_orange, [
      (x: hip.x - 2, y: hip.y - 2, rx: 3, ry: 3.4),
      (x: hip.x + 1.5, y: hip.y - 3, rx: 2.6, ry: 2.4),
      (x: hip.x - 2.5, y: hip.y + 1.5, rx: 1.8, ry: 2),
    ]);
    _patch(_dark, [
      (x: middle + 1, y: hip.y - 3.6, rx: 2.4, ry: 2.4),
      (x: middle + 2.5, y: hip.y - 1.8, rx: 1.8, ry: 2.2),
    ]);
    _patch(_orange, [(x: chest.x + 2, y: chest.y + 1, rx: 2.2, ry: 2.6)]);
  }

  /// The edge of the near thigh, seen against the belly.
  void _thigh(_Ball ball) {
    for (
      var y = _round(ball.y - ball.ry * .3);
      y < ball.y + ball.ry * .8;
      y++
    ) {
      final dy = (y + .5 - ball.y) / ball.ry;
      final x = ball.x + ball.rx * sqrt(max(0, 1 - dy * dy));
      _fill(x.floor(), y, 1, 1, 'd');
    }
  }

  /// A leg from [hip] to a [foot]; a far one is in shade.
  void _leg(Point<int> hip, Point<int> foot, {bool far = false}) {
    for (var y = hip.y; y <= foot.y; y++) {
      final down = (y - hip.y) / max(1, foot.y - hip.y);
      final x = _round(hip.x + (foot.x - hip.x) * down);
      _fill(x - 1, y, 3, 1, far ? 'D' : 'b');
      if (!far) _fill(x - 1, y, 1, 1, 'd');
    }
    _fill(foot.x - 1, foot.y, far ? 3 : 4, 1, far ? 'v' : 'w');
  }

  /// An outstretched leg from [from] to [to], its paw at the far end.
  void _limb(Point<double> from, Point<double> to, {required bool far}) {
    const steps = 12;
    const pawStart = .75;
    for (var n = 0; n <= steps; n++) {
      final t = n / steps;
      final at = from + (to - from) * t;
      final (x, y) = (_round(at.x) - 1, _round(at.y));
      final paw = t > pawStart;
      if (far) {
        _fill(x, y - 1, 3, 2, paw ? 'v' : 'D');
        continue;
      }
      _fill(x, y - 1, 3, 2, paw ? 'w' : 'b');
      _fill(x, y + 1, 3, 1, paw ? 'v' : 'd');
    }
  }

  /// A tail from the first of [bend] towards the second, ending at the
  /// third, with a dark tip and — when [ringed] — dark rings.
  void _tail(List<Point<double>> bend, {bool ringed = true, int thick = 2}) {
    const steps = 24;
    const rootEnd = .2;
    const tipStart = .78;
    final [root, middle, tip] = bend;
    for (var n = 0; n <= steps; n++) {
      final t = n / steps;
      final at =
          root * ((1 - t) * (1 - t)) +
          middle * (2 * t * (1 - t)) +
          tip * (t * t);
      final ring = ringed && (n % 8 == 5 || n % 8 == 6);
      final ink = _patched || t > tipStart || ring
          ? 's'
          : t < rootEnd
          ? 'd'
          : 'b';
      _fill(_round(at.x), _round(at.y), thick, thick, ink);
    }
  }

  static const _face = [
    '.b.......b.',
    'hpb.....bph',
    'hpbhshshbph',
    'hhhhshshhhh',
    'bhgehhhgehb',
    'bbeEbbbeEbb',
    'sbeEbwbeEbs',
    'bbwwwpwwwbb',
    'dbwwwnwwwbd',
    '..dvvvvvd..',
  ];

  /// The head from behind.
  static const _nape = [
    '.b.......b.',
    'hhb.....bhh',
    'hhbhshshbhh',
    'hhhhshshhhh',
    'hhhhshshhhh',
    'bhhhhshhhhb',
    'bbbbbsbbbbb',
    'bbbbbsbbbbb',
    'dbbbbbbbbbd',
    '..ddddddd..',
  ];

  /// The rows of [_face] that change when the eyes close.
  static const _shutRows = {
    4: 'bhhhhhhhhhb',
    5: 'bbbbbbbbbbb',
    6: 'sbnnbwbnnbs',
  };

  /// Where each eye reaches further out when it is wide open.
  static const _wideEyes = [Point(1, 4), Point(9, 4)];

  /// Where a calico's head is orange and where it is dark, row by row.
  static const _headPatches = [
    'ccccc...kkk',
    'ccccc...kkk',
    'cccccc..kkk',
    'ccccc....kk',
    'cccc.......',
    'ccc........',
  ];

  /// The head, its left ear's corner at [x], [y].
  void _head(int x, int y, {_Eyes eyes = _Eyes.open, bool mouth = false}) {
    final away = _view == CatView.back;
    for (final (j, row) in (away ? _nape : _face).indexed) {
      final drawn = eyes == _Eyes.shut && !away ? _shutRows[j] ?? row : row;
      for (var i = 0; i < drawn.length; i++) {
        if (drawn[i] == _clear) continue;
        _fill(x + i, y + j, 1, 1, _furAt(i, j, drawn[i]));
      }
    }
    if (away) return;
    if (eyes == _Eyes.wide) {
      for (final corner in _wideEyes) {
        _fill(x + corner.x, y + corner.y, 1, 3, 'e');
      }
    }
    if (mouth) {
      _fill(x + 4, y + 8, 3, 2, 'm');
      _fill(x + 5, y + 9, 1, 1, 'p');
    }
  }

  /// [ink] as it is on this coat, at column [i] and row [j] of the head.
  String _furAt(int i, int j, String ink) {
    if (!_patched) return ink;
    final fur = ink == 's' ? 'b' : ink;
    final patch = j < _headPatches.length ? _headPatches[j][i] : _clear;
    return switch (patch) {
      'c' => _orange[fur] ?? fur,
      'k' => _dark[fur] ?? fur,
      _ => fur,
    };
  }

  /// Draws a line round the cat, and closes a pinhole between two legs.
  void _outline() {
    const sides = [Point(-1, 0), Point(1, 0), Point(0, -1), Point(0, 1)];
    bool solid(int x, int y) => !const {_clear, 'O'}.contains(_inkAt(x, y));
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (_grid[y][x] != _clear) continue;
        final touching = sides.where((s) => solid(x + s.x, y + s.y)).length;
        if (touching > 0) _grid[y][x] = touching < sides.length ? 'O' : 'd';
      }
    }
  }

  /// To the nearest whole cell, a half always rounding up — so a shape
  /// keeps its form as it moves over zero.
  static int _round(double n) => (n + .5).floor();

  static const _inks = <CatCoat, Map<String, Color>>{
    CatCoat.orange: {
      'O': Color(0xFF5A2F14),
      'h': Color(0xFFFBBB6B),
      'b': Color(0xFFEE9643),
      'd': Color(0xFFCB722C),
      'D': Color(0xFFA65A22),
      's': Color(0xFFB9611F),
      'w': Color(0xFFFFF4E2),
      'v': Color(0xFFEDCFA9),
      'p': Color(0xFFF0959A),
      'e': Color(0xFF2A1A10),
      'E': Color(0xFF2A1A10),
      'g': Color(0xFFFFFFFF),
      'n': Color(0xFF8F4D29),
      'm': Color(0xFF8C2F39),
    },
    CatCoat.black: {
      'O': Color(0xFF6F788D),
      'h': Color(0xFF4B5164),
      'b': Color(0xFF313543),
      'd': Color(0xFF232631),
      'D': Color(0xFF1A1C25),
      's': Color(0xFF272A36),
      'w': Color(0xFF565C70),
      'v': Color(0xFF3D4252),
      'p': Color(0xFFC98A94),
      'e': Color(0xFFF4D35E),
      'E': Color(0xFF17181D),
      'g': Color(0xFFFFF6C9),
      'n': Color(0xFF14151A),
      'm': Color(0xFFC4505C),
    },
    CatCoat.calico: {
      'O': Color(0xFF4A3A34),
      'h': Color(0xFFFFFAF1),
      'b': Color(0xFFF4EADC),
      'd': Color(0xFFD5C3B1),
      'D': Color(0xFFB3A08F),
      'H': Color(0xFFF8B45E),
      'c': Color(0xFFE78F3C),
      'C': Color(0xFFC26D27),
      'K': Color(0xFF6D6168),
      'k': Color(0xFF4F464C),
      'J': Color(0xFF3C3439),
      's': Color(0xFF4F464C),
      'w': Color(0xFFFFFFFF),
      'v': Color(0xFFE2D4C5),
      'p': Color(0xFFF2A0A0),
      'e': Color(0xFF2A1A10),
      'E': Color(0xFF2A1A10),
      'g': Color(0xFFFFFFFF),
      'n': Color(0xFF8A6A60),
      'm': Color(0xFF8C2F39),
    },
    CatCoat.grey: {
      'O': Color(0xFF343A46),
      'h': Color(0xFFBAC3D1),
      'b': Color(0xFF97A2B5),
      'd': Color(0xFF717D93),
      'D': Color(0xFF59647A),
      's': Color(0xFF5F6A7F),
      'w': Color(0xFFF3F6FA),
      'v': Color(0xFFCCD4E0),
      'p': Color(0xFFE8A3AB),
      'e': Color(0xFF1C222C),
      'E': Color(0xFF1C222C),
      'g': Color(0xFFFFFFFF),
      'n': Color(0xFF4C5566),
      'm': Color(0xFF8C2F39),
    },
  };
}
