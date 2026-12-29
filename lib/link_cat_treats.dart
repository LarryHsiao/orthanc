import 'dart:math';
import 'dart:ui';

import 'link_cat_room.dart';

/// What an answer drops for the cat, on its way to the floor or there.
sealed class Treat {
  Treat({required this.from, required this.spot});

  /// How long a treat falls, in seconds.
  static const fall = .75;

  /// Where along the pane it falls from, from 0 to 1.
  final double from;

  /// Where on the floor it is, or lands.
  Offset spot;

  double _air = 0;

  /// How far it has fallen, from 0 to 1.
  double get fallen => min(_air / fall, 1);

  bool get landed => _air >= fall;

  /// Falls on for [step] seconds.
  void drop(double step) => _air += step;
}

/// A helping of kibble.
class Kibble extends Treat {
  Kibble({required super.from, required super.spot});

  /// How much of it is not eaten yet, from 1 down to 0.
  double left = 1;
}

/// A mouse. It potters about until the cat gives chase, then runs from it,
/// slower and slower, until it is too tired to run at all.
class Mouse extends Treat {
  Mouse({required super.from, required super.spot});

  /// Seconds of being hunted after which it can run no more.
  static const _stamina = 6.5;

  /// Paces, in the cat's own pixels a second.
  static const _potterPace = 38.0;
  static const _fleePace = 92.0;

  /// Slower than this it is drawn standing.
  static const _leastPace = 1.5;

  /// How often it stops instead of pottering on.
  static const _stopShare = .35;

  /// How far a fleeing mouse swerves from straight away, all told.
  static const _swerve = 2.4;

  /// Seconds hunted so far.
  double hunted = 0;

  /// Whether the cat is after it, rather than watching it.
  bool fleeing = false;
  bool caught = false;
  bool facesRight = true;

  /// How it goes over the floor, in the cat's pixels a second, and for how
  /// many seconds until it thinks again.
  Offset _pace = Offset.zero;
  double _untilThought = 0;

  bool get tired => hunted >= _stamina;

  bool get running => landed && !caught && _pace.distance > _leastPace;

  /// Has it choose another way at once.
  void startle() => _untilThought = 0;

  /// Runs on for [step] seconds, with the cat at [cat] in [room].
  void scurry(double step, Offset cat, CatRoom room, Random random) {
    if (caught) return;
    final at = room.at(spot);
    _untilThought -= step;
    if (_untilThought <= 0) _think(at - cat, random);
    final to = at + _overScreen(_pace) * (room.scale * step);
    _bounce(to, room);
    if (_pace.dx.abs() > _leastPace) facesRight = _pace.dx > 0;
  }

  void _think(Offset fromCat, Random random) {
    final double angle;
    final double pace;
    if (fleeing) {
      final away = atan2(fromCat.dy / CatRoom.lean, fromCat.dx);
      angle = away + (random.nextDouble() - .5) * _swerve;
      pace = _fleePace * max(0, 1 - hunted / _stamina);
      _untilThought = .25 + random.nextDouble() * .3;
    } else {
      angle = random.nextDouble() * 2 * pi;
      pace = random.nextDouble() < _stopShare ? 0 : _potterPace;
      _untilThought = .4 + random.nextDouble() * .6;
    }
    _pace = Offset.fromDirection(angle, pace);
  }

  static Offset _overScreen(Offset pace) =>
      Offset(pace.dx, pace.dy * CatRoom.lean);

  /// Goes to [to], or turns back where the floor ends before it.
  void _bounce(Offset to, CatRoom room) {
    final next = room.spotAt(to);
    final across = next.dx < 0 || next.dx > 1;
    final down = to.dy < room.farthest || to.dy > room.nearest;
    spot = Offset(next.dx.clamp(0, 1), next.dy);
    _pace = Offset(across ? -_pace.dx : _pace.dx, down ? -_pace.dy : _pace.dy);
  }
}
