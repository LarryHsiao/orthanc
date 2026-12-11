import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A city at night: each session is a building on one street, and each
/// answer raises it a floor. A working building runs a light along its top
/// floor, a blocked one blinks a beacon on its roof, a failed one goes dark
/// inside a flickering outline.
///
/// Every building starts one floor high, so each floor above it is an
/// answer the session gave.
class NightCity implements LinkDisplay {
  NightCity({Random? random})
    : _random = random ?? Random(),
      _flicker = Random();

  /// The tallest a building grows, in floors.
  static const floorCap = 24;

  /// A floor's height where the pane has room for [floorCap] of them.
  static const fullFloorHeight = 9.0;

  static const _streetHeight = 20.0;

  /// Sky kept clear above the tallest building.
  static const _skyClearance = 30.0;

  /// The widest a building's lot grows, so a few sessions in a wide pane
  /// stand as buildings rather than slabs.
  static const maxLot = 56.0;

  static const _lotMargin = 3.0;
  static const _windowsPerFloor = 3;
  static const _windowSize = 4.0;
  static const _windowInset = 4.0;
  static const _windowTop = 3.0;

  /// How many window lights a building's pattern holds before it repeats.
  static const _patternLength = 40;

  /// The share of windows lit.
  static const _litShare = .65;
  static const _litAlpha = .6;

  /// How far a lamp's yellow is softened toward the text colour.
  static const _lampSoftening = .3;
  static const _doneLitAlpha = .85;
  static const _chaseSpeed = 4.0;
  static const _chaseDimAlpha = .35;

  /// How fast a new floor rises in, in floors per second.
  static const _riseSpeed = 1.5;

  static const _starCount = 60;

  /// The share of the sky, from the top, the stars are scattered in.
  static const _starBand = .4;
  static const _starRadius = .7;
  static const _starAlpha = .4;
  static const _starTwinkle = .3;
  static const _twinkleSpeed = 2.0;

  static const _moonInsetX = 60.0;
  static const _moonY = 40.0;
  static const _moonRadius = 14.0;
  static const _moonShadow = Offset(6, -4);
  static const _moonShadowRadius = 12.0;

  static const _skyTint = .3;
  static const _black = Color(0xFF000000);
  static const _buildingTint = .06;
  static const _streetShade = .4;
  static const _outlineAlpha = .7;
  static const _outlineFlickerAlpha = .2;
  static const _outlineFlickerChance = .2;
  static const _beaconRadius = 2.5;
  static const _beaconGlowRadius = 6.0;
  static const _beaconGlowBlur = 3.0;
  static const _beaconGlowAlpha = .5;
  static const _beaconLift = 3.0;

  /// The share of each second a blocked building's beacon shows.
  static const _blinkOn = .6;

  static const _labelFontSize = 9.0;

  /// How far a name may run past its building's walls.
  static const _labelOverhang = 4.0;
  static const _labelBottomInset = 4.0;

  final Random _random;

  /// For flicker only, so a repaint never shifts the [_random] sequence
  /// that lays out the stars and the windows.
  final Random _flicker;
  final _buildings = <String, _Building>{};
  late final List<_Star> _stars = [
    for (var k = 0; k < _starCount; k++)
      _Star(
        Offset(_random.nextDouble(), _random.nextDouble() * _starBand),
        _random.nextDouble() * 2 * pi,
      ),
  ];
  final _brush = Paint();
  double _clock = 0;

  /// The members in the order they were last synced.
  List<LinkMember> get members => [for (final b in _buildings.values) b.member];

  /// How many floors session [id]'s building stands.
  @visibleForTesting
  int floors(String id) => _buildings[id]!.floors;

  /// How far session [id]'s newest floor has risen in, from 0 to 1.
  @visibleForTesting
  double rise(String id) => _buildings[id]!.rise;

  /// A floor's height in a picture of [size]: full where [floorCap] floors
  /// fit beneath the clear sky, less where they do not.
  static double floorHeight(Size size) => min(
    fullFloorHeight,
    max(size.height - _streetHeight - _skyClearance, 0) / floorCap,
  );

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_buildings);
    _buildings.clear();
    for (final member in members) {
      _buildings[member.id] = (kept.remove(member.id) ?? _newBuilding())
        ..member = member;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
  }

  _Building _newBuilding() => _Building([
    for (var k = 0; k < _patternLength; k++) _random.nextDouble() < _litShare,
  ]);

  @override
  void hover(String? id) {}

  @override
  void answer(String id) {
    final building = _buildings[id];
    if (building == null || building.floors >= floorCap) return;
    building
      ..floors += 1
      ..rise = 0;
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    for (final building in _buildings.values) {
      building.rise = min(1, building.rise + seconds * _riseSpeed);
    }
  }

  /// Where session [id]'s building stands in a picture of [size].
  @visibleForTesting
  Rect bodyRect(String id, Size size) =>
      _body(_buildings[id]!, _lotOf(_indexOf(id), size));

  /// Where window [w] of floor [floor] of session [id]'s building sits, or
  /// null where there is no room for it.
  @visibleForTesting
  Rect? windowRect(String id, int floor, int w, Size size) =>
      _window(_buildings[id]!, _lotOf(_indexOf(id), size), floor, w);

  int _indexOf(String id) => _buildings.keys.toList().indexOf(id);

  /// Each building's lot: an even share of the width, up to [maxLot].
  double _lotWidth(Size size) =>
      min(size.width / max(_buildings.length, 1), maxLot);

  /// Where the street begins: centred, once the lots stop filling the
  /// pane.
  double _streetStart(Size size) =>
      (size.width - _lotWidth(size) * _buildings.length) / 2;

  _Lot _lotOf(int index, Size size) {
    final lot = _lotWidth(size);
    return _Lot(
      left: _streetStart(size) + index * lot + _lotMargin,
      width: max(lot - 2 * _lotMargin, 0),
      street: size.height - _streetHeight,
      floor: floorHeight(size),
    );
  }

  /// The building's walls, the newest floor counted as far as it has risen.
  static Rect _body(_Building building, _Lot at) {
    final height = (building.floors - 1 + building.rise) * at.floor;
    return Rect.fromLTWH(at.left, at.street - height, at.width, height);
  }

  /// Window [w] of floor [f]. The newest floor's windows rise with it, out
  /// of the floor below, so they never hang above the roof.
  static Rect? _window(_Building building, _Lot at, int f, int w) {
    final side = max(min(_windowSize, at.floor - _windowTop), 0.0);
    final spacing = (at.width - 2 * _windowInset) / _windowsPerFloor;
    if (side == 0 || spacing < side) return null;
    final sinking = f == building.floors - 1
        ? (1 - building.rise) * at.floor
        : 0;
    return Rect.fromLTWH(
      at.left + _windowInset + w * spacing,
      at.street - (f + 1) * at.floor + _windowTop + sinking,
      side,
      side,
    );
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    _paintSky(canvas, size, palette);
    for (final (index, building) in _buildings.values.indexed) {
      _paintBuilding(canvas, building, _lotOf(index, size), palette);
    }
    final street = size.height - _streetHeight;
    final asphalt = Color.lerp(palette.background, _black, _streetShade)!;
    canvas.drawRect(
      Rect.fromLTWH(0, street, size.width, _streetHeight),
      _paint(asphalt),
    );
    final lot = _lotWidth(size);
    final start = _streetStart(size);
    for (final (index, building) in _buildings.values.indexed) {
      _paintName(canvas, building, start + index * lot, lot, size, palette);
    }
  }

  Paint _paint(Color color) => _brush
    ..color = color
    ..style = PaintingStyle.fill
    ..strokeWidth = 1
    ..shader = null
    ..maskFilter = null;

  /// The night sky — darkest overhead — its stars, and a crescent moon.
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
    _paintStars(canvas, size, palette);
    final moon = Offset(size.width - _moonInsetX, _moonY);
    canvas
      ..drawCircle(moon, _moonRadius, _paint(palette.foreground))
      ..drawCircle(
        moon + _moonShadow,
        _moonShadowRadius,
        _paint(palette.background),
      );
  }

  void _paintStars(Canvas canvas, Size size, LinkPalette palette) {
    for (final star in _stars) {
      final twinkle = sin(_clock * _twinkleSpeed + star.phase);
      canvas.drawCircle(
        Offset(star.at.dx * size.width, star.at.dy * size.height),
        _starRadius,
        _paint(
          palette.foreground.withValues(
            alpha: _starAlpha + _starTwinkle * twinkle,
          ),
        ),
      );
    }
  }

  /// The walls, then the state: a failed building dark in its flickering
  /// outline, the rest lit, and a blocked one's beacon blinking on the roof.
  void _paintBuilding(
    Canvas canvas,
    _Building building,
    _Lot at,
    LinkPalette palette,
  ) {
    final body = _body(building, at);
    final walls = Color.lerp(
      palette.background,
      palette.foreground,
      _buildingTint,
    )!;
    canvas.drawRect(body, _paint(walls));
    final state = building.member.state;
    if (state == ProgramState.error) {
      _paintOutline(canvas, body, palette);
      return;
    }
    _paintWindows(canvas, building, at, palette);
    if (state == ProgramState.blocked && _clock % 1 < _blinkOn) {
      _paintBeacon(
        canvas,
        Offset(body.center.dx, body.top - _beaconLift),
        palette.blocked,
      );
    }
  }

  void _paintOutline(Canvas canvas, Rect body, LinkPalette palette) {
    final dim = _flicker.nextDouble() < _outlineFlickerChance;
    final alpha = dim ? _outlineFlickerAlpha : _outlineAlpha;
    canvas.drawRect(
      body.deflate(.5),
      _paint(palette.error.withValues(alpha: alpha))
        ..style = PaintingStyle.stroke,
    );
  }

  void _paintWindows(
    Canvas canvas,
    _Building building,
    _Lot at,
    LinkPalette palette,
  ) {
    for (var f = 0; f < building.floors; f++) {
      for (var w = 0; w < _windowsPerFloor; w++) {
        final window = _window(building, at, f, w);
        if (window == null) return;
        final light = _windowLight(building, f, w, palette);
        if (light != null) canvas.drawRect(window, _paint(light));
      }
    }
  }

  /// The light in window [w] of floor [f], or null where it is dark: the
  /// newest floor flashes white as it rises, a working building runs a
  /// light along its top floor, the rest follow the building's pattern.
  Color? _windowLight(_Building building, int f, int w, LinkPalette palette) {
    final top = f == building.floors - 1;
    if (top && building.rise < 1) {
      return palette.foreground.withValues(alpha: building.rise);
    }
    if (top && building.member.state == ProgramState.working) {
      final lit = ((_clock * _chaseSpeed).floor() + w) % _windowsPerFloor == 0;
      return palette.working.withValues(alpha: lit ? 1 : _chaseDimAlpha);
    }
    if (!building.pattern[(f * _windowsPerFloor + w) % _patternLength]) {
      return null;
    }
    final done = building.member.state == ProgramState.done;
    return _lamplight(
      palette,
    ).withValues(alpha: done ? _doneLitAlpha : _litAlpha);
  }

  /// A lamp's warm glow: the theme's yellow, softened toward the text so
  /// it stays apart from a blocked building's beacon.
  static Color _lamplight(LinkPalette palette) =>
      Color.lerp(palette.blocked, palette.foreground, _lampSoftening)!;

  void _paintBeacon(Canvas canvas, Offset at, Color color) {
    canvas
      ..drawCircle(
        at,
        _beaconGlowRadius,
        _paint(color.withValues(alpha: _beaconGlowAlpha))
          ..maskFilter = const MaskFilter.blur(
            BlurStyle.normal,
            _beaconGlowBlur,
          ),
      )
      ..drawCircle(at, _beaconRadius, _paint(color));
  }

  /// The building's name on the street beneath it.
  void _paintName(
    Canvas canvas,
    _Building building,
    double left,
    double lot,
    Size size,
    LinkPalette palette,
  ) {
    final label = building.label.of(
      building.member.name,
      linkNameStyle(building.member.state, palette, fontSize: _labelFontSize),
      max(lot - 2 * _lotMargin + _labelOverhang, 1),
    );
    label.paint(
      canvas,
      Offset(
        left + (lot - label.width) / 2,
        size.height - _labelBottomInset - label.height,
      ),
    );
  }

  /// The building whose lot runs beneath [point]; nothing on the empty
  /// ground either side of a short street.
  @override
  String? memberAt(Offset point, Size size) {
    final lot = _lotWidth(size);
    final along = point.dx - _streetStart(size);
    final offStreet = along < 0 || along >= lot * _buildings.length;
    if (_buildings.isEmpty || offStreet) return null;
    final index = (along / lot).floor().clamp(0, _buildings.length - 1);
    return _buildings.keys.elementAt(index);
  }

  @override
  void dispose() {
    for (final building in _buildings.values) {
      building.label.dispose();
    }
    _buildings.clear();
  }
}

/// One session's building. A buffer: its state is what it is for.
class _Building {
  _Building(this.pattern);

  late LinkMember member;

  /// Which windows are lit, floor by floor, repeating.
  final List<bool> pattern;

  int floors = 1;

  /// How far the newest floor has risen in, from 0 to 1.
  double rise = 1;

  final label = LinkLabel();
}

/// Where one building stands: its lot's left edge and width, the street's
/// line, and a floor's height.
class _Lot {
  const _Lot({
    required this.left,
    required this.width,
    required this.street,
    required this.floor,
  });

  final double left;
  final double width;
  final double street;
  final double floor;
}

/// A star: where it sits, as shares of the picture's width and height, and
/// where its twinkle starts.
class _Star {
  const _Star(this.at, this.phase);

  final Offset at;
  final double phase;
}
