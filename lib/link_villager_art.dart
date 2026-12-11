import 'dart:math';
import 'dart:ui';

import 'link_village_layout.dart';
import 'program_status.dart';
import 'link_village_crafts.dart';
import 'link_village_paint.dart';

/// How a villager is drawn, in pixels at full size, standing on [at]: a
/// figure in its trade's tunic and gear, plying the trade while it works,
/// sat dozing while idle.
abstract final class VillagerArt {
  /// How high a villager reaches above its feet, for what floats over it:
  /// to the tip of the tallest gear, the guard's spear.
  static const height = 36.0;

  static const _tunics = {
    VillageTrade.smith: Color(0xFF6B3B26),
    VillageTrade.merchant: Color(0xFF7A5A20),
    VillageTrade.mage: Color(0xFF3C2F70),
    VillageTrade.healer: Color(0xFF2F5A34),
    VillageTrade.scribe: Color(0xFF5A554A),
    VillageTrade.guard: Color(0xFF34465E),
    VillageTrade.innkeeper: Color(0xFF6A2A2A),
    VillageTrade.baker: Color(0xFFB0A080),
    VillageTrade.farmer: Color(0xFF5A6A2A),
    VillageTrade.hunter: Color(0xFF3A4A22),
    VillageTrade.fisher: Color(0xFF2A4A5A),
    VillageTrade.miner: Color(0xFF4A4038),
    VillageTrade.carpenter: Color(0xFF6A5030),
    VillageTrade.tailor: Color(0xFF6A2A5A),
    VillageTrade.brewer: Color(0xFF5A3A1A),
    VillageTrade.potter: Color(0xFF7A4A30),
    VillageTrade.priest: Color(0xFF2A2A32),
    VillageTrade.shepherd: Color(0xFF7A7A60),
    VillageTrade.beekeeper: Color(0xFF8A7020),
    VillageTrade.stablemaster: Color(0xFF4A3420),
  };

  static const _shadow = Color(0x80000000);
  static const _outline = Color(0xFF0E0C0A);
  static const _skin = Color(0xFFC8A284);
  static const _legs = Color(0xFF2A2018);
  static const _sleeperShade = .2;

  /// Session [state]'s villager of [trade] at [at]. [clock] is the seconds
  /// the picture has run and [phase] the villager's own offset into it, so
  /// no two move in step; [random] scatters the smith's sparks.
  static void paint(
    Canvas canvas,
    Offset at, {
    required VillageTrade trade,
    required ProgramState state,
    required double clock,
    required double phase,
    required Random random,
  }) {
    canvas.drawOval(
      Rect.fromCenter(center: at, width: 14, height: 6),
      fill(_shadow),
    );
    if (state == ProgramState.idle) {
      _sleeper(canvas, at, trade);
      return;
    }
    final working = state == ProgramState.working;
    _body(canvas, at, trade);
    _Hats.paint(canvas, at, trade);
    _Tools.paint(canvas, at, trade, (
      working: working,
      clock: clock + phase,
      random: random,
    ));
  }

  /// Sat against the wall, head bowed.
  static void _sleeper(Canvas canvas, Offset at, VillageTrade trade) {
    final tunic = Color.lerp(_tunics[trade]!, _outline, _sleeperShade)!;
    final body = polygon([
      at.translate(-6, 0),
      at.translate(6, 0),
      at.translate(4, -9),
      at.translate(-4, -9),
    ]);
    canvas
      ..drawPath(body, fill(tunic))
      ..drawPath(body, stroke(_outline, 1))
      ..drawCircle(at.translate(2, -11), 3, fill(_skin));
  }

  /// Legs, a tunic — a robe for the mage — and a head.
  static void _body(Canvas canvas, Offset at, VillageTrade trade) {
    final legs = stroke(_legs, 2.2);
    canvas
      ..drawLine(at.translate(-1.5, -7), at.translate(-1.5, 0), legs)
      ..drawLine(at.translate(1.5, -7), at.translate(1.5, 0), legs);
    final robe = trade == VillageTrade.mage;
    final tunic = polygon(
      robe
          ? [
              at.translate(-6, 0),
              at.translate(6, 0),
              at.translate(3.5, -15),
              at.translate(-3.5, -15),
            ]
          : [
              at.translate(-4.5, -6),
              at.translate(4.5, -6),
              at.translate(4, -16),
              at.translate(-4, -16),
            ],
    );
    canvas
      ..drawPath(tunic, fill(_tunics[trade]!))
      ..drawPath(tunic, stroke(_outline, 1));
    _Hats.garb(canvas, at, trade);
    final head = at.translate(0, -19);
    canvas
      ..drawCircle(head, 3.3, fill(_skin))
      ..drawCircle(head, 3.3, stroke(_outline, .8));
  }
}

/// What a villager wears to mark its trade: the smith's apron, the
/// merchant's belt and wide hat, the mage's pointed hat, the healer's hood,
/// the guard's helmet.
abstract final class _Hats {
  static const _apron = Color(0xFF3A2A1E);
  static const _belt = Color(0xFFC9A545);
  static const _mageHat = Color(0xFF2A2050);
  static const _merchantHat = Color(0xFF5A2A1A);
  static const _helmet = Color(0xFF8A8F98);
  static const _smithCap = Color(0xFF2A1A10);
  static const _scribeCap = Color(0xFF4A4036);

  /// What is worn over the tunic.
  static void garb(Canvas canvas, Offset at, VillageTrade trade) {
    switch (trade) {
      case VillageTrade.smith:
        canvas.drawPath(
          polygon([
            at.translate(-3, -6),
            at.translate(3, -6),
            at.translate(2.5, -13),
            at.translate(-2.5, -13),
          ]),
          fill(_apron),
        );
      case VillageTrade.merchant:
        canvas.drawRect(
          Rect.fromLTWH(at.dx - 4.5, at.dy - 10, 9, 1.5),
          fill(_belt),
        );
      case VillageTrade.mage ||
          VillageTrade.healer ||
          VillageTrade.scribe ||
          VillageTrade.guard ||
          VillageTrade.innkeeper ||
          VillageTrade.baker ||
          VillageTrade.farmer ||
          VillageTrade.hunter ||
          VillageTrade.fisher ||
          VillageTrade.miner ||
          VillageTrade.carpenter ||
          VillageTrade.tailor ||
          VillageTrade.brewer ||
          VillageTrade.potter ||
          VillageTrade.priest ||
          VillageTrade.shepherd ||
          VillageTrade.beekeeper ||
          VillageTrade.stablemaster:
        break;
    }
  }

  static void paint(Canvas canvas, Offset at, VillageTrade trade) {
    final crown = Rect.fromCircle(center: at.translate(0, -20), radius: 3.4);
    switch (trade) {
      case VillageTrade.mage:
        canvas.drawPath(
          polygon([
            at.translate(-5, -20),
            at.translate(5, -20),
            at.translate(1, -31),
          ]),
          fill(_mageHat),
        );
      case VillageTrade.merchant:
        canvas
          ..drawOval(
            Rect.fromCenter(center: at.translate(0, -21), width: 12, height: 4),
            fill(_merchantHat),
          )
          ..drawRect(
            Rect.fromLTWH(at.dx - 3, at.dy - 25, 6, 4),
            fill(_merchantHat),
          );
      case VillageTrade.healer:
        canvas.drawArc(
          crown.inflate(.6).shift(const Offset(0, .5)),
          pi,
          pi,
          true,
          fill(VillagerArt._tunics[trade]!),
        );
      case VillageTrade.guard:
        canvas
          ..drawArc(crown.inflate(.4), pi, pi, true, fill(_helmet))
          ..drawRect(
            Rect.fromLTWH(at.dx - .5, at.dy - 20, 1, 3),
            fill(_helmet),
          );
      case VillageTrade.smith || VillageTrade.scribe:
        canvas.drawArc(
          crown,
          pi,
          pi,
          true,
          fill(trade == VillageTrade.smith ? _smithCap : _scribeCap),
        );
      case VillageTrade.innkeeper ||
          VillageTrade.baker ||
          VillageTrade.farmer ||
          VillageTrade.hunter ||
          VillageTrade.fisher ||
          VillageTrade.miner ||
          VillageTrade.carpenter ||
          VillageTrade.tailor ||
          VillageTrade.brewer ||
          VillageTrade.potter ||
          VillageTrade.priest ||
          VillageTrade.shepherd ||
          VillageTrade.beekeeper ||
          VillageTrade.stablemaster:
        VillageCrafts.hat(canvas, at, trade);
    }
  }
}

/// How far into its work a villager is: whether it is working at all, the
/// seconds it has run, and the dice for its sparks.
typedef _Moment = ({bool working, double clock, Random random});

/// Each trade's tool, and what it does while the villager works: the smith
/// swings a hammer and strikes sparks, motes circle the mage, the merchant
/// flips a coin now and then.
abstract final class _Tools {
  static const _handle = Color(0xFF5A3A22);
  static const _hammerHead = Color(0xFF9AA0A8);
  static const _sparkLight = Color(0xFFFFD27A);
  static const _sparkDeep = Color(0xFFFF8A2A);
  static const _staffLight = Color(0xFFD2B4FF);
  static const _moteBlue = Color(0xFF7AD8FF);
  static const _motePink = Color(0xFFFF7AD8);
  static const _spearShaft = Color(0xFF6A4A2A);
  static const _spearHead = Color(0xFFC0C8D0);
  static const _coin = Color(0xFFFFD95A);
  static const _basket = Color(0xFF6A4A2A);
  static const _greens = Color(0xFF7CBA6A);
  static const _book = Color(0xFF7A2A22);
  static const _page = Color(0xFFE8DCC0);

  static void paint(Canvas canvas, Offset at, VillageTrade trade, _Moment m) {
    switch (trade) {
      case VillageTrade.smith:
        _hammer(canvas, at, m);
      case VillageTrade.mage:
        _staff(canvas, at, m);
      case VillageTrade.guard:
        _spear(canvas, at);
      case VillageTrade.merchant:
        _coinToss(canvas, at, m);
      case VillageTrade.healer:
        canvas
          ..drawRect(Rect.fromLTWH(at.dx + 4, at.dy - 10, 5, 4), fill(_basket))
          ..drawRect(Rect.fromLTWH(at.dx + 4, at.dy - 12, 5, 2), fill(_greens));
      case VillageTrade.scribe:
        canvas
          ..drawRect(Rect.fromLTWH(at.dx - 4, at.dy - 14, 8, 5), fill(_book))
          ..drawRect(Rect.fromLTWH(at.dx - 3, at.dy - 13.5, 6, 4), fill(_page));
      case VillageTrade.innkeeper ||
          VillageTrade.baker ||
          VillageTrade.farmer ||
          VillageTrade.hunter ||
          VillageTrade.fisher ||
          VillageTrade.miner ||
          VillageTrade.carpenter ||
          VillageTrade.tailor ||
          VillageTrade.brewer ||
          VillageTrade.potter ||
          VillageTrade.priest ||
          VillageTrade.shepherd ||
          VillageTrade.beekeeper ||
          VillageTrade.stablemaster:
        VillageCrafts.tool(
          canvas,
          at,
          trade,
          working: m.working,
          clock: m.clock,
        );
    }
  }

  /// Raised and brought down on the anvil; each blow throws sparks.
  static void _hammer(Canvas canvas, Offset at, _Moment m) {
    final (swingRate, strike, reach) = (7.0, .8, 8.0);
    final swing = sin(m.clock * swingRate);
    final hit = m.working && swing > strike;
    final angle = !m.working ? .6 : (hit ? .2 : -1.1 + swing * .5);
    final grip = at.translate(4, -13);
    final head = grip + Offset(cos(angle), sin(angle)) * reach;
    canvas
      ..drawLine(grip, head, stroke(_handle, 1.6))
      ..drawRect(
        Rect.fromCenter(center: head, width: 4, height: 4),
        fill(_hammerHead),
      );
    if (!hit) return;
    const sparks = 6;
    for (var i = 0; i < sparks; i++) {
      final spark = head.translate(
        (m.random.nextDouble() - .5) * 14,
        -m.random.nextDouble() * 10,
      );
      canvas.drawRect(
        Rect.fromLTWH(spark.dx, spark.dy, 1.5, 1.5),
        fill(i.isOdd ? _sparkLight : _sparkDeep),
      );
    }
  }

  /// A staff with a glowing tip; while working, two motes circle inward.
  static void _staff(Canvas canvas, Offset at, _Moment m) {
    final tip = at.translate(6, -26);
    canvas
      ..drawLine(at.translate(6, 0), at.translate(6, -24), stroke(_handle, 1.6))
      ..drawCircle(
        tip,
        7,
        Paint()
          ..shader = Gradient.radial(tip, 7, [
            _staffLight,
            _staffLight.withValues(alpha: 0),
          ]),
      );
    if (!m.working) return;
    final (orbitRate, shrinkRate, orbit, inner) = (2.4, .5, 11.0, 3.0);
    final radius = orbit * (1 - (m.clock * shrinkRate) % 1) + inner;
    for (final (i, colour) in [_moteBlue, _motePink].indexed) {
      final angle = m.clock * orbitRate + i * pi;
      final mote = at.translate(
        cos(angle) * radius,
        -14 + sin(angle) * radius * .45,
      );
      canvas.drawCircle(mote, 2, fill(colour));
    }
  }

  static void _spear(Canvas canvas, Offset at) {
    canvas
      ..drawLine(
        at.translate(5, 1),
        at.translate(5, -30),
        stroke(_spearShaft, 1.6),
      )
      ..drawPath(
        polygon([
          at.translate(3, -30),
          at.translate(7, -30),
          at.translate(5, -36),
        ]),
        fill(_spearHead),
      );
  }

  /// Now and then, while working, a coin flips up out of the hand and
  /// falls back into it.
  static void _coinToss(Canvas canvas, Offset at, _Moment m) {
    final (tossRate, tossing, rise) = (1.4, .85, 8.0);
    final swing = sin(m.clock * tossRate);
    if (!m.working || swing <= tossing) return;
    final height = (swing - tossing) / (1 - tossing) * rise;
    canvas.drawCircle(at.translate(7, -18 - height), 2, fill(_coin));
  }
}
