import 'dart:math';
import 'dart:ui';

import 'link_cat_art.dart';
import 'link_cat_room.dart';

/// A helping of kibble, on its way to the floor or lying there.
class Kibble {
  Kibble({required this.from, required this.spot});

  /// How long a helping falls, in seconds.
  static const fall = .75;

  /// Where along the pane it falls from, from 0 to 1.
  final double from;

  /// Where on the floor it lands.
  final Offset spot;

  double _air = 0;

  /// How much of it is not eaten yet, from 1 down to 0.
  double left = 1;

  /// How far it has fallen, from 0 to 1.
  double get fallen => min(_air / fall, 1);

  bool get landed => _air >= fall;
}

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
enum _Want { sleep, roam, eat }

/// One thing the cat has set out to do: go to a spot, or to [kibble], and
/// there hold [pose] for [time] seconds.
class _Errand {
  _Errand(this.want, this.pose, this.time, {this.spot, this.kibble});

  final _Want want;
  final CatPose pose;
  final Offset? spot;
  final Kibble? kibble;
  double time;
}

/// The cat's day: it naps on the rug while every session rests, strolls
/// about while one is working or waits on its reader, and runs to eat
/// whatever kibble lands, the first dropped first.
class CatLife {
  CatLife(this._random);

  /// Seconds a whole helping takes to eat.
  static const _mealTime = 2.2;

  /// How long the cat waits before looking again whether kibble has landed.
  static const _waitTime = .15;
  static const _restTime = 2.0;
  static const _restSpread = 3.0;

  /// Paces, in the cat's own pixels a second.
  static const _walkPace = 22.0;
  static const _runPace = 85.0;

  /// The cat eats standing this many of its pixels from the kibble.
  static const _mouthReach = 8.5;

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
  final kibble = <Kibble>[];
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

  static double _beatsASecond(CatPose pose) => pose == CatPose.eat ? 10 : 3;

  /// Drops a helping of kibble from [along] the pane, 0 to 1, to somewhere
  /// on the floor.
  void drop(double along) => kibble.add(
    Kibble(
      from: along,
      spot: Offset(_random.nextDouble(), _random.nextDouble()),
    ),
  );

  void advance(double seconds, CatRoom room) {
    final step = min(seconds, _longestStep);
    _clock += step;
    _fall(step);
    for (final moments in [dust, hearts]) {
      for (final moment in moments) {
        moment._age += step;
      }
      moments.removeWhere((moment) => moment.spent >= 1);
    }
    _live(step, room);
  }

  void _fall(double step) {
    for (final helping in kibble) {
      if (helping.landed) continue;
      helping._air += step;
      if (helping.landed) dust.add(CatMoment(helping.spot, dustLife));
    }
  }

  void _live(double step, CatRoom room) {
    final want = _wanted;
    var errand = _errand;
    if (errand == null || errand.want != want) {
      errand = _errand = _choose(want);
      if (_goal(errand, room) case final goal?) _face(goal, room);
    }
    // Asked again every frame: a pane resized meanwhile moves the goal.
    if (!_reach(errand, step, room)) return;
    if (errand.kibble case final helping?) _face(room.at(helping.spot), room);
    pose = errand.pose;
    errand.time -= step;
    errand.kibble?.left = max(errand.time / _mealTime, 0);
    if (errand.time <= 0) _finish(errand);
  }

  _Want get _wanted {
    if (kibble.isNotEmpty) return _Want.eat;
    return astir ? _Want.roam : _Want.sleep;
  }

  _Errand _choose(_Want want) {
    switch (want) {
      case _Want.eat:
        final helping = kibble.where((helping) => helping.landed).firstOrNull;
        if (helping == null) return _Errand(want, CatPose.sit, _waitTime);
        return _Errand(want, CatPose.eat, _mealTime, kibble: helping);
      case _Want.roam:
        return _Errand(
          want,
          CatPose.sit,
          _restTime + _random.nextDouble() * _restSpread,
          spot: Offset(_random.nextDouble(), _random.nextDouble()),
        );
      case _Want.sleep:
        return _Errand(want, CatPose.sleep, double.infinity, spot: CatRoom.rug);
    }
  }

  void _finish(_Errand errand) {
    _errand = null;
    if (errand.kibble case final eaten?) {
      kibble.remove(eaten);
      hearts.add(CatMoment(eaten.spot, heartLife));
    }
  }

  /// Where [errand] takes the cat, in a pane laid out as [room]; null when
  /// it stays where it is.
  Offset? _goal(_Errand errand, CatRoom room) {
    if (errand.kibble case final helping?) {
      return _beside(room.at(helping.spot), room);
    }
    if (errand.spot case final spot?) {
      final at = room.at(spot);
      return Offset(room.clear(at.dx), at.dy);
    }
    return null;
  }

  /// Within a mouth's reach of [food], on the side the cat comes from
  /// unless the pane ends there.
  Offset _beside(Offset food, CatRoom room) {
    final reach = _mouthReach * room.scale;
    final side = room.at(spot).dx <= food.dx ? -reach : reach;
    final near = food.dx + side;
    final far = food.dx - side;
    final crowded = room.clear(near) != near && room.clear(far) == far;
    return Offset(room.clear(crowded ? far : near), food.dy - 1);
  }

  /// Takes one step on [errand]; true once the cat is where it leads.
  bool _reach(_Errand errand, double step, CatRoom room) {
    final goal = _goal(errand, room);
    if (goal == null) return true;
    final running = errand.want == _Want.eat;
    final pace = (running ? _runPace : _walkPace) * room.scale * step;
    final from = room.at(spot);
    if (CatRoom.apart(goal, from) <= max(_arrival, pace)) {
      spot = room.spotAt(goal);
      return true;
    }
    pose = running ? CatPose.run : CatPose.walk;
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
