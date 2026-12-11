import 'dart:math';
import 'dart:ui';

import 'link_village_layout.dart';
import 'link_village_paint.dart';

/// The gear and yards of the fourteen trades that joined the first six:
/// what each keeps before its door, wears on its head and works with.
///
/// Every point is in pixels at full size; a villager's feet stand at `at`,
/// its head about twenty above them, its working hand to the right.
abstract final class VillageCrafts {
  /// What [trade] keeps before its door. [at] places a point a number of
  /// tiles along x and along y from the door's middle.
  static void yard(
    Canvas canvas,
    VillageTrade trade,
    Offset Function(double, double) at,
  ) {
    switch (trade) {
      case VillageTrade.innkeeper:
        _Yards.inn(canvas, at);
      case VillageTrade.baker:
        _Yards.oven(canvas, at(1.1, -.3));
      case VillageTrade.farmer:
        _Yards.field(canvas, at);
      case VillageTrade.hunter:
        _Yards.hideRack(canvas, at(1.1, -.3));
      case VillageTrade.fisher:
        _Yards.pond(canvas, at(1.2, -.1));
      case VillageTrade.miner:
        _Yards.mine(canvas, at);
      case VillageTrade.carpenter:
        _Yards.logs(canvas, at(1.1, -.3));
      case VillageTrade.tailor:
        _Yards.cloth(canvas, at(1.1, -.3));
      case VillageTrade.brewer:
        _Yards.vats(canvas, at);
      case VillageTrade.potter:
        _Yards.kiln(canvas, at);
      case VillageTrade.priest:
        _Yards.bell(canvas, at(1.1, -.3));
      case VillageTrade.shepherd:
        _Yards.pen(canvas, at);
      case VillageTrade.beekeeper:
        _Yards.hives(canvas, at);
      case VillageTrade.stablemaster:
        _Yards.horse(canvas, at(1.2, -.2));
      case VillageTrade.smith ||
          VillageTrade.merchant ||
          VillageTrade.mage ||
          VillageTrade.healer ||
          VillageTrade.scribe ||
          VillageTrade.guard:
        break;
    }
  }

  /// What [trade]'s villager wears on its head, if anything.
  static void hat(Canvas canvas, Offset at, VillageTrade trade) {
    switch (trade) {
      case VillageTrade.baker:
        _Hats.cap(canvas, at, _Hats.flour);
      case VillageTrade.farmer || VillageTrade.fisher:
        _Hats.brim(canvas, at, _Hats.straw);
      case VillageTrade.hunter || VillageTrade.shepherd:
        _Hats.hood(
          canvas,
          at,
          trade == VillageTrade.hunter ? _Hats.hunterHood : _Hats.shepherdHood,
        );
      case VillageTrade.miner:
        _Hats.lamp(canvas, at);
      case VillageTrade.beekeeper:
        _Hats.veil(canvas, at);
      case VillageTrade.priest:
        _Hats.cap(canvas, at, _Hats.cloth);
      case VillageTrade.smith ||
          VillageTrade.merchant ||
          VillageTrade.mage ||
          VillageTrade.healer ||
          VillageTrade.scribe ||
          VillageTrade.guard ||
          VillageTrade.innkeeper ||
          VillageTrade.carpenter ||
          VillageTrade.tailor ||
          VillageTrade.brewer ||
          VillageTrade.potter ||
          VillageTrade.stablemaster:
        break;
    }
  }

  /// What [trade]'s villager works with, moving while [working]; [clock]
  /// is its own seconds into the picture.
  static void tool(
    Canvas canvas,
    Offset at,
    VillageTrade trade, {
    required bool working,
    required double clock,
  }) {
    final t = working ? clock : 0.0;
    switch (trade) {
      case VillageTrade.innkeeper:
        _Tools.mug(canvas, at, t);
      case VillageTrade.baker:
        _Tools.dough(canvas, at, t);
      case VillageTrade.farmer || VillageTrade.miner:
        _Tools.swing(canvas, at, t, pick: trade == VillageTrade.miner);
      case VillageTrade.hunter:
        _Tools.bow(canvas, at, t);
      case VillageTrade.fisher:
        _Tools.rod(canvas, at, t);
      case VillageTrade.carpenter:
        _Tools.saw(canvas, at, t);
      case VillageTrade.tailor:
        _Tools.needle(canvas, at, t);
      case VillageTrade.brewer:
        _Tools.paddle(canvas, at, t);
      case VillageTrade.potter:
        _Tools.pot(canvas, at, t);
      case VillageTrade.priest:
        _Tools.handbell(canvas, at, t);
      case VillageTrade.shepherd:
        _Tools.crook(canvas, at, t);
      case VillageTrade.beekeeper:
        _Tools.bees(canvas, at, t);
      case VillageTrade.stablemaster:
        _Tools.brush(canvas, at, t);
      case VillageTrade.smith ||
          VillageTrade.merchant ||
          VillageTrade.mage ||
          VillageTrade.healer ||
          VillageTrade.scribe ||
          VillageTrade.guard:
        break;
    }
  }
}

const _wood = Color(0xFF5A3A20);
const _darkWood = Color(0xFF2E2218);
const _iron = Color(0xFF9AA0A8);
const _fire = Color(0xFFFF9A3A);
const _straw = Color(0xFFC8A850);
const _wool = Color(0xFFE6E0D0);
const _clay = Color(0xFFA0603A);
const _bronze = Color(0xFFC09040);

/// What each trade keeps before its door.
abstract final class _Yards {
  static const _sign = Color(0xFF6E4A2A);
  static const _ale = Color(0xFFE0A030);
  static const _brick = Color(0xFF7A3A2A);
  static const _soil = Color(0xFF3A2A1A);
  static const _sprout = Color(0xFF6AA04A);
  static const _hide = Color(0xFF8A6040);
  static const _water = Color(0xFF2A4A6A);
  static const _waterLight = Color(0xFF4A7AA0);
  static const _rock = Color(0xFF4A4642);
  static const _shaft = Color(0xFF0E0C0A);
  static const _bolts = [
    Color(0xFF9A2A2A),
    Color(0xFF2A4A8A),
    Color(0xFF2E6A3A),
  ];
  static const _vat = Color(0xFF6A4424);
  static const _horse = Color(0xFF6A4228);
  static const _mane = Color(0xFF2A1A10);

  static void inn(Canvas canvas, Offset Function(double, double) at) {
    final post = at(1.1, -.3);
    canvas
      ..drawLine(post, post.translate(0, -26), stroke(_darkWood, 2))
      ..drawLine(
        post.translate(0, -24),
        post.translate(10, -24),
        stroke(_darkWood, 1.5),
      )
      ..drawRect(Rect.fromLTWH(post.dx + 3, post.dy - 23, 9, 7), fill(_sign))
      ..drawRect(Rect.fromLTWH(post.dx + 6, post.dy - 21.5, 3, 4), fill(_ale));
    _barrel(canvas, at(-.9, .2));
  }

  static void oven(Canvas canvas, Offset at) {
    final dome = Rect.fromCenter(
      center: at.translate(0, -6),
      width: 20,
      height: 16,
    );
    canvas
      ..drawArc(dome, pi, pi, true, fill(_brick))
      ..drawRect(Rect.fromLTWH(at.dx - 10, at.dy - 6, 20, 4), fill(_brick))
      ..drawArc(
        Rect.fromCenter(center: at.translate(0, -4), width: 8, height: 8),
        pi,
        pi,
        true,
        fill(_fire),
      );
  }

  static void field(Canvas canvas, Offset Function(double, double) at) {
    final corners = [at(.7, -.8), at(1.7, -.8), at(1.7, .2), at(.7, .2)];
    canvas.drawPath(polygon(corners), fill(_soil));
    for (var k = 1; k < 4; k++) {
      final (a, b) = (
        Offset.lerp(corners[0], corners[3], k / 4)!,
        Offset.lerp(corners[1], corners[2], k / 4)!,
      );
      for (var j = 1; j < 5; j++) {
        final sprout = Offset.lerp(a, b, j / 5)!;
        canvas.drawLine(sprout, sprout.translate(0, -3), stroke(_sprout, 1.5));
      }
    }
    final stack = at(-.9, .2);
    canvas.drawArc(
      Rect.fromCenter(center: stack, width: 14, height: 14),
      pi,
      pi,
      true,
      fill(_straw),
    );
  }

  static void hideRack(Canvas canvas, Offset at) {
    final (l, r) = (at.translate(-7, 0), at.translate(7, 0));
    canvas
      ..drawLine(l, l.translate(0, -18), stroke(_darkWood, 1.5))
      ..drawLine(r, r.translate(0, -18), stroke(_darkWood, 1.5))
      ..drawLine(
        l.translate(0, -17),
        r.translate(0, -17),
        stroke(_darkWood, 1.5),
      )
      ..drawPath(
        polygon([
          l.translate(1, -16),
          r.translate(-1, -16),
          r.translate(-2, -5),
          l.translate(2, -6),
        ]),
        fill(_hide),
      );
  }

  static void pond(Canvas canvas, Offset at) {
    canvas
      ..drawOval(
        Rect.fromCenter(center: at, width: 30, height: 14),
        fill(_water),
      )
      ..drawOval(
        Rect.fromCenter(center: at.translate(-4, -1), width: 10, height: 3),
        fill(_waterLight),
      )
      ..drawRect(Rect.fromLTWH(at.dx - 18, at.dy - 2, 10, 3), fill(_wood));
  }

  static void mine(Canvas canvas, Offset Function(double, double) at) {
    final mouth = at(1.1, -.4);
    canvas
      ..drawArc(
        Rect.fromCenter(center: mouth, width: 26, height: 30),
        pi,
        pi,
        true,
        fill(_rock),
      )
      ..drawArc(
        Rect.fromCenter(center: mouth, width: 12, height: 18),
        pi,
        pi,
        true,
        fill(_shaft),
      )
      ..drawLine(
        mouth.translate(-6, 0),
        mouth.translate(-6, -8),
        stroke(_wood, 1.5),
      )
      ..drawLine(
        mouth.translate(6, 0),
        mouth.translate(6, -8),
        stroke(_wood, 1.5),
      );
    final cart = at(-.9, .2);
    canvas
      ..drawRect(
        Rect.fromLTWH(cart.dx - 6, cart.dy - 7, 12, 5),
        fill(_darkWood),
      )
      ..drawCircle(cart.translate(-3, -1), 1.8, fill(_iron))
      ..drawCircle(cart.translate(3, -1), 1.8, fill(_iron));
  }

  static void logs(Canvas canvas, Offset at) {
    for (final (dx, dy) in const [
      (-5.0, 0.0),
      (0.0, 0.0),
      (5.0, 0.0),
      (-2.5, -4.5),
      (2.5, -4.5),
      (0.0, -9.0),
    ]) {
      final end = at.translate(dx, dy - 3);
      canvas
        ..drawCircle(end, 2.6, fill(_wood))
        ..drawCircle(end, 1.2, fill(_straw));
    }
  }

  static void cloth(Canvas canvas, Offset at) {
    canvas.drawLine(
      at.translate(-8, -16),
      at.translate(8, -16),
      stroke(_darkWood, 1.5),
    );
    for (final (k, colour) in _bolts.indexed) {
      canvas.drawRect(
        Rect.fromLTWH(at.dx - 7 + k * 5, at.dy - 15, 4, 13),
        fill(colour),
      );
    }
  }

  static void vats(Canvas canvas, Offset Function(double, double) at) {
    final vat = at(1.1, -.3);
    canvas
      ..drawRect(Rect.fromLTWH(vat.dx - 9, vat.dy - 10, 18, 10), fill(_vat))
      ..drawOval(
        Rect.fromCenter(center: vat.translate(0, -10), width: 18, height: 6),
        fill(_ale),
      );
    _barrel(canvas, at(-.9, .2));
    _barrel(canvas, at(-.5, .7));
  }

  static void kiln(Canvas canvas, Offset Function(double, double) at) {
    final kiln = at(1.1, -.3);
    canvas
      ..drawRect(Rect.fromLTWH(kiln.dx - 7, kiln.dy - 16, 14, 16), fill(_brick))
      ..drawRect(Rect.fromLTWH(kiln.dx - 3, kiln.dy - 7, 6, 5), fill(_fire));
    for (final (k, dx) in const [-4.0, 1.0, 6.0].indexed) {
      final pot = at(-.9, .2).translate(dx, 0);
      canvas.drawOval(
        Rect.fromCenter(
          center: pot.translate(0, -3),
          width: 5,
          height: 6 + k.toDouble(),
        ),
        fill(_clay),
      );
    }
  }

  static void bell(Canvas canvas, Offset at) {
    final (l, r) = (at.translate(-7, 0), at.translate(7, 0));
    canvas
      ..drawLine(l, l.translate(0, -24), stroke(_darkWood, 2))
      ..drawLine(r, r.translate(0, -24), stroke(_darkWood, 2))
      ..drawLine(
        l.translate(-1, -24),
        r.translate(1, -24),
        stroke(_darkWood, 2),
      )
      ..drawPath(
        polygon([
          at.translate(-2, -22),
          at.translate(2, -22),
          at.translate(5, -13),
          at.translate(-5, -13),
        ]),
        fill(_bronze),
      );
  }

  static void pen(Canvas canvas, Offset Function(double, double) at) {
    final corners = [at(.6, -.9), at(1.8, -.9), at(1.8, .2), at(.6, .2)];
    for (var k = 0; k < corners.length; k++) {
      final (a, b) = (corners[k], corners[(k + 1) % corners.length]);
      canvas.drawLine(
        a.translate(0, -5),
        b.translate(0, -5),
        stroke(_wood, 1.5),
      );
    }
    for (final sheep in [at(1.0, -.5), at(1.4, -.1)]) {
      canvas
        ..drawOval(
          Rect.fromCenter(center: sheep.translate(0, -4), width: 10, height: 7),
          fill(_wool),
        )
        ..drawCircle(sheep.translate(5, -5), 2, fill(_darkWood));
    }
  }

  static void hives(Canvas canvas, Offset Function(double, double) at) {
    for (final spot in [at(1.0, -.5), at(1.4, -.1), at(-.9, .2)]) {
      for (var k = 0; k < 3; k++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: spot.translate(0, -2 - k * 3.0),
            width: 10 - k * 2.5,
            height: 4,
          ),
          fill(k.isEven ? _straw : _wood),
        );
      }
    }
  }

  static void horse(Canvas canvas, Offset at) {
    canvas.drawLine(
      at.translate(-12, -9),
      at.translate(12, -9),
      stroke(_darkWood, 1.5),
    );
    for (final dx in const [-6.0, -3.0, 4.0, 7.0]) {
      canvas.drawLine(
        at.translate(dx, -7),
        at.translate(dx, 0),
        stroke(_horse, 1.5),
      );
    }
    canvas
      ..drawOval(Rect.fromLTWH(at.dx - 8, at.dy - 13, 17, 7), fill(_horse))
      ..drawPath(
        polygon([
          at.translate(7, -12),
          at.translate(10, -19),
          at.translate(14, -17),
          at.translate(10, -10),
        ]),
        fill(_horse),
      )
      ..drawLine(
        at.translate(8, -12),
        at.translate(10, -19),
        stroke(_mane, 1.5),
      );
  }

  static void _barrel(Canvas canvas, Offset at) {
    canvas
      ..drawRect(Rect.fromLTWH(at.dx - 4, at.dy - 9, 8, 9), fill(_wood))
      ..drawOval(
        Rect.fromCenter(center: at.translate(0, -9), width: 8, height: 3),
        fill(_vat),
      )
      ..drawLine(
        at.translate(-4, -5),
        at.translate(4, -5),
        stroke(_darkWood, 1),
      );
  }
}

/// What the new trades wear on their heads.
abstract final class _Hats {
  static const flour = Color(0xFFF0ECE0);
  static const straw = _straw;
  static const cloth = Color(0xFF2A2A32);
  static const hunterHood = Color(0xFF2E4A26);
  static const shepherdHood = Color(0xFF6A5236);
  static const _helmet = Color(0xFFB09030);
  static const _lampLight = Color(0xFFFFE08A);
  static const _veil = Color(0x99E8E4D8);

  /// The head's middle, above the feet at [at].
  static Offset _head(Offset at) => at.translate(0, -20);

  static void cap(Canvas canvas, Offset at, Color colour) => canvas.drawArc(
    Rect.fromCircle(center: _head(at).translate(0, -1), radius: 3.8),
    pi,
    pi,
    true,
    fill(colour),
  );

  static void brim(Canvas canvas, Offset at, Color colour) {
    final head = _head(at);
    canvas
      ..drawOval(
        Rect.fromCenter(center: head.translate(0, -2), width: 13, height: 3),
        fill(colour),
      )
      ..drawArc(
        Rect.fromCircle(center: head.translate(0, -2), radius: 3.2),
        pi,
        pi,
        true,
        fill(colour),
      );
  }

  static void hood(Canvas canvas, Offset at, Color colour) => canvas.drawArc(
    Rect.fromCircle(center: _head(at), radius: 4.4),
    pi * .9,
    pi * 1.2,
    true,
    fill(colour),
  );

  static void lamp(Canvas canvas, Offset at) {
    final head = _head(at);
    cap(canvas, at, _helmet);
    canvas.drawCircle(head.translate(0, -4), 1.4, fill(_lampLight));
  }

  static void veil(Canvas canvas, Offset at) {
    final head = _head(at);
    brim(canvas, at, straw);
    canvas.drawRect(
      Rect.fromLTWH(head.dx - 5, head.dy - 2, 10, 7),
      fill(_veil),
    );
  }
}

/// What the new trades work with, and how it moves.
abstract final class _Tools {
  static const _foam = Color(0xFFF4F0E4);
  static const _tin = Color(0xFFB0B4B8);
  static const _dough = Color(0xFFE8D2A8);
  static const _flourDust = Color(0xCCF4F0E4);
  static const _bowString = Color(0xFFD8D0C0);
  static const _line = Color(0x99D8D0C0);
  static const _thread = Color(0xFFC04040);
  static const _bee = Color(0xFFFFD040);

  /// The working hand, to the right of the chest.
  static Offset _hand(Offset at) => at.translate(6, -12);

  static void mug(Canvas canvas, Offset at, double t) {
    final hand = _hand(at).translate(0, -max(0, sin(t * 2)) * 4);
    canvas
      ..drawRect(Rect.fromLTWH(hand.dx - 2, hand.dy - 5, 5, 6), fill(_tin))
      ..drawRect(Rect.fromLTWH(hand.dx - 2, hand.dy - 6, 5, 2), fill(_foam));
  }

  static void dough(Canvas canvas, Offset at, double t) {
    final press = (sin(t * 6) + 1) * 1.2;
    canvas.drawOval(
      Rect.fromCenter(
        center: at.translate(0, -9),
        width: 9 + press,
        height: 5 - press / 2,
      ),
      fill(_dough),
    );
    if (sin(t * 6) > .9) {
      for (final dx in const [-3.0, 0.0, 3.0]) {
        canvas.drawCircle(at.translate(dx, -13 - press), 1, fill(_flourDust));
      }
    }
  }

  /// A hoe or, with [pick], a pick, swung high and brought down.
  static void swing(Canvas canvas, Offset at, double t, {required bool pick}) {
    final angle = -pi / 2 + sin(t * 5) * .8;
    final grip = _hand(at);
    final head = grip + Offset.fromDirection(angle, 11);
    canvas.drawLine(grip, head, stroke(_wood, 1.5));
    final blade = Offset.fromDirection(angle + pi / 2, pick ? 4 : 3);
    canvas.drawLine(
      head - (pick ? blade : Offset.zero),
      head + blade,
      stroke(_iron, 2),
    );
  }

  static void bow(Canvas canvas, Offset at, double t) {
    final hand = _hand(at);
    final draw = (sin(t * 2) + 1) * 2;
    final (top, bottom) = (hand.translate(2, -8), hand.translate(2, 8));
    canvas
      ..drawArc(
        Rect.fromCenter(center: hand.translate(-2, 0), width: 10, height: 16),
        -pi / 2,
        pi,
        false,
        stroke(_wood, 1.5),
      )
      ..drawLine(
        top.translate(-4, 0),
        hand.translate(-2 - draw, 0),
        stroke(_bowString, .8),
      )
      ..drawLine(
        bottom.translate(-4, 0),
        hand.translate(-2 - draw, 0),
        stroke(_bowString, .8),
      );
  }

  static void rod(Canvas canvas, Offset at, double t) {
    final hand = _hand(at);
    final tip = hand.translate(12, -12);
    final bob = tip.translate(4, 18 + sin(t * 3) * 2);
    canvas
      ..drawLine(hand, tip, stroke(_wood, 1.2))
      ..drawLine(tip, bob, stroke(_line, .7))
      ..drawCircle(bob, 1.2, fill(_thread));
  }

  static void saw(Canvas canvas, Offset at, double t) {
    final hand = _hand(at).translate(sin(t * 8) * 3, 0);
    canvas
      ..drawRect(Rect.fromLTWH(hand.dx, hand.dy - 1.5, 10, 3), fill(_iron))
      ..drawRect(Rect.fromLTWH(hand.dx - 3, hand.dy - 2, 3, 4), fill(_wood));
  }

  static void needle(Canvas canvas, Offset at, double t) {
    final hand = _hand(at).translate(0, sin(t * 4) * 3);
    canvas
      ..drawLine(hand, hand.translate(3, -3), stroke(_iron, 1))
      ..drawArc(
        Rect.fromCenter(center: hand.translate(-2, 3), width: 8, height: 6),
        0,
        pi,
        false,
        stroke(_thread, .8),
      );
  }

  static void paddle(Canvas canvas, Offset at, double t) {
    final grip = _hand(at).translate(0, -4);
    final blade = grip + Offset(cos(t * 3) * 4, 10);
    canvas
      ..drawLine(grip, blade, stroke(_wood, 1.5))
      ..drawOval(
        Rect.fromCenter(center: blade, width: 4, height: 6),
        fill(_wood),
      );
  }

  static void pot(Canvas canvas, Offset at, double t) {
    final middle = at.translate(0, -9);
    canvas
      ..drawOval(
        Rect.fromCenter(center: middle, width: 10, height: 8),
        fill(_clay),
      )
      ..drawLine(
        middle.translate(sin(t * 6) * 4, -3),
        middle.translate(sin(t * 6) * 4, 3),
        stroke(_darkWood, .8),
      );
  }

  static void handbell(Canvas canvas, Offset at, double t) {
    final hand = _hand(at);
    final tilt = sin(t * 7) * .5;
    canvas.save();
    canvas.translate(hand.dx, hand.dy);
    canvas.rotate(tilt);
    canvas
      ..drawLine(Offset.zero, const Offset(0, -4), stroke(_wood, 1.5))
      ..drawPath(
        polygon(const [
          Offset(-1, 0),
          Offset(1, 0),
          Offset(3, 5),
          Offset(-3, 5),
        ]),
        fill(_bronze),
      );
    canvas.restore();
  }

  static void crook(Canvas canvas, Offset at, double t) {
    final hand = _hand(at);
    final top = hand.translate(2 + sin(t * 2) * 2, -16);
    canvas
      ..drawLine(hand.translate(0, 12), top, stroke(_wood, 1.5))
      ..drawArc(
        Rect.fromCircle(center: top.translate(2, 0), radius: 2.5),
        pi,
        pi * 1.4,
        false,
        stroke(_wood, 1.5),
      );
  }

  static void bees(Canvas canvas, Offset at, double t) {
    final head = at.translate(0, -20);
    for (var k = 0; k < 3; k++) {
      final angle = t * 3 + k * 2 * pi / 3;
      canvas.drawCircle(
        head + Offset(cos(angle) * 9, sin(angle) * 4 - 3),
        1.2,
        fill(_bee),
      );
    }
  }

  static void brush(Canvas canvas, Offset at, double t) {
    final hand = _hand(at).translate(sin(t * 5) * 3, 0);
    canvas
      ..drawRect(Rect.fromLTWH(hand.dx, hand.dy - 2, 5, 3), fill(_wood))
      ..drawRect(Rect.fromLTWH(hand.dx, hand.dy + 1, 5, 1.5), fill(_straw));
  }
}
