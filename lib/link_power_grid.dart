import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A city at night on one power grid: each session is a generator in the
/// ground under its own district, and the district lights as brightly as
/// its generator runs — so the more sessions are working, the brighter the
/// city and the warmer the glow over it.
///
/// A working generator spins fast and sends power up into its district,
/// all lit, a beacon blinking on its roof; each answer surges a wave of
/// white up its windows. A finished one turns slowly under a half-lit
/// district; an idle one stands still under a few windows. A blocked one
/// blinks a lamp while its district flickers yellow, and a failed one
/// throws sparks under a dark district. Under each generator are its
/// session's name and how many answers it has finished since the pane
/// opened.
class PowerGrid implements LinkDisplay {
  PowerGrid({Random? random})
    : _random = random ?? Random(),
      _flicker = Random();

  /// How much of a district each state lights, from 0 to 1.
  static double powerOf(ProgramState state) => switch (state) {
    ProgramState.working => 1,
    ProgramState.done => .55,
    ProgramState.blocked => .3,
    ProgramState.idle => .12,
    ProgramState.error => 0,
  };

  /// How quickly a district's lights follow its generator, as a share of
  /// the way a second.
  static const _powerFollow = 2.0;

  /// How quickly the glow over the city follows its lights.
  static const _glowFollow = 1.0;

  /// How fast each state turns its generator, in radians a second.
  static const _workingSpin = 9.0;
  static const _doneSpin = 2.0;

  static const _surgeFade = .8;
  static const _popFade = .9;

  /// The widest a district grows, however few there are.
  static const maxLot = 110.0;

  static const _groundInset = 34.0;
  static const _skyInset = 28.0;
  static const _lotInset = 4.0;
  static const _towerGap = 2.0;
  static const _minTowers = 3;
  static const _moreTowers = 3;
  static const _minTowerHeight = .3;
  static const _minTowerWidth = .5;
  static const _towerReach = .85;
  static const _towerTint = .07;
  static const _windowsPerTower = 60;

  static const _windowSize = 3.0;
  static const _windowPitchX = 6.0;
  static const _windowPitchY = 7.0;
  static const _windowAlpha = .55;
  static const _surgeAlpha = .4;
  static const _blockedDim = .35;
  static const _blockedFlutter = 9.0;
  static const _errorShade = .35;

  static const _beaconRadius = 1.6;
  static const _beaconLift = 3.0;
  static const _beaconSpeed = 3.0;
  static const _beaconOffAlpha = .3;

  static const _generatorDrop = 9.0;
  static const _generatorRadius = 6.0;
  static const _generatorWidth = 1.2;
  static const _bladeShare = .8;
  static const _idleAlpha = .5;
  static const _ringAlpha = .95;
  static const _feedSpeed = 1.2;
  static const _feedRadius = 1.4;
  static const _lampGap = 5.0;
  static const _lampRadius = 2.4;
  static const _lampBlur = 4.0;

  /// The share of each second a blocked generator's lamp shows.
  static const _blinkOn = .6;

  static const _sparkChance = .3;
  static const _sparkLife = .5;
  static const _sparkSpread = 50.0;
  static const _sparkRise = 30.0;
  static const _sparkKick = 40.0;
  static const _sparkFall = 120.0;
  static const _sparkSize = 1.5;

  static const _starCount = 50;
  static const _starRadius = .7;
  static const _starAlpha = .4;
  static const _starGlowDim = .35;
  static const _starBand = .4;

  /// The colour the city's glow tints the sky over the horizon.
  static const glow = Color(0xFFFFB050);
  static const _glowTint = .25;
  static const _horizonTint = .25;
  static const _groundShade = .35;
  static const _groundLineAlpha = .25;
  static const _hoverAlpha = .05;

  static const _hudInset = 10.0;
  static const _hudTop = 8.0;
  static const _hudLine = 16.0;
  static const _hudFontSize = 11.0;
  static const _hudNoteFontSize = 10.0;
  static const _hudNoteAlpha = .55;

  static const _labelFontSize = 10.0;
  static const _labelBottomInset = 3.0;

  /// A district at least this wide also shows its count.
  static const _countLot = 58.0;

  static const _popFontSize = 11.0;
  static const _popTop = 14.0;
  static const _popLift = 12.0;

  static const _white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF000000);

  final Random _random;

  /// For sparks, so they never shift the [_random] sequence a test seeds.
  final Random _flicker;
  final _districts = <String, _District>{};
  final _brush = Paint();
  final _lit = LinkLabel();
  final _running = LinkLabel();
  final _pop = LinkLabel();
  late final List<(double, double)> _stars = () {
    final sky = Random(7);
    return [
      for (var k = 0; k < _starCount; k++)
        (sky.nextDouble(), sky.nextDouble() * _starBand),
    ];
  }();
  String? _hovered;
  double _clock = 0;
  double _glow = 0;

  /// How much of the city is lit, from 0 to 1: its districts' mean power.
  @visibleForTesting
  double get lit => _glow;

  /// How much of session [id]'s district is lit, from 0 to 1.
  @visibleForTesting
  double power(String id) => _districts[id]!.power;

  /// How many answers session [id] has finished since the pane opened.
  @visibleForTesting
  int answers(String id) => _districts[id]!.answers;

  /// How far session [id]'s generator has turned, in radians.
  @visibleForTesting
  double spin(String id) => _districts[id]!.spin;

  /// How many towers stand in session [id]'s district.
  @visibleForTesting
  int towers(String id) => _districts[id]!.towers.length;

  int get _working => _districts.values
      .where((d) => d.member.state == ProgramState.working)
      .length;

  double get _meanPower => _districts.isEmpty
      ? 0
      : _districts.values.fold(0.0, (sum, d) => sum + d.power) /
            _districts.length;

  _District _newDistrict(LinkMember member) => _District(
    phase: _random.nextDouble() * 2 * pi,
    power: powerOf(member.state),
    towers: [
      for (var k = _minTowers + _random.nextInt(_moreTowers); k > 0; k--)
        _Tower(
          height:
              _minTowerHeight + _random.nextDouble() * (1 - _minTowerHeight),
          width: _minTowerWidth + _random.nextDouble() * (1 - _minTowerWidth),
          windows: [
            for (var w = 0; w < _windowsPerTower; w++) _random.nextDouble(),
          ],
        ),
    ],
  );

  @override
  void sync(List<LinkMember> members) {
    final first = _districts.isEmpty;
    final kept = Map.of(_districts);
    _districts.clear();
    for (final member in members) {
      final district = kept.remove(member.id) ?? _newDistrict(member);
      _districts[member.id] = district..member = member;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
    if (first) _glow = _meanPower;
  }

  @override
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    final district = _districts[id];
    if (district == null || district.member.state == ProgramState.error) {
      return;
    }
    district
      ..answers += 1
      ..surge = 1
      ..pop = 1;
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    for (final district in _districts.values) {
      final state = district.member.state;
      district
        ..power +=
            (powerOf(state) - district.power) * min(1, seconds * _powerFollow)
        ..surge = max(0, district.surge - seconds * _surgeFade)
        ..pop = max(0, district.pop - seconds * _popFade)
        ..spin +=
            seconds *
            switch (state) {
              ProgramState.working => _workingSpin,
              ProgramState.done => _doneSpin,
              _ => 0,
            };
      for (final spark in district.sparks) {
        spark
          ..age += seconds
          ..at += spark.velocity * seconds
          ..velocity += Offset(0, _sparkFall * seconds);
      }
      district.sparks.removeWhere((s) => s.age >= _sparkLife);
    }
    _glow += (_meanPower - _glow) * min(1, seconds * _glowFollow);
  }

  _Plan _planIn(Size size) {
    final count = max(_districts.length, 1);
    final lot = min(size.width / count, maxLot);
    return _Plan(
      lot: lot,
      start: (size.width - lot * _districts.length) / 2,
      ground: size.height - _groundInset,
    );
  }

  /// The strip of the pane session [id]'s district stands in.
  @visibleForTesting
  Rect lotOf(String id, Size size) {
    final plan = _planIn(size);
    final index = _districts.keys.toList().indexOf(id);
    return Rect.fromLTWH(
      plan.start + index * plan.lot,
      0,
      plan.lot,
      size.height,
    );
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    final plan = _planIn(size);
    _paintSky(canvas, size, palette);
    _paintHud(canvas, palette);
    final lamp = Color.lerp(palette.blocked, palette.foreground, .3)!;
    for (final (index, MapEntry(key: id, value: district))
        in _districts.entries.indexed) {
      final left = plan.start + index * plan.lot;
      if (id == _hovered) {
        canvas.drawRect(
          Rect.fromLTWH(left, 0, plan.lot, size.height),
          _fill(palette.foreground.withValues(alpha: _hoverAlpha)),
        );
      }
      _paintDistrict(canvas, district, left, plan, palette, lamp);
      _paintGenerator(canvas, district, left, plan, size, palette);
      _paintName(canvas, district, left, plan, size, palette);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, plan.ground, size.width, 1),
      _fill(palette.foreground.withValues(alpha: _groundLineAlpha)),
    );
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

  /// The night sky, warmer over the horizon the brighter the city, and
  /// its stars fainter.
  void _paintSky(Canvas canvas, Size size, LinkPalette palette) {
    final horizon = Color.lerp(
      Color.lerp(palette.background, palette.idle, _horizonTint)!,
      glow,
      _glow * _glowTint,
    )!;
    canvas.drawRect(
      Offset.zero & size,
      _fill(palette.background)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.background, horizon],
        ).createShader(Offset.zero & size),
    );
    final faint = _starAlpha - _starGlowDim * _glow;
    for (final (k, (x, y)) in _stars.indexed) {
      final twinkle = .5 + .5 * sin(_clock * 2 + k);
      canvas.drawCircle(
        Offset(x * size.width, y * size.height),
        _starRadius,
        _fill(palette.foreground.withValues(alpha: faint * twinkle)),
      );
    }
  }

  /// How much of the city is lit and how many generators run, top left.
  void _paintHud(Canvas canvas, LinkPalette palette) {
    _lit
        .of(
          '${(_glow * 100).round()}% lit',
          const TextStyle(
            fontSize: _hudFontSize,
            fontWeight: FontWeight.w600,
            color: glow,
          ),
          double.infinity,
        )
        .paint(canvas, const Offset(_hudInset, _hudTop));
    final working = _working;
    _running
        .of(
          '$working ${working == 1 ? 'generator' : 'generators'} running',
          TextStyle(
            fontSize: _hudNoteFontSize,
            color: palette.foreground.withValues(alpha: _hudNoteAlpha),
          ),
          double.infinity,
        )
        .paint(canvas, const Offset(_hudInset, _hudTop + _hudLine));
  }

  void _paintDistrict(
    Canvas canvas,
    _District district,
    double left,
    _Plan plan,
    LinkPalette palette,
    Color lamp,
  ) {
    final state = district.member.state;
    final tallest = plan.ground - _skyInset;
    final unit =
        (plan.lot - 2 * _lotInset) /
        district.towers.fold(0.0, (sum, t) => sum + t.width);
    final flicker =
        state == ProgramState.blocked &&
            sin(_clock * _blockedFlutter + district.phase) <= 0
        ? _blockedDim
        : 1.0;
    final lights = district.power * flicker;
    var x = left + _lotInset;
    for (final (k, tower) in district.towers.indexed) {
      final width = tower.width * unit - _towerGap;
      final height = tower.height * tallest * _towerReach;
      final top = plan.ground - height;
      canvas.drawRect(
        Rect.fromLTWH(x, top, width, height),
        _fill(Color.lerp(palette.background, palette.foreground, _towerTint)!),
      );
      final columns = max(1, ((width - 4) / _windowPitchX).floor());
      final rows = max(0, ((height - 4) / _windowPitchY).floor());
      for (var row = 0; row < rows; row++) {
        for (var column = 0; column < columns; column++) {
          final roll =
              tower.windows[(row * columns + column) % _windowsPerTower];
          if (roll >= lights) continue;
          final surged = district.surge > 0 && row < rows * district.surge;
          final color = surged
              ? _white
              : state == ProgramState.blocked
              ? palette.blocked
              : lamp;
          canvas.drawRect(
            Rect.fromLTWH(
              x + 3 + column * _windowPitchX,
              top + 3 + row * _windowPitchY,
              _windowSize,
              _windowSize,
            ),
            _fill(
              color.withValues(
                alpha: _windowAlpha + _surgeAlpha * district.surge,
              ),
            ),
          );
        }
      }
      if (k == 0 && state == ProgramState.working) {
        final on = sin(_clock * _beaconSpeed + district.phase) > 0;
        canvas.drawCircle(
          Offset(x + width / 2, top - _beaconLift),
          _beaconRadius,
          _fill(
            on
                ? palette.working
                : palette.working.withValues(alpha: _beaconOffAlpha),
          ),
        );
      }
      x += width + _towerGap;
    }
    if (state == ProgramState.error) {
      canvas.drawRect(
        Rect.fromLTWH(left + 2, _skyInset, plan.lot - 4, tallest),
        _fill(_black.withValues(alpha: _errorShade)),
      );
    }
    if (district.pop > 0) _paintPop(canvas, district.pop, left, plan, palette);
  }

  /// A "+1" rising over a district whose session just answered.
  void _paintPop(
    Canvas canvas,
    double pop,
    double left,
    _Plan plan,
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
      left + (plan.lot - text.width) / 2,
      _skyInset + _popTop - text.height - (1 - pop) * _popLift,
    );
    canvas.saveLayer(
      origin & text.size,
      Paint()..color = _black.withValues(alpha: pop),
    );
    text.paint(canvas, origin);
    canvas.restore();
  }

  void _paintGenerator(
    Canvas canvas,
    _District district,
    double left,
    _Plan plan,
    Size size,
    LinkPalette palette,
  ) {
    final state = district.member.state;
    canvas.drawRect(
      Rect.fromLTWH(left, plan.ground, plan.lot, size.height - plan.ground),
      _fill(Color.lerp(palette.background, _black, _groundShade)!),
    );
    final at = Offset(left + plan.lot / 2, plan.ground + _generatorDrop);
    const r = _generatorRadius;
    final ring = palette
        .color(state)
        .withValues(
          alpha: state == ProgramState.idle ? _idleAlpha : _ringAlpha,
        );
    canvas.drawCircle(at, r, _stroke(ring, width: _generatorWidth));
    final blades = Path();
    for (var k = 0; k < 3; k++) {
      final angle = district.spin + k * 2 * pi / 3;
      blades
        ..moveTo(at.dx, at.dy)
        ..lineTo(
          at.dx + cos(angle) * r * _bladeShare,
          at.dy + sin(angle) * r * _bladeShare,
        );
    }
    canvas.drawPath(blades, _stroke(ring, width: _generatorWidth));
    switch (state) {
      case ProgramState.working:
        final t = (_clock * _feedSpeed + district.phase) % 1;
        final rise = at.dy - r - plan.ground + 2;
        canvas.drawCircle(
          Offset(at.dx, at.dy - r - t * rise),
          _feedRadius,
          _fill(palette.working),
        );
      case ProgramState.blocked when _clock % 1 < _blinkOn:
        final spot = at + const Offset(r + _lampGap, -3);
        canvas
          ..drawCircle(
            spot,
            _lampRadius * 2,
            _fill(palette.blocked)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _lampBlur),
          )
          ..drawCircle(spot, _lampRadius, _fill(palette.blocked));
      case ProgramState.error when _flicker.nextDouble() < _sparkChance:
        district.sparks.add(
          _Spark(
            at - const Offset(0, r),
            Offset(
              (_flicker.nextDouble() - .5) * _sparkSpread,
              -_sparkRise - _flicker.nextDouble() * _sparkKick,
            ),
          ),
        );
      default:
        break;
    }
    for (final spark in district.sparks) {
      canvas.drawRect(
        spark.at & const Size(_sparkSize, _sparkSize),
        _fill(palette.error.withValues(alpha: 1 - spark.age / _sparkLife)),
      );
    }
  }

  void _paintName(
    Canvas canvas,
    _District district,
    double left,
    _Plan plan,
    Size size,
    LinkPalette palette,
  ) {
    final name = district.member.name;
    final label = district.label.of(
      plan.lot > _countLot ? '$name ${district.answers}' : name,
      linkNameStyle(district.member.state, palette, fontSize: _labelFontSize),
      max(plan.lot, 1),
    );
    paintLinkName(
      canvas,
      label,
      Offset(
        left + (plan.lot - label.width) / 2,
        size.height - _labelBottomInset - label.height,
      ),
      palette,
    );
  }

  /// The district whose strip of the pane holds [point].
  @override
  String? memberAt(Offset point, Size size) {
    if (_districts.isEmpty) return null;
    final plan = _planIn(size);
    final index = ((point.dx - plan.start) / plan.lot).floor();
    if (index < 0 || index >= _districts.length) return null;
    return _districts.keys.elementAt(index);
  }

  @override
  void dispose() {
    for (final district in _districts.values) {
      district.label.dispose();
    }
    _districts.clear();
    _lit.dispose();
    _running.dispose();
    _pop.dispose();
  }
}

/// One session's district and the generator under it. A buffer: its state
/// is what it is for.
class _District {
  _District({required this.phase, required this.power, required this.towers});

  late LinkMember member;

  /// Where its beacon's blink starts.
  final double phase;

  /// How much of it is lit, from 0 to 1.
  double power;

  final List<_Tower> towers;

  /// How far its generator has turned, in radians.
  double spin = 0;

  /// How far up its windows an answer's surge still runs, from 1 to 0.
  double surge = 0;

  /// How freshly its "+1" rose, from 1 to 0.
  double pop = 0;

  int answers = 0;

  final sparks = <_Spark>[];

  final label = LinkLabel();
}

/// One tower: its height as a share of the sky, its width as a share of
/// its district, and a roll for each window — lit while the roll is under
/// the district's power.
class _Tower {
  const _Tower({
    required this.height,
    required this.width,
    required this.windows,
  });

  final double height;
  final double width;
  final List<double> windows;
}

/// A spark thrown off a failed generator.
class _Spark {
  _Spark(this.at, this.velocity);

  Offset at;
  Offset velocity;
  double age = 0;
}

/// Where the districts stand in one picture.
class _Plan {
  const _Plan({required this.lot, required this.start, required this.ground});

  final double lot;
  final double start;
  final double ground;
}
