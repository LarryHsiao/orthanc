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

/// Something to eat.
sealed class Food extends Treat {
  Food({required super.from, required super.spot});

  /// Seconds the whole of it takes to eat.
  double get mealTime;

  /// How much of it is not eaten yet, from 1 down to 0.
  double left = 1;
}

/// A helping of kibble.
class Kibble extends Food {
  Kibble({required super.from, required super.spot});

  @override
  double get mealTime => 2.2;
}

/// A whole fish.
class Fish extends Food {
  Fish({required super.from, required super.spot});

  @override
  double get mealTime => 3.6;

  /// Whether its left end goes last; null until the cat has begun on it.
  bool? leftEndLast;
}

/// What goes about on the floor, and turns back where that ends.
sealed class Rover extends Treat {
  Rover({required super.from, required super.spot});

  /// How it goes over the floor, in the cat's pixels a second.
  Offset _pace = Offset.zero;

  void _go(double step, CatRoom room) {
    final over = Offset(_pace.dx, _pace.dy * CatRoom.lean);
    final to = room.at(spot) + over * (room.scale * step);
    final next = room.spotAt(to);
    final across = next.dx < 0 || next.dx > 1;
    final down = to.dy < room.farthest || to.dy > room.nearest;
    spot = Offset(next.dx.clamp(0, 1), next.dy);
    _pace = Offset(across ? -_pace.dx : _pace.dx, down ? -_pace.dy : _pace.dy);
  }
}

/// A ball of yarn, which rolls off at every pat of the cat's paw.
class Yarn extends Rover {
  Yarn({required super.from, required super.spot});

  /// This many pats and the cat is done with it.
  static const _fun = 3;

  /// How fast a pat sends it off, and to how far aside, in the cat's pixels
  /// a second.
  static const _patPace = 70.0;
  static const _patSpread = 30.0;
  static const _patAside = 25.0;

  /// The share of its pace it loses, by e, in a second.
  static const _drag = 1.7;

  /// Rolling slower than this it is worth running after.
  static const _slow = 25.0;

  /// In the cat's pixels.
  static const _radius = 3.5;

  int _pats = 0;
  double _rolled = 0;

  bool get done => _pats >= _fun;

  /// Whether it still rolls too fast for the cat to go after it.
  bool get rolling => _pace.distance > _slow;

  /// Quarter turns it has rolled to the right.
  int get turns => (_rolled / _radius / (pi / 2)).round();

  /// Rolls on for [step] seconds in [room].
  void roll(double step, CatRoom room) {
    _rolled += _pace.dx * step;
    _go(step, room);
    _pace *= exp(-_drag * step);
  }

  /// Lies still, a paw on it.
  void stop() => _pace = Offset.zero;

  /// Takes a pat that sends it off to the right or the left.
  void pat({required bool toRight, required Random random}) {
    _pats++;
    final pace = _patPace + random.nextDouble() * _patSpread;
    final aside = (random.nextDouble() * 2 - 1) * _patAside;
    // Going down the floor is seen shortened, and [_patAside] is as seen.
    _pace = Offset(toRight ? pace : -pace, aside / CatRoom.lean);
  }
}

/// A mouse. It potters about until the cat gives chase, then runs from it,
/// slower and slower, until it is too tired to run at all.
class Mouse extends Rover {
  Mouse({required super.from, required super.spot});

  /// Seconds of being hunted after which it can run no more.
  static const _stamina = 6.5;

  /// Paces, in the cat's own pixels a second.
  static const _potterPace = 38.0;
  static const _fleePace = 92.0;

  /// Seconds of running left in one the cat let go of.
  static const _secondWind = 2.0;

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

  /// Seconds until it chooses another way.
  double _untilThought = 0;

  bool get tired => hunted >= _stamina;

  bool get running => landed && !caught && _pace.distance > _leastPace;

  /// Has it choose another way at once.
  void startle() => _untilThought = 0;

  /// Gets out of the cat's paws, for one more short run.
  void escape() {
    caught = false;
    hunted = _stamina - _secondWind;
    startle();
  }

  /// Runs on for [step] seconds, with the cat at [cat] in [room].
  void scurry(double step, Offset cat, CatRoom room, Random random) {
    if (caught) return;
    _untilThought -= step;
    if (_untilThought <= 0) _think(room.at(spot) - cat, random);
    _go(step, room);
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
}
