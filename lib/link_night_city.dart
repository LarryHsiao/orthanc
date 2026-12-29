import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A city at night, built as it goes: each session is a building on one
/// street, and each answer is a floor a crane sets on its roof.
///
/// A working building is a site — scaffold round a floor still to come, a
/// crane swinging its hook above. A blocked one's crane stands still and
/// turns the blocked colour, a warning lamp blinking at its jib's tip and a
/// flag on the roof. A finished building's crane is gone and its roof edge
/// lit; an idle one is a plain dim block of flats; a failed one goes dark
/// inside a flickering outline and smokes.
///
/// Every building starts [startFloors] high, so each floor above that is an
/// answer the session gave. There is no top floor: as the tallest building
/// grows, the whole street is drawn smaller.
class NightCity implements LinkDisplay {
  NightCity({Random? random})
    : _random = random ?? Random(),
      _flicker = Random();

  /// How many floors a new building stands.
  static const startFloors = 3;

  /// A floor's height where the pane has room for it.
  static const fullFloorHeight = 11.0;

  /// The street is drawn small enough for at least this many floors, so a
  /// young city is not a row of towers.
  static const minScaleFloors = 12;

  static const _streetHeight = 22.0;

  /// Sky kept clear above the tallest building, for its roof and crane.
  static const _skyClearance = 46.0;

  /// The widest a building's lot grows, so a few sessions in a wide pane
  /// stand as buildings rather than slabs.
  static const maxLot = 88.0;

  static const _lotMargin = 5.0;

  /// A building fills between this share of its lot and all of it.
  static const _narrowestShare = .72;

  static const _windowSize = 4.0;
  static const _windowInset = 3.0;
  static const _windowTop = 2.0;
  static const _windowPitch = 7.0;
  static const _minWindowsPerFloor = 2;

  /// A window smaller than this is not drawn.
  static const _minWindow = 1.5;

  /// How many window lights a building's pattern holds before it repeats,
  /// and how far apart floors read it.
  static const _patternLength = 60;
  static const _patternStride = 7;

  static const _litShare = .65;
  static const _workingLitAlpha = .6;
  static const _blockedLitAlpha = .55;
  static const _idleLitAlpha = .28;
  static const _doneLitAlpha = .95;

  /// How far a finished building's lamps are whitened.
  static const _doneWhitening = .2;

  /// How far a lamp's yellow is softened toward the text colour.
  static const _lampSoftening = .3;

  static const _newWindowAlpha = .95;

  /// How long the crane takes to set a floor down, in seconds.
  static const _carrySeconds = .9;

  /// How fast a landed floor's windows light, left to right, in floors
  /// per second.
  static const _lightingSpeed = 1.6;

  /// How fast a crane is put up or taken down, as a share per second.
  static const _craneSpeed = 4.0;

  /// The crane's mast rises at least this far above the roof, or this many
  /// floors where floors are tall.
  static const _craneMinHeight = 26.0;
  static const _craneFloors = 3.2;

  /// Where the mast stands, as a share of the building's width from its
  /// left wall, and how far the jib reaches out past that wall.
  static const _mastAt = .78;
  static const _jibReach = .1;
  static const _counterJib = 10.0;
  static const _mastHalfWidth = 2.0;
  static const _latticeStep = 5.0;
  static const _jibPeak = 6.0;
  static const _craneAlpha = .85;

  /// How the trolley runs along the jib while the site works: about the
  /// middle, this far either way, at this speed.
  static const _trolleySwing = .42;
  static const _trolleySpeed = .7;

  /// Where the trolley waits while it sets a floor down.
  static const _trolleyCarrying = .35;
  static const _trolleyEasing = 6.0;

  static const _hookSway = 2.5;
  static const _hookSwaySpeed = 1.7;
  static const _cableLength = 10.0;
  static const _cableBob = 3.0;
  static const _cableBobSpeed = .9;
  static const _beamWidth = 12.0;

  /// A carried floor starts this far below the jib.
  static const _carryStart = 8.0;

  static const _scaffoldAlpha = .55;
  static const _dash = 2.0;

  static const _warningRadius = 4.5;
  static const _warningGlowBlur = 8.0;
  static const _warningOffAlpha = .35;
  static const _flagPole = 14.0;
  static const _flagLength = 8.0;
  static const _flagInset = 3.0;

  /// The share of each second a blocked crane's lamp shows.
  static const _blinkOn = .6;

  static const _roofStrip = 1.5;
  static const _roofStripBlur = 4.0;

  /// A finished roof lights once its crane is mostly gone.
  static const _roofLitBelowCrane = .5;

  static const _ledge = 2.0;
  static const _stepHeight = 5.0;
  static const _stepShare = .6;
  static const _peakHeight = 10.0;
  static const _peakShare = .3;
  static const _tankWidth = 7.0;
  static const _tankHeight = 6.0;
  static const _tankLegs = 3.0;
  static const _tankAt = .15;
  static const _antennaHeight = 14.0;
  static const _antennaAt = .3;
  static const _antennaLight = 1.3;
  static const _antennaBlinkSpeed = 3.0;

  static const _smokePerSecond = 9.0;
  static const _smokeLife = 1.6;
  static const _smokeRise = 30.0;
  static const _smokeRadius = 2.0;
  static const _smokeSpread = 5.0;
  static const _smokeAlpha = .35;

  static const _popSeconds = 1.1;
  static const _popRadius = 4.0;
  static const _popGrowth = 16.0;
  static const _popLift = 16.0;
  static const _popFontSize = 11.0;

  static const _starCount = 70;

  /// The share of the sky, from the top, the stars are scattered in.
  static const _starBand = .45;
  static const _starRadius = .7;
  static const _starAlpha = .4;
  static const _starTwinkle = .3;
  static const _twinkleSpeed = 2.0;

  static const _moonInsetX = 60.0;
  static const _moonY = 34.0;
  static const _moonRadius = 12.0;
  static const _moonShadow = Offset(5, -4);
  static const _moonShadowRadius = 10.5;

  static const _skyTint = .3;
  static const _black = Color(0xFF000000);
  static const _buildingTint = .075;
  static const _idleBuildingTint = .05;
  static const _roofTint = .1;
  static const _darkRoofTint = .04;
  static const _darkShade = .2;
  static const _carriedTint = .14;
  static const _carriedEdgeAlpha = .6;
  static const _hoverAlpha = .35;
  static const _streetShade = .4;
  static const _outlineAlpha = .75;
  static const _outlineFlickerAlpha = .2;
  static const _outlineFlickerChance = .2;

  static const _labelFontSize = 10.0;

  /// A lot at least this wide also names its building's floor count.
  static const _floorCountLot = 58.0;

  /// How far a name may run past its building's lot.
  static const _labelOverhang = 4.0;
  static const _labelBottomInset = 5.0;

  final Random _random;

  /// For flicker and smoke only, so a repaint never shifts the [_random]
  /// sequence that lays out the stars and the buildings.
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
  final _pop = LinkLabel();
  String? _hovered;
  double _clock = 0;

  /// The members in the order they were last synced.
  List<LinkMember> get members => [for (final b in _buildings.values) b.member];

  /// How many floors session [id]'s building stands, the one on the hook
  /// counted.
  @visibleForTesting
  int floors(String id) => _buildings[id]!.floors;

  /// How far the crane has set session [id]'s newest floor down, from 0
  /// as it is picked up to 1 once it stands on the roof.
  @visibleForTesting
  double carry(String id) => _buildings[id]!.carry;

  /// How far session [id]'s crane stands, from 0 when it is gone to 1.
  @visibleForTesting
  double crane(String id) => _buildings[id]!.crane;

  /// A floor's height in a picture of [size] whose tallest building stands
  /// [tallest] floors: full where they fit beneath the clear sky, less
  /// where they do not.
  static double floorHeight(Size size, int tallest) => min(
    fullFloorHeight,
    max(size.height - _streetHeight - _skyClearance, 0) /
        max(tallest, minScaleFloors),
  );

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_buildings);
    _buildings.clear();
    for (final member in members) {
      _buildings[member.id] = (kept.remove(member.id) ?? _newBuilding(member))
        ..member = member;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
  }

  _Building _newBuilding(LinkMember member) => _Building(
    pattern: [
      for (var k = 0; k < _patternLength; k++) _random.nextDouble() < _litShare,
    ],
    roof: _Roof.values[_random.nextInt(_Roof.values.length)],
    share: _narrowestShare + _random.nextDouble() * (1 - _narrowestShare),
    phase: _random.nextDouble() * 2 * pi,
    crane: _wantsCrane(member.state) ? 1 : 0,
  );

  static bool _wantsCrane(ProgramState state) =>
      state == ProgramState.working || state == ProgramState.blocked;

  @override
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    final building = _buildings[id];
    if (building == null) return;
    building
      ..floors += 1
      ..carry = 0
      ..lighting = 0;
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    for (final building in _buildings.values) {
      _advance(building, seconds);
    }
  }

  void _advance(_Building building, double seconds) {
    if (building.carry < 1) {
      building.carry = min(1, building.carry + seconds / _carrySeconds);
      if (building.carry == 1) building.pops.add(0);
    } else {
      building.lighting = min(1, building.lighting + seconds * _lightingSpeed);
    }
    final state = building.member.state;
    final wanted = _wantsCrane(state) || building.carry < 1 ? 1.0 : 0.0;
    building.crane += (wanted - building.crane) * min(1, seconds * _craneSpeed);
    if (building.carry < 1) {
      building.trolley +=
          (_trolleyCarrying - building.trolley) *
          min(1, seconds * _trolleyEasing);
    } else if (state == ProgramState.working) {
      building.trolley =
          .5 + _trolleySwing * sin(_clock * _trolleySpeed + building.phase);
    }
    for (var k = 0; k < building.pops.length; k++) {
      building.pops[k] += seconds / _popSeconds;
    }
    building.pops.removeWhere((t) => t >= 1);
    _advanceSmoke(building, seconds, smoking: state == ProgramState.error);
  }

  void _advanceSmoke(
    _Building building,
    double seconds, {
    required bool smoking,
  }) {
    for (final puff in building.smoke) {
      puff.age += seconds / _smokeLife;
    }
    building.smoke.removeWhere((puff) => puff.age >= 1);
    if (!smoking) return;
    building.smokeDue += seconds * _smokePerSecond;
    while (building.smokeDue >= 1) {
      building.smokeDue -= 1;
      building.smoke.add(_Puff(.3 + _flicker.nextDouble() * .4));
    }
  }

  /// Where session [id]'s building stands in a picture of [size], the
  /// floor still on the hook left out.
  @visibleForTesting
  Rect bodyRect(String id, Size size) {
    final building = _buildings[id]!;
    return _body(building, _lotOf(_indexOf(id), building, size));
  }

  /// Where window [w] of floor [floor] of session [id]'s building sits, or
  /// null where there is no room for it or the floor is still on the hook.
  @visibleForTesting
  Rect? windowRect(String id, int floor, int w, Size size) {
    final building = _buildings[id]!;
    if (floor >= _standing(building)) return null;
    final windows = _windows(_lotOf(_indexOf(id), building, size), floor);
    return w < windows.length ? windows[w] : null;
  }

  int _indexOf(String id) => _buildings.keys.toList().indexOf(id);

  int get _tallest =>
      _buildings.values.fold(0, (tallest, b) => max(tallest, b.floors));

  /// Each building's lot: an even share of the width, up to [maxLot].
  double _lotWidth(Size size) =>
      min(size.width / max(_buildings.length, 1), maxLot);

  /// Where the street begins: centred, once the lots stop filling the
  /// pane.
  double _streetStart(Size size) =>
      (size.width - _lotWidth(size) * _buildings.length) / 2;

  _Lot _lotOf(int index, _Building building, Size size) {
    final lot = _lotWidth(size);
    final width = max(lot - 2 * _lotMargin, 0) * building.share;
    return _Lot(
      left: _streetStart(size) + index * lot + (lot - width) / 2,
      width: width,
      street: size.height - _streetHeight,
      floor: floorHeight(size, _tallest),
    );
  }

  /// How many floors stand on the street: all but one still on the hook.
  static int _standing(_Building building) =>
      building.carry < 1 ? building.floors - 1 : building.floors;

  static Rect _body(_Building building, _Lot at) {
    final height = _standing(building) * at.floor;
    return Rect.fromLTWH(at.left, at.street - height, at.width, height);
  }

  /// The windows of floor [f], left to right; none where they would not
  /// show.
  static List<Rect> _windows(_Lot at, int f) {
    final side = min(_windowSize, at.floor - _windowTop - 1);
    if (side < _minWindow) return const [];
    final count = max(
      _minWindowsPerFloor,
      ((at.width - 2 * _windowInset) / _windowPitch).floor(),
    );
    final spacing = (at.width - 2 * _windowInset) / count;
    if (spacing < side) return const [];
    final top = at.street - (f + 1) * at.floor + _windowTop;
    return [
      for (var w = 0; w < count; w++)
        Rect.fromLTWH(
          at.left + _windowInset + w * spacing + (spacing - side) / 2,
          top,
          side,
          side,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    _paintSky(canvas, size, palette);
    for (final (index, MapEntry(key: id, value: building))
        in _buildings.entries.indexed) {
      final at = _lotOf(index, building, size);
      _paintBuilding(canvas, building, at, palette, hovered: id == _hovered);
    }
    final street = size.height - _streetHeight;
    final asphalt = Color.lerp(palette.background, _black, _streetShade)!;
    canvas.drawRect(
      Rect.fromLTWH(0, street, size.width, _streetHeight),
      _fill(asphalt),
    );
    final lot = _lotWidth(size);
    final start = _streetStart(size);
    for (final (index, building) in _buildings.values.indexed) {
      _paintName(canvas, building, start + index * lot, lot, size, palette);
    }
  }

  Paint _fill(Color color) => _brush
    ..color = color
    ..style = PaintingStyle.fill
    ..strokeWidth = 1
    ..shader = null
    ..maskFilter = null;

  Paint _stroke(Color color) => _fill(color)..style = PaintingStyle.stroke;

  /// The night sky — darkest overhead — its stars, and a crescent moon.
  void _paintSky(Canvas canvas, Size size, LinkPalette palette) {
    final horizon = Color.lerp(palette.background, palette.idle, _skyTint)!;
    final sky = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
      palette.background,
      horizon,
    ]);
    canvas.drawRect(
      Offset.zero & size,
      _fill(palette.background)..shader = sky,
    );
    _brush.shader = null;
    sky.dispose();
    for (final star in _stars) {
      final twinkle = sin(_clock * _twinkleSpeed + star.phase);
      canvas.drawCircle(
        Offset(star.at.dx * size.width, star.at.dy * size.height),
        _starRadius,
        _fill(
          palette.foreground.withValues(
            alpha: _starAlpha + _starTwinkle * twinkle,
          ),
        ),
      );
    }
    final moon = Offset(size.width - _moonInsetX, _moonY);
    canvas
      ..drawCircle(moon, _moonRadius, _fill(palette.foreground))
      ..drawCircle(
        moon + _moonShadow,
        _moonShadowRadius,
        _fill(palette.background),
      );
  }

  void _paintBuilding(
    Canvas canvas,
    _Building building,
    _Lot at,
    LinkPalette palette, {
    required bool hovered,
  }) {
    final body = _body(building, at);
    final state = building.member.state;
    final failed = state == ProgramState.error;
    _paintRoof(canvas, building, body, palette, dark: failed);
    final walls = failed
        ? Color.lerp(palette.background, _black, _darkShade)!
        : Color.lerp(
            palette.background,
            palette.foreground,
            state == ProgramState.idle ? _idleBuildingTint : _buildingTint,
          )!;
    canvas.drawRect(body, _fill(walls));
    if (hovered) {
      canvas.drawRect(
        body.inflate(.5),
        _stroke(palette.foreground.withValues(alpha: _hoverAlpha)),
      );
    }
    if (failed) {
      _paintOutline(canvas, body, palette);
    } else {
      _paintWindows(canvas, building, at, palette);
    }
    if (state == ProgramState.done && building.crane < _roofLitBelowCrane) {
      _paintRoofStrip(canvas, body, palette);
    }
    _paintCrane(canvas, building, body, at, palette);
    _paintSmoke(canvas, building, body, palette);
    _paintPops(canvas, building, body, palette);
  }

  void _paintRoof(
    Canvas canvas,
    _Building building,
    Rect body,
    LinkPalette palette, {
    required bool dark,
  }) {
    final color = Color.lerp(
      palette.background,
      palette.foreground,
      dark ? _darkRoofTint : _roofTint,
    )!;
    final Rect(:left, :top, :width) = body;
    switch (building.roof) {
      case _Roof.flat:
        canvas.drawRect(
          Rect.fromLTWH(left - 1, top - _ledge, width + 2, _ledge),
          _fill(color),
        );
      case _Roof.step:
        final step = width * _stepShare;
        canvas.drawRect(
          Rect.fromLTWH(
            left + (width - step) / 2,
            top - _stepHeight,
            step,
            _stepHeight,
          ),
          _fill(color),
        );
      case _Roof.peak:
        canvas.drawPath(
          Path()
            ..moveTo(left, top)
            ..lineTo(
              left + width / 2,
              top - min(_peakHeight, width * _peakShare),
            )
            ..lineTo(left + width, top)
            ..close(),
          _fill(color),
        );
      case _Roof.tank:
        final x = left + width * _tankAt;
        canvas
          ..drawRect(
            Rect.fromLTWH(
              x,
              top - _tankLegs - _tankHeight,
              _tankWidth,
              _tankHeight,
            ),
            _fill(color),
          )
          ..drawLine(
            Offset(x + 1, top - _tankLegs),
            Offset(x + 1, top),
            _stroke(color),
          )
          ..drawLine(
            Offset(x + _tankWidth - 1, top - _tankLegs),
            Offset(x + _tankWidth - 1, top),
            _stroke(color),
          );
      case _Roof.antenna:
        final x = left + width * _antennaAt;
        final tip = Offset(x, top - _antennaHeight);
        canvas.drawLine(Offset(x, top), tip, _stroke(color));
        if (!dark) {
          final blink = sin(_clock * _antennaBlinkSpeed + building.phase);
          canvas.drawCircle(
            tip,
            _antennaLight,
            _fill(palette.foreground.withValues(alpha: .5 + .5 * blink)),
          );
        }
    }
  }

  void _paintOutline(Canvas canvas, Rect body, LinkPalette palette) {
    final dim = _flicker.nextDouble() < _outlineFlickerChance;
    canvas.drawRect(
      body.deflate(.5),
      _stroke(
        palette.error.withValues(
          alpha: dim ? _outlineFlickerAlpha : _outlineAlpha,
        ),
      ),
    );
  }

  void _paintWindows(
    Canvas canvas,
    _Building building,
    _Lot at,
    LinkPalette palette,
  ) {
    final standing = _standing(building);
    final lamp = _lampFor(building.member.state, palette);
    for (var f = 0; f < standing; f++) {
      final windows = _windows(at, f);
      if (windows.isEmpty) return;
      final lighting = f == building.floors - 1 && building.lighting < 1;
      for (final (w, window) in windows.indexed) {
        final Color? light;
        if (lighting) {
          light = w / windows.length < building.lighting
              ? palette.foreground.withValues(alpha: _newWindowAlpha)
              : null;
        } else {
          final lit =
              building.pattern[(f * _patternStride + w) % _patternLength];
          light = lit ? lamp : null;
        }
        if (light != null) canvas.drawRect(window, _fill(light));
      }
    }
  }

  /// The lamplight in a building's windows: brightest once it is done,
  /// dimmest while it idles.
  static Color _lampFor(ProgramState state, LinkPalette palette) {
    final lamp = Color.lerp(
      palette.blocked,
      palette.foreground,
      _lampSoftening,
    )!;
    return switch (state) {
      ProgramState.done => Color.lerp(
        lamp,
        palette.foreground,
        _doneWhitening,
      )!.withValues(alpha: _doneLitAlpha),
      ProgramState.working => lamp.withValues(alpha: _workingLitAlpha),
      ProgramState.blocked => lamp.withValues(alpha: _blockedLitAlpha),
      ProgramState.idle ||
      ProgramState.error => lamp.withValues(alpha: _idleLitAlpha),
    };
  }

  void _paintRoofStrip(Canvas canvas, Rect body, LinkPalette palette) {
    final strip = Rect.fromLTWH(
      body.left,
      body.top - _roofStrip,
      body.width,
      _roofStrip,
    );
    canvas
      ..drawRect(
        strip,
        _fill(
          palette.done,
        )..maskFilter = const MaskFilter.blur(BlurStyle.normal, _roofStripBlur),
      )
      ..drawRect(strip, _fill(palette.done));
  }

  /// The crane over a working or blocked site, or one setting a floor
  /// down: its mast, its jib, and from its trolley either the floor on its
  /// way down or a hook with a beam; scaffold round the floor to come; and
  /// while blocked, a warning lamp and a flag.
  void _paintCrane(
    Canvas canvas,
    _Building building,
    Rect body,
    _Lot at,
    LinkPalette palette,
  ) {
    final shown = building.crane;
    if (shown <= .01) return;
    final blocked = building.member.state == ProgramState.blocked;
    final tone = blocked ? palette.blocked : palette.working;
    final color = tone.withValues(alpha: _craneAlpha * shown);
    final mast = body.left + body.width * _mastAt;
    final top = body.top - max(_craneMinHeight, at.floor * _craneFloors);
    final jibStart = body.left - body.width * _jibReach;
    final jibEnd = mast + _counterJib;
    final lattice = Path()
      ..moveTo(mast - _mastHalfWidth, body.top)
      ..lineTo(mast - _mastHalfWidth, top)
      ..moveTo(mast + _mastHalfWidth, body.top)
      ..lineTo(mast + _mastHalfWidth, top);
    for (var y = body.top; y > top; y -= _latticeStep) {
      lattice
        ..moveTo(mast - _mastHalfWidth, y)
        ..lineTo(mast + _mastHalfWidth, max(y - _latticeStep, top));
    }
    lattice
      ..moveTo(jibStart, top)
      ..lineTo(jibEnd, top)
      ..moveTo(jibStart + 4, top)
      ..lineTo(mast, top - _jibPeak)
      ..lineTo(jibEnd, top)
      ..moveTo(mast, top)
      ..lineTo(mast, top - _jibPeak);
    canvas
      ..drawPath(lattice, _stroke(color))
      ..drawRect(Rect.fromLTWH(jibEnd - 5, top, 5, 4), _fill(color));
    final trolley =
        jibStart + 6 + (mast - 8 - jibStart) * building.trolley.clamp(0.0, 1.0);
    canvas.drawRect(Rect.fromLTWH(trolley - 2, top, 4, 2), _fill(color));
    final cableTop = Offset(trolley, top + 2);
    if (building.carry < 1) {
      final from = top + _carryStart;
      final to = body.top - at.floor;
      final y = from + (to - from) * building.carry * building.carry;
      canvas.drawLine(cableTop, Offset(trolley, y), _stroke(color));
      final floor = Rect.fromLTWH(body.left, y, body.width, at.floor);
      canvas
        ..drawRect(
          floor,
          _fill(
            Color.lerp(
              palette.background,
              palette.foreground,
              _carriedTint,
            )!.withValues(alpha: shown),
          ),
        )
        ..drawRect(
          floor.deflate(.5),
          _stroke(
            palette.foreground.withValues(alpha: _carriedEdgeAlpha * shown),
          ),
        );
    } else {
      final sway = blocked
          ? 0.0
          : _hookSway * sin(_clock * _hookSwaySpeed + building.phase);
      final length =
          _cableLength +
          (blocked
              ? 0
              : _cableBob * sin(_clock * _cableBobSpeed + building.phase));
      final hook = cableTop + Offset(sway, length);
      canvas
        ..drawLine(cableTop, hook, _stroke(color))
        ..drawRect(
          Rect.fromLTWH(hook.dx - _beamWidth / 2, hook.dy, _beamWidth, 2),
          _fill(color),
        );
      _paintScaffold(
        canvas,
        body,
        at.floor,
        tone.withValues(alpha: _scaffoldAlpha * shown),
      );
    }
    if (blocked) {
      _paintWarning(canvas, Offset(jibStart + 3, top + 4), body, palette);
    }
  }

  /// Dashed walls of the floor to come on [body]'s roof, and a pole up
  /// either side.
  void _paintScaffold(Canvas canvas, Rect body, double floor, Color color) {
    final next = Rect.fromLTWH(
      body.left,
      body.top - floor,
      body.width,
      floor,
    ).deflate(.5);
    final dashes = Path();
    void dashed(Offset from, Offset to) {
      final length = (to - from).distance;
      if (length == 0) return;
      final step = (to - from) / length;
      for (var d = 0.0; d < length; d += 2 * _dash) {
        dashes
          ..moveTo(from.dx + step.dx * d, from.dy + step.dy * d)
          ..lineTo(
            from.dx + step.dx * min(d + _dash, length),
            from.dy + step.dy * min(d + _dash, length),
          );
      }
    }

    dashed(next.topLeft, next.topRight);
    dashed(next.topRight, next.bottomRight);
    dashed(next.topLeft, next.bottomLeft);
    for (final x in [body.left - 1.5, body.right + 1.5]) {
      dashes
        ..moveTo(x, min(body.top + floor, body.bottom))
        ..lineTo(x, body.top - floor);
    }
    canvas.drawPath(dashes, _stroke(color));
  }

  void _paintWarning(
    Canvas canvas,
    Offset lamp,
    Rect body,
    LinkPalette palette,
  ) {
    final on = _clock % 1 < _blinkOn;
    if (on) {
      canvas.drawCircle(
        lamp,
        _warningRadius,
        _fill(palette.blocked)
          ..maskFilter = const MaskFilter.blur(
            BlurStyle.normal,
            _warningGlowBlur,
          ),
      );
    }
    canvas.drawCircle(
      lamp,
      _warningRadius,
      _fill(
        on
            ? palette.blocked
            : palette.blocked.withValues(alpha: _warningOffAlpha),
      ),
    );
    final pole = body.left + _flagInset;
    final peak = body.top - _flagPole;
    canvas
      ..drawLine(
        Offset(pole, body.top),
        Offset(pole, peak),
        _stroke(palette.blocked),
      )
      ..drawPath(
        Path()
          ..moveTo(pole, peak)
          ..lineTo(pole + _flagLength, peak + 3)
          ..lineTo(pole, peak + 6)
          ..close(),
        _fill(palette.blocked),
      );
  }

  void _paintSmoke(
    Canvas canvas,
    _Building building,
    Rect body,
    LinkPalette palette,
  ) {
    for (final puff in building.smoke) {
      final t = puff.age;
      canvas.drawCircle(
        Offset(
          body.left + body.width * puff.at + sin(t * 5) * 3,
          body.top - 2 - t * _smokeRise,
        ),
        _smokeRadius + t * _smokeSpread,
        _fill(palette.idle.withValues(alpha: _smokeAlpha * (1 - t))),
      );
    }
  }

  /// A ring and a "+1" rising off the roof as a floor lands.
  void _paintPops(
    Canvas canvas,
    _Building building,
    Rect body,
    LinkPalette palette,
  ) {
    for (final t in building.pops) {
      final fade = 1 - t;
      final at = Offset(body.center.dx, body.top);
      canvas.drawCircle(
        at,
        _popRadius + t * _popGrowth,
        _stroke(palette.done.withValues(alpha: fade)),
      );
      final text = _pop.of(
        '+1',
        TextStyle(
          fontSize: _popFontSize,
          fontWeight: FontWeight.w600,
          color: palette.foreground,
        ),
        double.infinity,
      );
      final origin =
          at + Offset(-text.width / 2, -text.height - 6 - t * _popLift);
      canvas.saveLayer(
        origin & text.size,
        Paint()..color = _black.withValues(alpha: fade),
      );
      text.paint(canvas, origin);
      canvas.restore();
    }
  }

  /// The building's name on the street beneath it, and its floor count
  /// where the lot has room.
  void _paintName(
    Canvas canvas,
    _Building building,
    double left,
    double lot,
    Size size,
    LinkPalette palette,
  ) {
    final name = building.member.name;
    final label = building.label.of(
      lot >= _floorCountLot ? '$name ${building.floors}F' : name,
      linkNameStyle(building.member.state, palette, fontSize: _labelFontSize),
      max(lot - 2 * _lotMargin + _labelOverhang, 1),
    );
    paintLinkName(
      canvas,
      label,
      Offset(
        left + (lot - label.width) / 2,
        size.height - _labelBottomInset - label.height,
      ),
      palette,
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
    _pop.dispose();
  }
}

/// What a building wears on its roof.
enum _Roof { flat, step, peak, tank, antenna }

/// One session's building. A buffer: its state is what it is for.
class _Building {
  _Building({
    required this.pattern,
    required this.roof,
    required this.share,
    required this.phase,
    required this.crane,
  });

  late LinkMember member;

  /// Which windows are lit, floor by floor, repeating.
  final List<bool> pattern;

  final _Roof roof;

  /// How much of its lot the building fills.
  final double share;

  /// Where its crane's swing and its antenna's blink start.
  final double phase;

  int floors = NightCity.startFloors;

  /// How far the newest floor has been set down, from 0 to 1.
  double carry = 1;

  /// How far along the newest floor its windows have lit, from 0 to 1.
  double lighting = 1;

  /// How far the crane stands, from 0 to 1.
  double crane;

  /// Where the trolley is along the jib, from 0 at its tip to 1 at the mast.
  double trolley = .5;

  /// How far along each "+1" is, from 0 to 1.
  final pops = <double>[];

  final smoke = <_Puff>[];

  /// How many puffs of smoke are owed, carried between frames.
  double smokeDue = 0;

  final label = LinkLabel();
}

/// A puff of smoke off a failed building: where along the roof it rose,
/// and how far through its life it is, from 0 to 1.
class _Puff {
  _Puff(this.at);

  final double at;
  double age = 0;
}

/// Where one building stands: its left wall and width, the street's line,
/// and a floor's height.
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
