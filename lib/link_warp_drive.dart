import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A ship at warp, seen from behind: each session is one engine in a row
/// across its stern, and the ship flies as fast as its engines together
/// drive it — one warp factor for each working session — the stars
/// streaming out of the point ahead longer the faster it goes.
///
/// A working engine burns; each answer flares it and kicks the ship on a
/// little, and rings of exhaust roll off it. A blocked engine is cold inside
/// a blinking ring; a finished one keeps a green pilot flame; an idle one is
/// dark; a failed one glows red and sputters sparks. Under each engine are
/// its session's name and how many answers it has finished since the pane
/// opened, drawn over the streaks.
class WarpDrive implements LinkDisplay {
  WarpDrive({Random? random})
    : _random = random ?? Random(),
      _flicker = Random() {
    _stars = [
      for (var k = 0; k < _starCount; k++) _newStar(_random.nextDouble()),
    ];
    _dust = [
      for (var k = 0; k < _dustCount; k++)
        _Dust(
          Offset(_random.nextDouble(), _random.nextDouble()),
          _dustMinSize + _random.nextDouble() * _dustSizeRange,
          _random.nextDouble() * 2 * pi,
        ),
    ];
  }

  /// How much warp an answer's kick adds, and the most kicks can add up to.
  static const kick = 1.2;
  static const _kickCap = 3.0;
  static const _kickFade = .8;

  /// How fast the ship gathers speed and loses it, as a share of the way
  /// to its target a second.
  static const _speedUp = .8;
  static const _slowDown = .4;

  static const _starCount = 160;

  /// A star rushes outward at this rate, more as the ship speeds up and as
  /// the star nears the edge.
  static const _starDrift = .04;
  static const _starRush = .05;
  static const _starNear = .3;

  /// How long a star's streak grows per warp factor, as a share of its
  /// distance out, and the longest it grows.
  static const _streakPerWarp = .03;
  static const _longestStreak = .35;
  static const _starAlpha = .8;

  /// Streaks lean toward the working cyan as the ship nears this warp.
  static const _fullWarp = 10.0;

  /// The sky's stars are flattened this much, for a pane far wider than
  /// tall.
  static const _flatten = .6;

  /// Far stars that never move, so a ship at rest still has a sky; each
  /// twinkles a little about its brightness.
  static const _dustCount = 70;
  static const _dustAlpha = .18;
  static const _dustTwinkle = .12;
  static const _dustTwinkleSpeed = 1.3;
  static const _dustMinSize = .4;
  static const _dustSizeRange = .8;

  /// A faint light at the point ahead: its reach as a share of the pane's
  /// longest side, growing with speed, and how bright it is at rest and at
  /// full warp.
  static const _haloShare = .18;
  static const _haloRestReach = .6;
  static const _haloRestAlpha = .05;
  static const _haloRise = .2;

  static const _hullInset = 20.0;
  static const _hullPerEngine = 84.0;
  static const _hullShare = .86;
  static const _hullMaxHeight = 46.0;
  static const _hullHeightShare = .26;
  static const _hullBottomInset = 30.0;
  static const _hullBevel = 18.0;
  static const _hullRaise = 10.0;

  /// The stern is lit from above: its plate runs from [_hullLight] at the
  /// top through [_hullMid] to [_hullShade] darker than the sky at its foot.
  static const _hullLight = .22;
  static const _hullMid = .12;
  static const _hullMidStop = .45;
  static const _hullShade = .25;

  /// Where the stern is widest, as a share of the way down it.
  static const _waistShare = .4;

  /// The upper deck on the stern's top: its share of the stern's width,
  /// its height, how far in its ends slope and how light it is.
  static const _deckShare = .55;
  static const _deckHeight = 7.0;
  static const _deckBevel = 8.0;
  static const _deckTint = .28;

  static const _spineAlpha = .35;
  static const _waistLineAlpha = .12;
  static const _seamAlpha = .35;
  static const _seamInset = 3.0;

  /// The shadow the stern casts beneath it.
  static const _shadowAlpha = .35;
  static const _shadowDrop = 4.0;
  static const _shadowDepth = 5.0;

  /// The point the stars stream out of, as a share of the way down to the
  /// hull.
  static const _vanishingShare = .55;

  static const _nozzleShare = .32;
  static const _minNozzle = 5.0;
  static const _maxNozzle = 13.0;

  /// A nozzle's metal ring, lit from above, round its dark bore.
  static const _nozzleRim = 3.0;
  static const _rimLight = .55;
  static const _rimShade = .4;
  static const _boreShade = .55;
  static const _hoverRing = 5.0;
  static const _hoverAlpha = .6;

  static const _fireSpeed = 4.0;
  static const _fireFlutter = .15;
  static const _fireFlutterSpeed = 30.0;
  static const _flareFade = 1.2;
  static const _flareReach = 22.0;
  static const _flareWidth = 1.5;

  /// Rings of exhaust rolling off a burning engine: how many at once, how
  /// many a second each, how far out they roll as a share of the nozzle,
  /// and how bright they start.
  static const _exhaustRings = 2;
  static const _exhaustRate = 1.25;
  static const _exhaustReach = 1.6;
  static const _exhaustAlpha = .55;
  static const _exhaustWidth = 1.5;

  static const _pilotShare = .6;
  static const _pilotStrength = .95;
  static const _pilotFlutter = .1;
  static const _pilotFlutterSpeed = 6.0;

  /// The red ember a failed engine always shows, under its sputter.
  static const _emberShare = .35;
  static const _emberStrength = .6;
  static const _blockedRimWidth = 2.0;
  static const _blockedOffAlpha = .3;
  static const _blockedBlur = 5.0;

  /// The share of each second a blocked engine's ring shows.
  static const _blinkOn = .6;

  static const _sputterChance = .5;
  static const _sputterShare = .5;
  static const _sparkChance = .3;
  static const _sparkLife = .6;
  static const _sparkSpread = 60.0;
  static const _sparkRise = 50.0;
  static const _sparkSize = 1.5;

  /// The navigation lights at either end of the stern.
  static const _navInset = 6.0;
  static const _navRadius = 1.8;
  static const _navPeriod = 1.6;
  static const _navOn = .15;
  static const _navOffAlpha = .35;

  static const _hudInset = 10.0;
  static const _hudFontSize = 16.0;
  static const _hudNoteTop = 39.0;
  static const _hudNoteFontSize = 10.0;
  static const _hudNoteAlpha = .55;

  /// The bar under the warp factor, full at [_fullWarp].
  static const _barTop = 31.0;
  static const _barWidth = 96.0;
  static const _barHeight = 3.0;
  static const _barTrackAlpha = .15;

  /// The point [share] of the way along the speed bar, at its middle.
  @visibleForTesting
  static Offset speedBarAt(double share) =>
      Offset(_hudInset + _barWidth * share, _barTop + _barHeight / 2);

  static const _labelFontSize = 10.0;

  /// A name casts a dark shadow round itself, a wide one and a tight
  /// one, so it reads over the streaks.
  static const _nameShade = Color(0xF2000000);
  static const _nameShadowWide = 4.0;
  static const _nameShadowTight = 2.0;
  static const _nameShadows = [
    Shadow(color: _nameShade, blurRadius: _nameShadowWide),
    Shadow(color: _nameShade, blurRadius: _nameShadowTight),
  ];
  static const _labelBottomInset = 6.0;

  /// An engine at least this far from the next also shows its count.
  static const _countSpacing = 58.0;

  static const _popFontSize = 11.0;
  static const _popFade = .9;
  static const _popLift = 14.0;
  static const _popGap = 14.0;

  static const _black = Color(0xFF000000);

  final Random _random;

  /// For stars reborn, flicker and sparks, so they never shift the
  /// [_random] sequence a test seeds.
  final Random _flicker;
  final _engines = <String, _Engine>{};
  late final List<_Star> _stars;
  late final List<_Dust> _dust;
  final _brush = Paint();
  final _warp = LinkLabel();
  final _firing = LinkLabel();
  final _pop = LinkLabel();
  String? _hovered;
  double _clock = 0;
  double _speed = 0;
  double _kick = 0;

  /// How fast the ship flies, in warp factors.
  @visibleForTesting
  double get speed => _speed;

  /// How many answers session [id] has finished since the pane opened.
  @visibleForTesting
  int answers(String id) => _engines[id]!.answers;

  /// How hard session [id]'s engine burns, from 0 when cold to 1.
  @visibleForTesting
  double fire(String id) => _engines[id]!.fire;

  int get _working => _engines.values
      .where((e) => e.member.state == ProgramState.working)
      .length;

  _Star _newStar(double out) => _Star(
    angle: _random.nextDouble() * 2 * pi,
    out: out,
    pace: .5 + _random.nextDouble(),
  );

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_engines);
    _engines.clear();
    for (final member in members) {
      final engine =
          kept.remove(member.id) ??
          _Engine(
            _random.nextDouble() * 2 * pi,
            fire: member.state == ProgramState.working ? 1 : 0,
          );
      _engines[member.id] = engine..member = member;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
  }

  @override
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id) {
    final engine = _engines[id];
    if (engine == null || engine.member.state == ProgramState.error) return;
    engine
      ..answers += 1
      ..flare = 1
      ..pop = 1;
    _kick = min(_kick + kick, _kickCap);
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    final target = _working + _kick;
    final rate = target > _speed ? _speedUp : _slowDown;
    _speed += (target - _speed) * min(1, seconds * rate);
    _kick = max(0, _kick - seconds * _kickFade);
    for (final star in _stars) {
      star.out +=
          seconds *
          (_starDrift + _speed * _starRush) *
          star.pace *
          (_starNear + star.out);
      if (star.out > 1.2) {
        star
          ..out = .02
          ..angle = _flicker.nextDouble() * 2 * pi;
      }
    }
    for (final engine in _engines.values) {
      final burning = engine.member.state == ProgramState.working ? 1.0 : 0.0;
      engine
        ..fire += (burning - engine.fire) * min(1, seconds * _fireSpeed)
        ..flare = max(0, engine.flare - seconds * _flareFade)
        ..pop = max(0, engine.pop - seconds * _popFade);
      for (final spark in engine.sparks) {
        spark
          ..age += seconds
          ..at += spark.velocity * seconds;
      }
      engine.sparks.removeWhere((s) => s.age >= _sparkLife);
    }
  }

  _Stern _sternIn(Size size) {
    final count = max(_engines.length, 1);
    final width = min(
      size.width * _hullShare,
      count * _hullPerEngine + 2 * _hullInset,
    );
    final height = min(_hullMaxHeight, size.height * _hullHeightShare);
    final top = size.height - _hullBottomInset - height;
    final spacing = max(width - 2 * _hullInset, 0) / count;
    return _Stern(
      rect: Rect.fromLTWH((size.width - width) / 2, top, width, height),
      spacing: spacing,
      nozzle: (spacing * _nozzleShare).clamp(_minNozzle, _maxNozzle),
    );
  }

  /// Where session [id]'s engine sits in a picture of [size].
  @visibleForTesting
  Offset engineAt(String id, Size size) {
    final stern = _sternIn(size);
    return stern.engine(_engines.keys.toList().indexOf(id));
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    canvas.drawRect(Offset.zero & size, _fill(palette.background));
    final stern = _sternIn(size);
    _paintDust(canvas, size, palette);
    _paintHalo(canvas, size, stern, palette);
    _paintStars(canvas, size, stern, palette);
    _paintHull(canvas, stern, palette);
    final engines = _engines.entries.indexed.toList();
    for (final (index, MapEntry(key: id, value: engine)) in engines) {
      final at = stern.engine(index);
      _paintEngine(canvas, engine, at, stern, palette, hovered: id == _hovered);
    }
    for (final (index, MapEntry(key: id, value: engine)) in engines) {
      final at = stern.engine(index);
      _paintName(canvas, engine, at, stern, size, palette, id == _hovered);
    }
    _paintHud(canvas, palette);
  }

  Paint _fill(Color color) => _brush
    ..color = color
    ..style = PaintingStyle.fill
    ..strokeWidth = 1
    ..shader = null
    ..maskFilter = null;

  Paint _stroke(Color color, {double width = 1}) => _fill(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  /// Fills [shape] lit from above, through [colors] at [stops] from [top]
  /// down to [bottom].
  void _fillLit(
    Canvas canvas,
    Path shape,
    double top,
    double bottom,
    List<Color> colors,
    List<double> stops,
  ) {
    final light = ui.Gradient.linear(
      Offset(0, top),
      Offset(0, bottom),
      colors,
      stops,
    );
    canvas.drawPath(shape, _fill(colors.first)..shader = light);
    _brush.shader = null;
    light.dispose();
  }

  /// The far stars that never move, twinkling.
  void _paintDust(Canvas canvas, Size size, LinkPalette palette) {
    for (final dust in _dust) {
      final alpha =
          _dustAlpha +
          _dustTwinkle * sin(_clock * _dustTwinkleSpeed + dust.phase);
      canvas.drawRect(
        Offset(dust.at.dx * size.width, dust.at.dy * size.height) &
            Size(dust.size, dust.size),
        _fill(palette.foreground.withValues(alpha: alpha)),
      );
    }
  }

  /// A faint light at the point ahead, wider and brighter as the ship
  /// speeds up.
  void _paintHalo(Canvas canvas, Size size, _Stern stern, LinkPalette palette) {
    final ahead = _ahead(size, stern);
    final warp = min(1.0, _speed / _fullWarp);
    final reach = size.longestSide * _haloShare * (_haloRestReach + warp);
    final light = ui.Gradient.radial(ahead, reach, [
      palette.working.withValues(alpha: _haloRestAlpha + _haloRise * warp),
      palette.working.withValues(alpha: 0),
    ]);
    canvas.drawCircle(ahead, reach, _fill(palette.working)..shader = light);
    _brush.shader = null;
    light.dispose();
  }

  /// The point the stars stream out of.
  Offset _ahead(Size size, _Stern stern) =>
      Offset(size.width / 2, stern.rect.top * _vanishingShare);

  /// Each star as a streak running out from the point ahead.
  void _paintStars(
    Canvas canvas,
    Size size,
    _Stern stern,
    LinkPalette palette,
  ) {
    final ahead = _ahead(size, stern);
    final reach = size.longestSide * .6;
    final streak = min(_longestStreak, .01 + _speed * _streakPerWarp);
    final color = Color.lerp(
      palette.foreground,
      palette.working,
      min(1, _speed / _fullWarp) * .5,
    )!;
    for (final star in _stars) {
      final direction = Offset(cos(star.angle), sin(star.angle) * _flatten);
      final far = star.out * reach;
      final near = max(0.0, star.out - streak * star.out * 2) * reach;
      canvas.drawLine(
        ahead + direction * near,
        ahead + direction * far + const Offset(.5, 0),
        _stroke(
          color.withValues(alpha: min(1, star.out * 1.5) * _starAlpha),
          width: .6 + star.out * 1.2,
        ),
      );
    }
  }

  /// The stern: its shadow, its plate lit from above, the deck on top, its
  /// trim and the navigation lights at either end.
  void _paintHull(Canvas canvas, _Stern stern, LinkPalette palette) {
    final Rect(:left, :top, :right, :bottom, :height) = stern.rect;
    final waist = top + height * _waistShare;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(stern.rect.center.dx, bottom + _shadowDrop),
        width: right - left,
        height: 2 * _shadowDepth,
      ),
      _fill(_black.withValues(alpha: _shadowAlpha)),
    );
    _paintPlate(canvas, stern.rect, waist, palette);
    _paintDeck(canvas, stern.rect, palette);
    _paintTrim(canvas, stern, waist, palette);
    _paintNavLights(canvas, stern.rect, waist, palette);
  }

  /// The stern's plate, lit from above.
  void _paintPlate(
    Canvas canvas,
    Rect plate,
    double waist,
    LinkPalette palette,
  ) {
    final Rect(:left, :top, :right, :bottom) = plate;
    _fillLit(
      canvas,
      Path()
        ..moveTo(left + _hullBevel, top - _hullRaise)
        ..lineTo(right - _hullBevel, top - _hullRaise)
        ..lineTo(right, waist)
        ..lineTo(right - _hullRaise, bottom)
        ..lineTo(left + _hullRaise, bottom)
        ..lineTo(left, waist)
        ..close(),
      top - _hullRaise,
      bottom,
      [
        Color.lerp(palette.background, palette.foreground, _hullLight)!,
        Color.lerp(palette.background, palette.foreground, _hullMid)!,
        Color.lerp(palette.background, _black, _hullShade)!,
      ],
      const [0, _hullMidStop, 1],
    );
  }

  /// The upper deck, a narrower plate standing on the stern's top.
  void _paintDeck(Canvas canvas, Rect plate, LinkPalette palette) {
    final width = plate.width * _deckShare;
    final left = plate.center.dx - width / 2;
    final foot = plate.top - _hullRaise;
    canvas.drawPath(
      Path()
        ..moveTo(left + _deckBevel, foot - _deckHeight)
        ..lineTo(left + width - _deckBevel, foot - _deckHeight)
        ..lineTo(left + width, foot)
        ..lineTo(left, foot)
        ..close(),
      _fill(Color.lerp(palette.background, palette.foreground, _deckTint)!),
    );
  }

  /// The lit spine along the stern's top, the line round its waist and the
  /// seams between its engines.
  void _paintTrim(
    Canvas canvas,
    _Stern stern,
    double waist,
    LinkPalette palette,
  ) {
    final Rect(:left, :top, :right, :bottom) = stern.rect;
    final spine = top - _hullRaise + .5;
    canvas
      ..drawLine(
        Offset(left + _hullBevel, spine),
        Offset(right - _hullBevel, spine),
        _stroke(palette.foreground.withValues(alpha: _spineAlpha)),
      )
      ..drawLine(
        Offset(left + _navInset / 2, waist),
        Offset(right - _navInset / 2, waist),
        _stroke(palette.foreground.withValues(alpha: _waistLineAlpha)),
      );
    final seam = _stroke(_black.withValues(alpha: _seamAlpha));
    for (var k = 1; k < _engines.length; k++) {
      final x = left + _hullInset + stern.spacing * k;
      canvas.drawLine(
        Offset(x, top - _hullRaise + _seamInset),
        Offset(x, bottom - _seamInset),
        seam,
      );
    }
  }

  void _paintNavLights(
    Canvas canvas,
    Rect plate,
    double waist,
    LinkPalette palette,
  ) {
    final on = _clock % _navPeriod < _navOn;
    for (final (x, color) in [
      (plate.left + _navInset, palette.error),
      (plate.right - _navInset, palette.done),
    ]) {
      canvas.drawCircle(
        Offset(x, waist),
        _navRadius,
        _fill(on ? color : color.withValues(alpha: _navOffAlpha)),
      );
    }
  }

  /// The warp factor over a bar that fills toward full warp, and how many
  /// engines drive it, top left.
  void _paintHud(Canvas canvas, LinkPalette palette) {
    _warp
        .of(
          'warp ${_speed.toStringAsFixed(1)}',
          TextStyle(
            fontSize: _hudFontSize,
            fontWeight: FontWeight.w700,
            color: palette.working,
          ),
          double.infinity,
        )
        .paint(canvas, const Offset(_hudInset, _hudInset));
    _paintSpeedBar(canvas, palette);
    final working = _working;
    _firing
        .of(
          '$working ${working == 1 ? 'engine' : 'engines'} firing',
          TextStyle(
            fontSize: _hudNoteFontSize,
            color: palette.foreground.withValues(alpha: _hudNoteAlpha),
          ),
          double.infinity,
        )
        .paint(canvas, const Offset(_hudInset, _hudNoteTop));
  }

  /// A bar that fills toward full warp, under the warp factor.
  void _paintSpeedBar(Canvas canvas, LinkPalette palette) {
    final bar = Rect.fromLTWH(_hudInset, _barTop, _barWidth, _barHeight);
    canvas
      ..drawRect(
        bar,
        _fill(palette.foreground.withValues(alpha: _barTrackAlpha)),
      )
      ..drawRect(
        Rect.fromLTWH(
          bar.left,
          bar.top,
          bar.width * min(1.0, _speed / _fullWarp),
          bar.height,
        ),
        _fill(palette.working),
      );
  }

  void _paintEngine(
    Canvas canvas,
    _Engine engine,
    Offset at,
    _Stern stern,
    LinkPalette palette, {
    required bool hovered,
  }) {
    final r = stern.nozzle;
    _paintNozzle(canvas, at, r, palette, hovered: hovered);
    if (engine.fire > .02) _paintBurn(canvas, engine, at, r, palette);
    if (engine.flare > 0) {
      canvas.drawCircle(
        at,
        r + 4 + (1 - engine.flare) * _flareReach,
        _stroke(
          palette.foreground.withValues(alpha: engine.flare),
          width: _flareWidth,
        ),
      );
    }
    switch (engine.member.state) {
      case ProgramState.blocked:
        _paintBlocked(canvas, at, r, palette);
      case ProgramState.done:
        _paintPilot(canvas, engine, at, r, palette);
      case ProgramState.error:
        _paintSputter(canvas, engine, at, r, palette);
      case ProgramState.idle || ProgramState.working:
        break;
    }
    for (final spark in engine.sparks) {
      canvas.drawRect(
        spark.at & const Size(_sparkSize, _sparkSize),
        _fill(palette.error.withValues(alpha: 1 - spark.age / _sparkLife)),
      );
    }
    if (engine.pop > 0) _paintPop(canvas, engine.pop, at, stern, palette);
  }

  /// A nozzle's metal ring, lit from above, round its dark bore; ringed
  /// again while hovered.
  void _paintNozzle(
    Canvas canvas,
    Offset at,
    double r,
    LinkPalette palette, {
    required bool hovered,
  }) {
    final rim = r + _nozzleRim;
    _fillLit(
      canvas,
      Path()..addOval(Rect.fromCircle(center: at, radius: rim)),
      at.dy - rim,
      at.dy + rim,
      [
        Color.lerp(palette.background, palette.foreground, _rimLight)!,
        Color.lerp(palette.background, _black, _rimShade)!,
      ],
      const [0, 1],
    );
    canvas.drawCircle(
      at,
      r,
      _fill(Color.lerp(palette.background, _black, _boreShade)!),
    );
    if (hovered) {
      canvas.drawCircle(
        at,
        r + _hoverRing,
        _stroke(palette.foreground.withValues(alpha: _hoverAlpha)),
      );
    }
  }

  /// The flame of a burning engine, and its exhaust rolling outward.
  void _paintBurn(
    Canvas canvas,
    _Engine engine,
    Offset at,
    double r,
    LinkPalette palette,
  ) {
    final flutter = sin(_clock * _fireFlutterSpeed + engine.phase);
    final fire = engine.fire * (1 - _fireFlutter + _fireFlutter * flutter);
    paintGlow(
      canvas,
      _brush,
      at,
      r * .9 * fire + engine.flare * r,
      palette.working,
      strength: fire.clamp(0.0, 1.0),
    );
    for (var k = 0; k < _exhaustRings; k++) {
      final out =
          (_clock * _exhaustRate +
              engine.phase / (2 * pi) +
              k / _exhaustRings) %
          1;
      canvas.drawCircle(
        at,
        r + _nozzleRim + out * r * _exhaustReach,
        _stroke(
          palette.working.withValues(
            alpha: (1 - out) * _exhaustAlpha * engine.fire,
          ),
          width: _exhaustWidth,
        ),
      );
    }
  }

  void _paintBlocked(Canvas canvas, Offset at, double r, LinkPalette palette) {
    final on = _clock % 1 < _blinkOn;
    final ring = _stroke(
      on
          ? palette.blocked
          : palette.blocked.withValues(alpha: _blockedOffAlpha),
      width: _blockedRimWidth,
    );
    if (on) {
      ring.maskFilter = const MaskFilter.blur(BlurStyle.normal, _blockedBlur);
      canvas.drawCircle(at, r + _nozzleRim, ring);
      ring.maskFilter = null;
    }
    canvas.drawCircle(at, r + _nozzleRim, ring);
  }

  void _paintPilot(
    Canvas canvas,
    _Engine engine,
    Offset at,
    double r,
    LinkPalette palette,
  ) {
    final flutter = sin(_clock * _pilotFlutterSpeed + engine.phase);
    paintGlow(
      canvas,
      _brush,
      at,
      r * _pilotShare * (1 - _pilotFlutter + _pilotFlutter * flutter),
      palette.done,
      strength: _pilotStrength,
    );
  }

  /// A failed engine's ember, the sputter flaring over it, and the sparks
  /// it throws.
  void _paintSputter(
    Canvas canvas,
    _Engine engine,
    Offset at,
    double r,
    LinkPalette palette,
  ) {
    paintGlow(
      canvas,
      _brush,
      at,
      r * _emberShare,
      palette.error,
      strength: _emberStrength,
    );
    if (_flicker.nextDouble() < _sputterChance) {
      paintGlow(
        canvas,
        _brush,
        at,
        r * _sputterShare * _flicker.nextDouble(),
        palette.error,
        strength: .8,
      );
    }
    if (_flicker.nextDouble() < _sparkChance) {
      engine.sparks.add(
        _Spark(
          at,
          Offset(
            (_flicker.nextDouble() - .5) * _sparkSpread,
            -_flicker.nextDouble() * _sparkRise,
          ),
        ),
      );
    }
  }

  /// A "+1" rising over the stern above an engine that just answered.
  void _paintPop(
    Canvas canvas,
    double pop,
    Offset at,
    _Stern stern,
    LinkPalette palette,
  ) {
    final text = _pop.of(
      '+1',
      TextStyle(
        fontSize: _popFontSize,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      double.infinity,
    );
    final origin = Offset(
      at.dx - text.width / 2,
      stern.rect.top - _popGap - text.height - (1 - pop) * _popLift,
    );
    canvas.saveLayer(
      origin & text.size,
      Paint()..color = _black.withValues(alpha: pop),
    );
    text.paint(canvas, origin);
    canvas.restore();
  }

  /// Session [engine]'s name under its engine, over the streaks: full
  /// bright and bold while hovered.
  void _paintName(
    Canvas canvas,
    _Engine engine,
    Offset at,
    _Stern stern,
    Size size,
    LinkPalette palette,
    bool hovered,
  ) {
    final name = engine.member.name;
    final state = engine.member.state;
    final style = linkNameStyle(
      state,
      palette,
      fontSize: _labelFontSize,
    ).copyWith(shadows: _nameShadows);
    final label = engine.label.of(
      stern.spacing >= _countSpacing ? '$name ${engine.answers}' : name,
      hovered ? _lit(style, state, palette) : style,
      max(stern.spacing, 1),
    );
    label.paint(
      canvas,
      Offset(
        at.dx - label.width / 2,
        size.height - _labelBottomInset - label.height,
      ),
    );
  }

  /// [style] lit by the pointer: bold, and a plain name at full brightness.
  TextStyle _lit(TextStyle style, ProgramState state, LinkPalette palette) =>
      style.copyWith(
        fontWeight: FontWeight.w700,
        color: switch (state) {
          ProgramState.blocked || ProgramState.error => style.color,
          _ => palette.foreground,
        },
      );

  /// The engine whose column runs beneath [point], at the stern or below.
  @override
  String? memberAt(Offset point, Size size) {
    if (_engines.isEmpty) return null;
    final stern = _sternIn(size);
    if (point.dy < stern.rect.top - _hullRaise) return null;
    final index = ((point.dx - stern.rect.left - _hullInset) / stern.spacing)
        .floor();
    if (index < 0 || index >= _engines.length) return null;
    return _engines.keys.elementAt(index);
  }

  @override
  void dispose() {
    for (final engine in _engines.values) {
      engine.label.dispose();
    }
    _engines.clear();
    _warp.dispose();
    _firing.dispose();
    _pop.dispose();
  }
}

/// One session's engine. A buffer: its state is what it is for.
class _Engine {
  _Engine(this.phase, {required this.fire});

  late LinkMember member;

  /// Where its flame's flutter starts.
  final double phase;

  /// How hard it burns, from 0 to 1.
  double fire;

  /// How freshly an answer flared it, from 1 to 0.
  double flare = 0;

  /// How freshly its "+1" rose, from 1 to 0.
  double pop = 0;

  int answers = 0;

  final sparks = <_Spark>[];

  final label = LinkLabel();
}

/// A spark thrown off a failed engine.
class _Spark {
  _Spark(this.at, this.velocity);

  Offset at;
  final Offset velocity;
  double age = 0;
}

/// A star streaming past: which way it lies from the point ahead, how far
/// out it is (0 at the point, 1 at the pane's edge), and how quickly it
/// goes.
class _Star {
  _Star({required this.angle, required this.out, required this.pace});

  double angle;
  double out;
  final double pace;
}

/// A far star that never moves: where it lies as a share of the pane, how
/// big it is, and where its twinkle starts.
class _Dust {
  const _Dust(this.at, this.size, this.phase);

  final Offset at;
  final double size;
  final double phase;
}

/// The stern in one picture: its plate, the room each engine has, and a
/// nozzle's radius.
class _Stern {
  const _Stern({
    required this.rect,
    required this.spacing,
    required this.nozzle,
  });

  final Rect rect;
  final double spacing;
  final double nozzle;

  /// Where the [index]th engine sits.
  Offset engine(int index) => Offset(
    rect.left + WarpDrive._hullInset + spacing * (index + .5),
    rect.top + rect.height / 2,
  );
}
