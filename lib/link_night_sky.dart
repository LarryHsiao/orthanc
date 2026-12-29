import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A night sky: each session is a star. Each answer draws a line from it
/// to a near star, so constellations grow through the day, and throws a
/// shooting star across the sky.
///
/// Every sky is scattered afresh. A star takes its place as its session
/// joins — wherever, of a few tries, lies furthest from the stars already
/// out, names counting wider than they are tall — and keeps it: a session
/// joining or leaving moves no other star.
///
/// A working star breathes and turns four slow rays; a blocked one flares a
/// cross and sends out rings; a finished one shines steady with a glint;
/// an idle one is small and dim; a failed one gutters.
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

  /// The most lines one star holds, so constellations stay figures rather
  /// than a web.
  static const linksPerStar = 3;

  /// A line reaches no further than this many times the room each star
  /// has to itself — far in a sparse sky, near in a crowded one.
  static const lineReach = 2.5;

  /// How far a line may reach among [count] stars in a picture of [size].
  @visibleForTesting
  static double reachIn(Size size, int count) {
    final field = _field(size);
    return lineReach * sqrt(field.width * field.height / max(count, 1));
  }

  /// Stars stay this far inside the pane; more below, for the names.
  static const _insetSide = 34.0;
  static const _insetTop = 18.0;
  static const _insetBottom = 30.0;

  /// How many places a joining star weighs before taking the emptiest.
  static const _placeTries = 40;

  /// Names run sideways, so stars side by side are counted this many
  /// times closer than stars one above the other.
  static const _sidewaysCrowding = 1.8;

  /// The sky a star is placed in before the pane has been measured.
  static const _unmeasured = Size(560, 300);

  static const _dustCount = 90;
  static const _dustRadius = .6;
  static const _dustAlpha = .25;
  static const _dustTwinkle = .2;
  static const _dustTwinkleSpeed = 1.5;
  static const _skyTint = .3;

  static const _lineGrowth = .8;
  static const _lineWidth = .8;
  static const _lineAlpha = .45;

  /// A new line shines brighter and wider, fading to plain once drawn.
  static const _flashAlpha = .5;
  static const _flashWidth = 1.2;
  static const _flashFade = .8;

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

  static const _workingRadius = 2.6;
  static const _breath = .6;
  static const _breathSpeed = 2.0;
  static const _workingStrength = .8;
  static const _breathStrength = .2;
  static const _workingRays = 6.0;
  static const _workingRaysReach = 3.0;
  static const _workingRaysTurn = .6;
  static const _workingRaysAlpha = .55;

  static const _blockedRadius = 3.0;
  static const _crossArm = 9.0;
  static const _crossReach = 4.0;
  static const _crossSpeed = 3.0;
  static const _crossAlpha = .8;
  static const _crossWidth = 1.2;
  static const _ringsPerSecond = .8;
  static const _ringStart = 4.0;
  static const _ringReach = 18.0;
  static const _ringAlpha = .7;
  static const _ringWidth = 1.2;

  static const _doneRadius = 2.8;
  static const _doneStrength = .95;
  static const _glint = 7.0;
  static const _glintAlpha = .45;

  static const _idleRadius = 1.8;
  static const _idleStrength = .6;

  static const _failedRadius = 2.4;
  static const _fadeStrength = .3;
  static const _fadeSpeed = 9.0;

  /// A ray starts this far out from its star's heart.
  static const _rayGap = 2.0;

  static const _hoverRing = 11.0;
  static const _hoverAlpha = .4;

  static const _labelWidth = 76.0;
  static const _labelFontSize = 10.0;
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
  String? _hovered;
  Size _size = _unmeasured;

  /// Whether a picture has been asked for yet: until then a joining star
  /// waits for its place, so the first stars are spread over the pane's
  /// own shape.
  bool _measured = false;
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
  Offset starAt(String id, Size size) {
    _measure(size);
    return _at(_stars[id]!, size);
  }

  /// Notes the pane's [size] and places any star still waiting for it.
  void _measure(Size size) {
    _size = size;
    _measured = true;
    for (final star in _stars.values) {
      if (star.place == null) _place(star);
    }
  }

  /// The inner sky the stars keep to, in a picture of [size].
  static Rect _field(Size size) => Rect.fromLTRB(
    _insetSide,
    _insetTop,
    max(size.width - _insetSide, _insetSide),
    max(size.height - _insetBottom, _insetTop),
  );

  static Offset _at(_Star star, Size size) {
    final field = _field(size);
    final place = star.place!;
    return Offset(
      field.left + place.dx * field.width,
      field.top + place.dy * field.height,
    );
  }

  /// Gives [star] the emptiest of a few tries at a place among the stars
  /// already out.
  void _place(_Star star) {
    final placed = [
      for (final other in _stars.values)
        if (other != star && other.place != null) _at(other, _size),
    ];
    final field = _field(_size);
    Offset? best;
    var room = -1.0;
    for (var k = 0; k < _placeTries; k++) {
      final place = Offset(_random.nextDouble(), _random.nextDouble());
      final at = Offset(
        field.left + place.dx * field.width,
        field.top + place.dy * field.height,
      );
      final nearest = placed.fold(double.infinity, (nearest, other) {
        final apart = at - other;
        return min(
          nearest,
          Offset(apart.dx / _sidewaysCrowding, apart.dy).distance,
        );
      });
      if (nearest > room) {
        room = nearest;
        best = place;
      }
    }
    star.place = best;
  }

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_stars);
    _stars.clear();
    for (final member in members) {
      final star =
          kept.remove(member.id) ?? _Star(_random.nextDouble() * 2 * pi);
      _stars[member.id] = star..member = member;
      if (_measured && star.place == null) _place(star);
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
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    if (!_stars.containsKey(id)) return;
    _measure(_size);
    final partner = _partnerFor(id);
    if (partner != null) _lines.add(_Line(id, partner));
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

  /// The nearest star within reach that [id] is not yet joined to, where
  /// neither holds its fill of lines; null when there is none.
  String? _partnerFor(String id) {
    if (_linksOf(id) >= linksPerStar) return null;
    final from = _at(_stars[id]!, _size);
    String? nearest;
    var best = reachIn(_size, _stars.length);
    for (final MapEntry(key: other, value: star) in _stars.entries) {
      if (other == id ||
          _joined(id, other) ||
          _linksOf(other) >= linksPerStar) {
        continue;
      }
      final distance = (_at(star, _size) - from).distance;
      if (distance < best) {
        best = distance;
        nearest = other;
      }
    }
    return nearest;
  }

  int _linksOf(String id) => _lines.where((l) => l.a == id || l.b == id).length;

  bool _joined(String a, String b) =>
      _lines.any((l) => (l.a == a && l.b == b) || (l.a == b && l.b == a));

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    for (final line in _lines) {
      if (line.grown < 1) {
        line.grown = min(1, line.grown + seconds * _lineGrowth);
      } else {
        line.flash = max(0, line.flash - seconds * _flashFade);
      }
    }
    for (final star in _shooting) {
      star.flown += seconds;
    }
    _shooting.removeWhere((s) => s.flown >= _shootingLife);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    _measure(size);
    _paintSky(canvas, size, palette);
    final places = {
      for (final MapEntry(key: id, value: star) in _stars.entries)
        id: _at(star, size),
    };
    _paintLines(canvas, places, palette);
    _paintShooting(canvas, places, palette);
    for (final (index, MapEntry(key: id, value: star))
        in _stars.entries.indexed) {
      _paintStar(canvas, star, index, places[id]!, size, palette);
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
  /// grown, a new one brighter.
  void _paintLines(
    Canvas canvas,
    Map<String, Offset> places,
    LinkPalette palette,
  ) {
    final color = Color.lerp(palette.foreground, palette.working, _lineTint)!;
    for (final line in _lines) {
      final from = places[line.a]!;
      canvas.drawLine(
        from,
        Offset.lerp(from, places[line.b]!, line.grown)!,
        _paint(
          color.withValues(alpha: _lineAlpha + _flashAlpha * line.flash),
          width: _lineWidth + _flashWidth * line.flash,
        )..style = PaintingStyle.stroke,
      );
    }
  }

  void _paintShooting(
    Canvas canvas,
    Map<String, Offset> places,
    LinkPalette palette,
  ) {
    for (final star in _shooting) {
      final head = places[star.from]! + star.velocity * star.flown;
      canvas.drawLine(
        head,
        head - star.velocity * _tailTime,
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
    final color = palette.color(state);
    switch (state) {
      case ProgramState.working:
        final breath = .5 + .5 * sin(_clock * _breathSpeed + star.phase);
        paintGlow(
          canvas,
          _brush,
          at,
          _workingRadius + _breath * breath,
          color,
          strength: _workingStrength + _breathStrength * breath,
        );
        _paintRays(
          canvas,
          at,
          _workingRays + _workingRaysReach * breath,
          _clock * _workingRaysTurn + star.phase,
          color.withValues(alpha: _workingRaysAlpha),
        );
      case ProgramState.blocked:
        final ring = (_clock * _ringsPerSecond + star.phase) % 1;
        canvas.drawCircle(
          at,
          _ringStart + _ringReach * ring,
          _paint(
            color.withValues(alpha: _ringAlpha * (1 - ring)),
            width: _ringWidth,
          )..style = PaintingStyle.stroke,
        );
        paintGlow(canvas, _brush, at, _blockedRadius, color);
        _paintRays(
          canvas,
          at,
          _crossArm + _crossReach * sin(_clock * _crossSpeed),
          0,
          color.withValues(alpha: _crossAlpha),
          width: _crossWidth,
        );
      case ProgramState.done:
        paintGlow(
          canvas,
          _brush,
          at,
          _doneRadius,
          color,
          strength: _doneStrength,
        );
        _paintRays(
          canvas,
          at,
          _glint,
          pi / 4,
          color.withValues(alpha: _glintAlpha),
        );
      case ProgramState.idle:
        paintGlow(
          canvas,
          _brush,
          at,
          _idleRadius,
          color,
          strength: _idleStrength,
        );
      case ProgramState.error:
        paintGlow(
          canvas,
          _brush,
          at,
          _failedRadius,
          color,
          strength:
              _fadeStrength + _fadeStrength * sin(_clock * _fadeSpeed + index),
        );
    }
    if (star.member.id == _hovered) {
      canvas.drawCircle(
        at,
        _hoverRing,
        _paint(palette.foreground.withValues(alpha: _hoverAlpha))
          ..style = PaintingStyle.stroke,
      );
    }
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

  /// Four rays out from [at], [length] long, the first at [angle].
  void _paintRays(
    Canvas canvas,
    Offset at,
    double length,
    double angle,
    Color color, {
    double width = 1,
  }) {
    final rays = Path();
    for (var k = 0; k < 4; k++) {
      final direction = Offset.fromDirection(angle + k * pi / 2);
      rays
        ..moveTo(at.dx + direction.dx * _rayGap, at.dy + direction.dy * _rayGap)
        ..lineTo(at.dx + direction.dx * length, at.dy + direction.dy * length);
    }
    canvas.drawPath(
      rays,
      _paint(color, width: width)..style = PaintingStyle.stroke,
    );
  }

  /// The star nearest [point], if one is within reach of a click.
  @override
  String? memberAt(Offset point, Size size) {
    _measure(size);
    String? nearest;
    var best = _hitRadius;
    for (final MapEntry(key: id, value: star) in _stars.entries) {
      final distance = (point - _at(star, size)).distance;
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
  _Star(this.phase);

  late LinkMember member;

  /// Where it shines, as shares of the inner sky's width and height; null
  /// until it is placed.
  Offset? place;

  /// Where its breathing and its rings start.
  final double phase;

  final label = LinkLabel();
}

/// A line from session [a]'s star toward session [b]'s.
class _Line {
  _Line(this.a, this.b);

  final String a;
  final String b;

  /// How far it has been drawn out, from 0 to 1.
  double grown = 0;

  /// How much brighter than a settled line it still shines, from 1 to 0.
  double flash = 1;
}

/// A shooting star thrown from session [from]'s star.
class _ShootingStar {
  _ShootingStar(this.from, this.velocity);

  final String from;

  /// Its course, in pixels per second.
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
