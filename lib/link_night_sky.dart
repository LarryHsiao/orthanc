import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A night sky: each session is a star. Each answer draws a new line from
/// it to the nearest star it is not yet joined to, so constellations grow
/// through the day, and throws a shooting star across the sky.
///
/// A star's place follows its session's place in the roster, so the sky
/// rearranges when a session joins or leaves — accepted, since the order is
/// the panes' own.
class NightSky implements LinkDisplay {
  NightSky({Random? random}) : _random = random ?? Random() {
    _dust = [
      for (var k = 0; k < _dustCount; k++)
        _Dust(
          Offset(_random.nextDouble(), _random.nextDouble()),
          _random.nextDouble() * 2 * pi,
        ),
    ];
  }

  /// The most lines the constellations hold.
  static const lineCap = 40;

  /// The sky the star pattern is laid out in; the picture is this, scaled.
  static const _sky = Size(560, 300);

  // The star pattern: a stride across and down the sky that rarely lands
  // two stars together, from a corner kept clear of the edge.
  static const _patternLeft = 40.0;
  static const _patternTop = 30.0;
  static const _patternWidth = 480;
  static const _patternHeight = 230;
  static const _strideX = 97;
  static const _strideY = 53;

  /// How far a star may stray to the side of its place in the pattern.
  static const _stray = 20.0;

  static const _dustCount = 90;
  static const _dustRadius = .6;
  static const _dustAlpha = .25;
  static const _dustTwinkle = .2;
  static const _dustTwinkleSpeed = 1.5;
  static const _skyTint = .3;

  static const _lineGrowth = .8;
  static const _lineWidth = .8;
  static const _lineAlpha = .45;

  /// How far a line's colour leans from the text toward the working cyan.
  static const _lineTint = .3;

  static const _shootingLife = .7;
  static const _shootingSpeedX = 160.0;
  static const _shootingSpreadX = 80.0;
  static const _shootingRise = 60.0;
  static const _shootingSpreadRise = 40.0;

  /// How long a shooting star's tail is, in seconds of its flight.
  static const _tailTime = .12;
  static const _tailWidth = 1.4;
  static const _tailAlpha = .9;

  static const _starRadius = 2.4;
  static const _pulse = 1.0;
  static const _pulseSpeed = 6.0;
  static const _restingStrength = .55;
  static const _fadeStrength = .3;
  static const _fadeSpeed = 9.0;

  static const _crossArm = 8.0;
  static const _crossReach = 5.0;
  static const _crossSpeed = 3.0;
  static const _crossAlpha = .7;

  static const _labelWidth = 76.0;
  static const _labelFontSize = 9.0;
  static const _labelDrop = 8.0;

  /// A click within this distance of a star picks it.
  static const _hitRadius = 16.0;

  final Random _random;
  final _stars = <String, _Star>{};
  final _lines = <_Line>[];
  final _shooting = <_ShootingStar>[];

  /// Laid out once, as the sky is made, so painting never draws on
  /// [_random].
  late final List<_Dust> _dust;
  final _brush = Paint();
  double _clock = 0;

  /// The lines drawn so far, each as the two sessions it joins.
  @visibleForTesting
  List<(String, String)> get lines => [for (final l in _lines) (l.a, l.b)];

  /// How far each line has been drawn out, oldest first.
  @visibleForTesting
  List<double> get lineGrowth => [for (final l in _lines) l.grown];

  @visibleForTesting
  int get shootingStars => _shooting.length;

  /// Where session [id]'s star shines in a picture of [size].
  @visibleForTesting
  Offset starAt(String id, Size size) => _scaled(_placeOf(id), size);

  /// Where session [id]'s star sits in the pattern's own sky.
  Offset _placeOf(String id) {
    final index = _stars.keys.toList().indexOf(id);
    return Offset(
      _patternLeft + (index * _strideX) % _patternWidth + _stars[id]!.stray,
      _patternTop + (index * _strideY) % _patternHeight,
    );
  }

  static Offset _scaled(Offset place, Size size) => Offset(
    place.dx / _sky.width * size.width,
    place.dy / _sky.height * size.height,
  );

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_stars);
    _stars.clear();
    for (final member in members) {
      _stars[member.id] =
          (kept.remove(member.id) ??
                _Star((_random.nextDouble() - .5) * _stray))
            ..member = member;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
    _lines.removeWhere(
      (l) => !_stars.containsKey(l.a) || !_stars.containsKey(l.b),
    );
    _shooting.removeWhere((s) => !_stars.containsKey(s.from));
  }

  @override
  void hover(String? id) {}

  @override
  void answer(String id) {
    if (!_stars.containsKey(id)) return;
    final partner = _nearestUnjoined(id);
    if (partner != null && _lines.length < lineCap) {
      _lines.add(_Line(id, partner));
    }
    _shooting.add(
      _ShootingStar(
        id,
        Offset(
          _shootingSpeedX + _random.nextDouble() * _shootingSpreadX,
          -_shootingRise - _random.nextDouble() * _shootingSpreadRise,
        ),
      ),
    );
  }

  /// The nearest star [id] is not yet joined to, or null when it is joined
  /// to every one.
  String? _nearestUnjoined(String id) {
    final from = _placeOf(id);
    String? nearest;
    var best = double.infinity;
    for (final other in _stars.keys) {
      if (other == id || _joined(id, other)) continue;
      final distance = (_placeOf(other) - from).distance;
      if (distance < best) {
        best = distance;
        nearest = other;
      }
    }
    return nearest;
  }

  bool _joined(String a, String b) =>
      _lines.any((l) => (l.a == a && l.b == b) || (l.a == b && l.b == a));

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    for (final line in _lines) {
      line.grown = min(1, line.grown + seconds * _lineGrowth);
    }
    for (final star in _shooting) {
      star.flown += seconds;
    }
    _shooting.removeWhere((s) => s.flown >= _shootingLife);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    _paintSky(canvas, size, palette);
    final places = {for (final id in _stars.keys) id: starAt(id, size)};
    _paintLines(canvas, places, palette);
    _paintShooting(canvas, places, size, palette);
    for (final (index, star) in _stars.values.indexed) {
      _paintStar(canvas, star, index, places[star.member.id]!, size, palette);
    }
  }

  Paint _paint(Color color, {double width = 1}) => _brush
    ..color = color
    ..style = PaintingStyle.fill
    ..strokeWidth = width
    ..shader = null
    ..maskFilter = null;

  /// The deep sky, darkest overhead, and its faint twinkling dust of
  /// stars that belong to no session.
  void _paintSky(Canvas canvas, Size size, LinkPalette palette) {
    final horizon = Color.lerp(palette.background, palette.idle, _skyTint)!;
    final sky = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
      palette.background,
      horizon,
    ]);
    canvas.drawRect(
      Offset.zero & size,
      _paint(palette.background)..shader = sky,
    );
    _brush.shader = null;
    sky.dispose();
    for (final dust in _dust) {
      final twinkle = sin(_clock * _dustTwinkleSpeed + dust.phase);
      canvas.drawCircle(
        Offset(dust.at.dx * size.width, dust.at.dy * size.height),
        _dustRadius,
        _paint(
          palette.foreground.withValues(
            alpha: _dustAlpha + _dustTwinkle * twinkle,
          ),
        ),
      );
    }
  }

  /// Each line drawn out from the star that answered, as far as it has
  /// grown.
  void _paintLines(
    Canvas canvas,
    Map<String, Offset> places,
    LinkPalette palette,
  ) {
    final color = Color.lerp(
      palette.foreground,
      palette.working,
      _lineTint,
    )!.withValues(alpha: _lineAlpha);
    for (final line in _lines) {
      final from = places[line.a]!;
      canvas.drawLine(
        from,
        Offset.lerp(from, places[line.b]!, line.grown)!,
        _paint(color, width: _lineWidth),
      );
    }
  }

  void _paintShooting(
    Canvas canvas,
    Map<String, Offset> places,
    Size size,
    LinkPalette palette,
  ) {
    final scale = Offset(size.width / _sky.width, size.height / _sky.height);
    for (final star in _shooting) {
      final velocity = star.velocity.scale(scale.dx, scale.dy);
      final head = places[star.from]! + velocity * star.flown;
      canvas.drawLine(
        head,
        head - velocity * _tailTime,
        _paint(
          palette.foreground.withValues(
            alpha: _tailAlpha * (1 - star.flown / _shootingLife),
          ),
          width: _tailWidth,
        ),
      );
    }
  }

  void _paintStar(
    Canvas canvas,
    _Star star,
    int index,
    Offset at,
    Size size,
    LinkPalette palette,
  ) {
    final state = star.member.state;
    final radius = state == ProgramState.working
        ? _starRadius + _pulse * sin(_clock * _pulseSpeed + index)
        : _starRadius;
    final strength = switch (state) {
      ProgramState.done => _restingStrength,
      ProgramState.error =>
        _fadeStrength + _fadeStrength * sin(_clock * _fadeSpeed + index),
      _ => 1.0,
    };
    paintGlow(
      canvas,
      _brush,
      at,
      radius,
      palette.color(state),
      strength: strength,
    );
    if (state == ProgramState.blocked) _paintCross(canvas, at, palette);
    final label = star.label.of(
      star.member.name,
      linkNameStyle(state, palette, fontSize: _labelFontSize),
      _labelWidth,
    );
    // Kept inside the pane, for a star near either edge.
    final left = (at.dx - label.width / 2)
        .clamp(0.0, max(size.width - label.width, 0.0))
        .toDouble();
    label.paint(canvas, Offset(left, at.dy + _labelDrop));
  }

  /// A cross flaring on a blocked star: it is calling for its reader.
  void _paintCross(Canvas canvas, Offset at, LinkPalette palette) {
    final arm = _crossArm + _crossReach * sin(_clock * _crossSpeed);
    final paint = _paint(palette.blocked.withValues(alpha: _crossAlpha));
    canvas
      ..drawLine(at - Offset(arm, 0), at + Offset(arm, 0), paint)
      ..drawLine(at - Offset(0, arm), at + Offset(0, arm), paint);
  }

  /// The star nearest [point], if one is within reach of a click.
  @override
  String? memberAt(Offset point, Size size) {
    String? nearest;
    var best = _hitRadius;
    for (final id in _stars.keys) {
      final distance = (point - starAt(id, size)).distance;
      if (distance <= best) {
        best = distance;
        nearest = id;
      }
    }
    return nearest;
  }

  @override
  void dispose() {
    for (final star in _stars.values) {
      star.label.dispose();
    }
    _stars.clear();
    _lines.clear();
    _shooting.clear();
  }
}

/// One session's star. A buffer: its state is what it is for.
class _Star {
  _Star(this.stray);

  late LinkMember member;

  /// How far it sits to the side of its place in the pattern.
  final double stray;

  final label = LinkLabel();
}

/// A line from session [a]'s star toward session [b]'s.
class _Line {
  _Line(this.a, this.b);

  final String a;
  final String b;

  /// How far it has been drawn out, from 0 to 1.
  double grown = 0;
}

/// A shooting star thrown from session [from]'s star.
class _ShootingStar {
  _ShootingStar(this.from, this.velocity);

  final String from;

  /// Its course, in the pattern's sky per second.
  final Offset velocity;

  /// Seconds since it was thrown.
  double flown = 0;
}

/// A faint star that belongs to no session: where it sits, as shares of
/// the picture's width and height, and where its twinkle starts.
class _Dust {
  const _Dust(this.at, this.phase);

  final Offset at;
  final double phase;
}
