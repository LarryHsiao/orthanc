import 'dart:math';
import 'dart:ui';

import 'link_cat_art.dart';
import 'link_cat_room.dart';
import 'link_cat_treats.dart';

/// Something that shows for a moment at a spot on the floor.
class CatMoment {
  CatMoment(this.spot, this._life);

  final Offset spot;
  final double _life;
  double _age = 0;

  /// How much of it has gone by, from 0 to 1.
  double get spent => min(_age / _life, 1);
}

/// What draws the cat. When it changes, the cat drops what it was doing.
enum _Want { sleep, roam, treat }

/// One thing the cat has set out to do: go to a spot, or to [treat], and
/// there hold [pose] for [time] seconds.
class _Errand {
  _Errand(this.want, this.pose, this.time, {this.spot, this.treat});

  final _Want want;
  final CatPose pose;
  final Offset? spot;
  final Treat? treat;
  double time;
}

/// The hunt for one mouse, however many leaps it takes. Its [time] is how
/// long the cat holds the mouse once it has it.
class _Hunt extends _Errand {
  _Hunt(this.mouse, double hold)
    : super(_Want.treat, CatPose.crouch, hold, treat: mouse);

  final Mouse mouse;
  _Leap? leap;

  /// How long the cat still collects itself after a miss.
  double pause = 0;
}

/// A leap from one spot to another, [done] from 0 to 1.
class _Leap {
  _Leap(this.from, this.to);

  final Offset from;
  final Offset to;
  double done = 0;
}

/// The cat's day: it naps on the rug while every session rests, strolls
/// about while one is working or waits on its reader, and runs to eat, bat
/// or hunt down whatever treat lands, the first dropped first.
class CatLife {
  CatLife(this._random);

  /// How long the cat waits before looking again whether a treat has landed,
  /// or yarn slowed down.
  static const _waitTime = .15;
  static const _restTime = 2.0;
  static const _restSpread = 3.0;

  /// Paces, in the cat's own pixels a second.
  static const _walkPace = 22.0;
  static const _runPace = 85.0;

  /// The cat hunts fast enough to cross any pane in this many seconds.
  static const _crossTime = 8.0;

  /// The cat eats standing this many of its pixels from the food, and bats
  /// at yarn from so far, for so long before each pat lands.
  static const _mouthReach = 8.5;
  static const _batReach = 10.0;
  static const _batTime = .55;

  /// It lies this long watching a mouse before it gives chase, holds it
  /// this long once caught, and takes this long to rise from a miss.
  static const _watchTime = 1.1;
  static const _holdTime = .9;
  static const _missTime = .35;

  /// The cat leaps at a mouse from within this many of its pixels, to land
  /// with its paws, so far ahead of it, on the mouse. The mouse is caught
  /// when it is still this near them.
  static const _leapReach = 26.0;
  static const _pawReach = 8.0;
  static const _catchReach = 7.0;
  static const _leapTime = .32;
  static const _leapHeight = 5.0;

  /// A mouse less far than this to either side is in front of the cat, which
  /// then turns to neither.
  static const _inFront = 4.0;

  /// This near a place, in logical pixels, the cat is there.
  static const _arrival = 2.0;

  /// A way up or down shorter than this, in the cat's pixels, is taken
  /// side on.
  static const _shortWay = 4.0;

  /// The slopes at which the cat turns its face or its back, and at which
  /// it turns side on again; between them it stays as it is.
  static const _steep = .35;
  static const _level = .2;

  /// After a gap between frames, time goes on by no more than this.
  static const _longestStep = .1;

  static const dustLife = .45;
  static const heartLife = .7;

  final Random _random;

  /// What is falling or on the floor, in the order it was dropped.
  final treats = <Treat>[];
  final dust = <CatMoment>[];
  final hearts = <CatMoment>[];

  /// Whether any session is working, or waits on its reader.
  bool astir = false;

  Offset spot = const Offset(.3, .5);
  bool facesRight = true;
  CatPose pose = CatPose.sit;
  CatView _view = CatView.side;
  _Errand? _errand;

  /// Seconds lived, and the floor covered in the cat's own pixels.
  double _clock = 0;
  double _gone = 0;

  double get clock => _clock;

  /// How high the cat is off the floor in a leap, in its own pixels.
  double get lift => switch (_errand) {
    _Hunt(:final leap?) => sin(leap.done * pi) * _leapHeight,
    _ => 0,
  };

  CatView get view => pose.moves ? _view : CatView.side;

  /// Which drawing of its pose the cat is at. On its way it keeps time with
  /// the floor covered, so a planted foot stays where it stands.
  int get beat {
    final beats = switch (CatArt.cellsABeat(pose)) {
      final cells? => _gone / cells,
      null => _clock * _beatsASecond(pose),
    };
    return beats.floor() % CatArt.beats;
  }

  static double _beatsASecond(CatPose pose) => switch (pose) {
    CatPose.eat || CatPose.crouch => 10,
    CatPose.bat => 8,
    _ => 3,
  };

  /// Drops a helping of kibble from [along] the pane, 0 to 1, to somewhere
  /// on the floor.
  void drop(double along) => treats.add(Kibble(from: along, spot: _anywhere));

  /// Drops a fish from [along] the pane, 0 to 1, to somewhere on the floor.
  void dropFish(double along) => treats.add(Fish(from: along, spot: _anywhere));

  /// Drops a ball of yarn from [along] the pane, 0 to 1, to somewhere on
  /// the floor.
  void dropYarn(double along) => treats.add(Yarn(from: along, spot: _anywhere));

  /// Drops a mouse from [along] the pane, 0 to 1, to somewhere on the floor.
  void dropMouse(double along) =>
      treats.add(Mouse(from: along, spot: _anywhere));

  Offset get _anywhere => Offset(_random.nextDouble(), _random.nextDouble());

  void advance(double seconds, CatRoom room) {
    final step = min(seconds, _longestStep);
    _clock += step;
    for (final treat in treats) {
      _stir(treat, step, room);
    }
    for (final moments in [dust, hearts]) {
      for (final moment in moments) {
        moment._age += step;
      }
      moments.removeWhere((moment) => moment.spent >= 1);
    }
    _live(step, room);
  }

  /// Has [treat] fall, or go about if it is on the floor and can.
  void _stir(Treat treat, double step, CatRoom room) {
    if (!treat.landed) {
      treat.drop(step);
      if (treat.landed) dust.add(CatMoment(treat.spot, dustLife));
      return;
    }
    switch (treat) {
      case Mouse():
        treat.scurry(step, room.at(spot), room, _random);
      case Yarn():
        treat.roll(step, room);
      case Food():
        break;
    }
  }

  void _live(double step, CatRoom room) {
    final want = _wanted;
    var errand = _errand;
    if (errand == null || errand.want != want) {
      errand = _errand = _choose(want);
      if (_goal(errand, room) case final goal?) _face(goal, room);
    }
    if (errand is _Hunt) return _hunt(errand, step, room);
    // Asked again every frame: a pane resized meanwhile moves the goal.
    if (!_reach(errand, step, room)) return;
    pose = errand.pose;
    errand.time -= step;
    if (errand.treat case final treat?) _face(room.at(treat.spot), room);
    switch (errand.treat) {
      case final Food food:
        food.left = max(errand.time / food.mealTime, 0);
      case final Yarn yarn:
        yarn.stop();
      case Mouse() || null:
        break;
    }
    if (errand.time <= 0) _finish(errand);
  }

  _Want get _wanted {
    if (treats.isNotEmpty) return _Want.treat;
    return astir ? _Want.roam : _Want.sleep;
  }

  _Errand _choose(_Want want) {
    switch (want) {
      case _Want.treat:
        return switch (treats.where((treat) => treat.landed).firstOrNull) {
          null || Yarn(rolling: true) => _Errand(want, CatPose.sit, _waitTime),
          final Mouse mouse => _Hunt(mouse, _holdTime),
          final Yarn yarn => _Errand(want, CatPose.bat, _batTime, treat: yarn),
          final Food food => _Errand(
            want,
            CatPose.eat,
            food.mealTime,
            treat: food,
          ),
        };
      case _Want.roam:
        return _Errand(
          want,
          CatPose.sit,
          _restTime + _random.nextDouble() * _restSpread,
          spot: _anywhere,
        );
      case _Want.sleep:
        return _Errand(want, CatPose.sleep, double.infinity, spot: CatRoom.rug);
    }
  }

  void _finish(_Errand errand) {
    _errand = null;
    if (errand.treat case final had?) {
      if (had is Yarn) {
        had.pat(toRight: facesRight, random: _random);
        if (!had.done) return;
      }
      treats.remove(had);
      hearts.add(CatMoment(had.spot, heartLife));
    }
  }

  void _hunt(_Hunt hunt, double step, CatRoom room) {
    final mouse = hunt.mouse;
    if (mouse.caught) {
      pose = CatPose.crouch;
      hunt.time -= step;
      if (hunt.time <= 0) _finish(hunt);
      return;
    }
    mouse.hunted += step;
    if (hunt.leap case final leap?) return _fly(hunt, leap, step, room);
    if (hunt.pause > 0) {
      pose = CatPose.crouch;
      hunt.pause -= step;
    } else if (mouse.hunted < _watchTime) {
      _watch(mouse, room);
    } else {
      _chase(hunt, step, room);
    }
  }

  void _watch(Mouse mouse, CatRoom room) {
    pose = CatPose.crouch;
    final at = room.at(mouse.spot);
    final aside = (at.dx - room.at(spot).dx).abs();
    if (aside > _inFront * room.scale) _face(at, room);
  }

  /// Runs after the mouse, and leaps once it is near enough.
  void _chase(_Hunt hunt, double step, CatRoom room) {
    final mouse = hunt.mouse..fleeing = true;
    final prey = room.at(mouse.spot);
    final goal = _beside(prey, room, _pawReach);
    final pace = max(_runPace, room.size.width / _crossTime / room.scale);
    final there = _go(goal, step, room, CatPose.run, pace);
    final from = room.at(spot);
    if (!there && CatRoom.apart(goal, from) >= _leapReach * room.scale) return;
    // Already nearer than that, it goes no way back.
    final near = (prey.dx - from.dx).abs() <= _pawReach * room.scale;
    final landing = Offset(near ? from.dx : goal.dx, goal.dy);
    hunt.leap = _Leap(spot, room.spotAt(landing));
    facesRight = prey.dx >= landing.dx;
    _turn(landing - from, room);
    mouse.startle();
  }

  /// Goes on with [leap]; at its end the mouse is under the paws, or away.
  void _fly(_Hunt hunt, _Leap leap, double step, CatRoom room) {
    pose = CatPose.leap;
    leap.done = min(leap.done + step / _leapTime, 1);
    spot = Offset.lerp(leap.from, leap.to, leap.done)!;
    if (leap.done < 1) return;
    hunt.leap = null;
    dust.add(CatMoment(spot, dustLife));
    final mouse = hunt.mouse;
    final ahead = (facesRight ? _pawReach : -_pawReach) * room.scale;
    final paws = room.at(spot).translate(ahead, 0);
    final off = CatRoom.apart(paws, room.at(mouse.spot));
    // A mouse too tired to run is caught wherever the pane has it.
    if (off < _catchReach * room.scale || mouse.tired) {
      mouse
        ..caught = true
        ..spot = room.spotAt(paws.translate(0, 1));
    } else {
      hunt.pause = _missTime;
    }
  }

  /// Where [errand] takes the cat, in a pane laid out as [room]; null when
  /// it stays where it is.
  Offset? _goal(_Errand errand, CatRoom room) {
    if (errand.treat case final treat?) {
      final reach = treat is Yarn ? _batReach : _mouthReach;
      return _beside(room.at(treat.spot), room, reach);
    }
    if (errand.spot case final spot?) {
      final at = room.at(spot);
      return Offset(room.clear(at.dx), at.dy);
    }
    return null;
  }

  /// Within [reach] of the cat's pixels of [treat], on the side the cat
  /// comes from unless the pane ends there.
  Offset _beside(Offset treat, CatRoom room, double reach) {
    final off = reach * room.scale;
    final side = room.at(spot).dx <= treat.dx ? -off : off;
    final near = treat.dx + side;
    final far = treat.dx - side;
    final crowded = room.clear(near) != near && room.clear(far) == far;
    return Offset(
      room.clear(crowded ? far : near),
      max(treat.dy - 1, room.farthest),
    );
  }

  /// Takes one step on [errand]; true once the cat is where it leads.
  bool _reach(_Errand errand, double step, CatRoom room) {
    final goal = _goal(errand, room);
    if (goal == null) return true;
    return errand.want == _Want.treat
        ? _go(goal, step, room, CatPose.run, _runPace)
        : _go(goal, step, room, CatPose.walk, _walkPace);
  }

  /// Takes one step towards [goal] in [gait], at [speed] of the cat's pixels
  /// a second; true once the cat is there.
  bool _go(Offset goal, double step, CatRoom room, CatPose gait, double speed) {
    final pace = speed * room.scale * step;
    final from = room.at(spot);
    if (CatRoom.apart(goal, from) <= max(_arrival, pace)) {
      spot = room.spotAt(goal);
      return true;
    }
    pose = gait;
    _stride(_bend(from, goal, room), from, pace, room);
    return false;
  }

  /// Where to head for on the way to [goal]: along the floor's own slant
  /// first, then straight across. A way steeper than the slant goes out
  /// along one slant and back along the other.
  Offset _bend(Offset from, Offset goal, CatRoom room) {
    final down = goal.dy - from.dy;
    final across = goal.dx - from.dx;
    final run = down.abs() / CatRoom.lean;
    if (down.abs() <= _arrival) return goal;
    final way = across.abs() >= run ? across.sign : _outward(from.dx, room);
    return Offset(from.dx + way * run, goal.dy);
  }

  /// The way the cat already faces, until it nears a side of the pane.
  double _outward(double x, CatRoom room) {
    final edge = min(room.clear(0), room.size.width / 4);
    if (x < edge) return 1;
    if (x > room.size.width - edge) return -1;
    return facesRight ? 1 : -1;
  }

  /// Goes [pace] over the floor from [from] towards [to].
  void _stride(Offset to, Offset from, double pace, CatRoom room) {
    final way = to - from;
    final share = pace / max(pace, CatRoom.apart(to, from));
    if (way.dx.abs() > 1) facesRight = way.dx > 0;
    _turn(way, room);
    _gone +=
        max(way.dx.abs(), way.dy.abs() / CatRoom.lean) * share / room.scale;
    spot = room.spotAt(from + way * share);
  }

  /// Shows the side of the cat that goes with heading [way].
  void _turn(Offset way, CatRoom room) {
    if (way.dy.abs() < _shortWay * room.scale) {
      _view = CatView.side;
      return;
    }
    final slope = way.dy.abs() / max(way.dx.abs(), 1);
    if (slope > _steep) {
      _view = way.dy < 0 ? CatView.back : CatView.front;
    } else if (slope < _level) {
      _view = CatView.side;
    }
  }

  void _face(Offset point, CatRoom room) =>
      facesRight = point.dx >= room.at(spot).dx;
}
