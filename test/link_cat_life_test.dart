import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat_art.dart';
import 'package:orthanc/link_cat_life.dart';
import 'package:orthanc/link_cat_room.dart';
import 'package:orthanc/link_cat_treats.dart';

const _frame = 1 / 60;
final _room = CatRoom(const Size(1060, 200));

/// Lives [seconds] on, a frame at a time, calling [each] after every frame.
void _live(
  CatLife life,
  double seconds, {
  CatRoom? room,
  void Function()? each,
}) {
  for (var t = 0.0; t < seconds; t += _frame) {
    life.advance(_frame, room ?? _room);
    each?.call();
  }
}

/// How many seconds until [done], or null when it never is within [limit].
double? _until(CatLife life, bool Function() done, {double limit = 60}) {
  for (var t = 0.0; t < limit; t += _frame) {
    if (done()) return t;
    life.advance(_frame, _room);
  }
  return null;
}

extension on CatLife {
  Mouse get mouse => treats.whereType<Mouse>().single;
}

void main() {
  test('while every session rests, the cat goes to sleep on the rug', () {
    const expected = CatPose.sleep;
    final life = CatLife(Random(1));

    _live(life, 30);

    expect(life.pose, expected);
    expect((life.spot - CatRoom.rug).distance, lessThan(.02));
  });

  test('while a session works, the cat strolls and sits, and never sleeps', () {
    const expected = {CatPose.walk, CatPose.sit};
    final life = CatLife(Random(1))..astir = true;
    final seen = <CatPose>{};

    _live(life, 60, each: () => seen.add(life.pose));

    expect(seen, expected);
  });

  test('the cat wakes for kibble, runs to it and eats it all', () {
    const expected = [CatPose.run, CatPose.eat, CatPose.sleep];
    final life = CatLife(Random(4));
    _live(life, 30);

    life.drop(.1);
    final seen = <CatPose>[];
    _live(
      life,
      30,
      each: () {
        if (life.pose == CatPose.sit || life.pose == CatPose.walk) return;
        if (seen.lastOrNull != life.pose) seen.add(life.pose);
      },
    );

    expect(seen, expected);
    expect(life.treats, isEmpty);
  });

  test('a helping is still in the air at first, then lands with dust', () {
    const expected = (air: false, landed: true, dust: 1);
    final life = CatLife(Random(1))..drop(.5);
    final helping = life.treats.single;
    final inAir = helping.landed;

    _live(life, Treat.fall + _frame);

    expect((
      air: inAir,
      landed: helping.landed,
      dust: life.dust.length,
    ), expected);
  });

  test('what dropped first is eaten first', () {
    final life = CatLife(Random(3));
    for (var k = 0; k < 4; k++) {
      life.drop(k / 4);
    }
    final expected = [...life.treats];
    final eaten = <Treat>[];

    _live(
      life,
      60,
      each: () => eaten.addAll(
        expected.where(
          (helping) =>
              !life.treats.contains(helping) && !eaten.contains(helping),
        ),
      ),
    );

    expect(eaten, expected);
  });

  test('a helping is gone within fifteen seconds wherever it lands', () {
    const expected = <int>[];
    final slow = <int>[];
    for (var seed = 0; seed < 100; seed++) {
      final life = CatLife(Random(seed))..drop(.5);
      if (_until(life, () => life.treats.isEmpty, limit: 15) == null) {
        slow.add(seed);
      }
    }

    expect(slow, expected);
  });

  test('the cat eats facing its kibble', () {
    const expected = <int>[];
    final backwards = <int>[];
    for (var seed = 0; seed < 50; seed++) {
      final life = CatLife(Random(seed))..drop(.5);
      _until(life, () => life.pose == CatPose.eat);
      final ahead = life.treats.single.spot.dx >= life.spot.dx;
      if (ahead != life.facesRight) backwards.add(seed);
    }

    expect(backwards, expected);
  });

  test('a pane resized during a meal keeps the cat at its food', () {
    const expected = 8.5;
    final wider = CatRoom(const Size(1900, 200));
    final life = CatLife(Random(4))..drop(.5);
    _until(life, () => life.pose == CatPose.eat);
    final food = life.treats.single;

    _live(life, .2, room: wider);
    while (life.pose != CatPose.eat) {
      life.advance(_frame, wider);
    }

    final apart = (wider.at(food.spot) - wider.at(life.spot)).dx.abs();
    expect(apart / wider.scale, closeTo(expected, .7));
  });

  test('a mouse on the floor runs about by itself', () {
    const expected = true;
    final life = CatLife(Random(1))..dropMouse(.5);
    final mouse = life.mouse;
    _live(life, Treat.fall + _frame);
    final landed = mouse.spot;

    _live(life, 1);

    expect(mouse.spot != landed, expected);
  });

  test('the cat watches a mouse, runs, leaps and holds it', () {
    const expected = [
      CatPose.crouch,
      CatPose.run,
      CatPose.leap,
      CatPose.crouch,
    ];
    final life = CatLife(Random(4))..dropMouse(.5);
    final mouse = life.mouse;
    final seen = <CatPose>[];

    while (life.treats.isNotEmpty) {
      life.advance(_frame, _room);
      if (!mouse.landed || life.pose == CatPose.sit) continue;
      if (seen.lastOrNull != life.pose) seen.add(life.pose);
    }

    expect(seen.take(3), expected.take(3));
    expect(seen.last, expected.last);
    expect(life.hearts.length, 1);
  });

  test('the cat goes after a mouse again when it misses', () {
    const expected = true;
    final life = CatLife(Random(4))..dropMouse(.5);
    final mouse = life.mouse;
    var leaps = 0;

    var before = life.pose;
    while (!mouse.caught) {
      life.advance(_frame, _room);
      if (life.pose == CatPose.leap && before != CatPose.leap) leaps++;
      before = life.pose;
    }

    expect(leaps > 1, expected);
  });

  test('a mouse is caught within ten seconds in a pane of any size', () {
    const expected = <String>[];
    const limit = 10.0;
    final slow = <String>[];
    for (final size in const [
      Size(1, 1),
      Size(100, 60),
      Size(320, 120),
      Size(1900, 120),
      Size(1900, 300),
      Size(3400, 120),
    ]) {
      final room = CatRoom(size);
      for (var seed = 0; seed < 50; seed++) {
        final life = CatLife(Random(seed))
          ..spot = const Offset(0, .5)
          ..dropMouse(.5);
        // The far end of the pane, for the longest chase there is.
        final mouse = life.mouse..spot = const Offset(1, .5);
        _live(life, Treat.fall + limit, room: room);
        if (!mouse.caught) slow.add('$size $seed');
      }
    }

    expect(slow, expected);
  });

  test('a mouse keeps to the floor and is held in front of the cat', () {
    const expected = <int>[];
    final strayed = <int>[];
    for (var seed = 0; seed < 50; seed++) {
      final life = CatLife(Random(seed))..dropMouse(.5);
      final mouse = life.mouse;
      while (life.treats.isNotEmpty) {
        life.advance(_frame, _room);
        final at = _room.at(mouse.spot);
        final within =
            at.dx >= 0 &&
            at.dx <= _room.size.width &&
            at.dy >= _room.farthest &&
            at.dy <= _room.nearest;
        final ahead = (at.dx > _room.at(life.spot).dx) == life.facesRight;
        if (!within || mouse.caught && !ahead) strayed.add(seed);
      }
    }

    expect(strayed, expected);
  });

  test('the cat never leaps tail first', () {
    const expected = <int>[];
    final backwards = <int>[];
    for (var seed = 0; seed < 50; seed++) {
      final life = CatLife(Random(seed))..dropMouse(.5);
      while (life.treats.isNotEmpty) {
        final before = _room.at(life.spot).dx;
        life.advance(_frame, _room);
        final gone = _room.at(life.spot).dx - before;
        if (life.pose != CatPose.leap || gone.abs() < .01) continue;
        if (gone > 0 != life.facesRight) backwards.add(seed);
      }
    }

    expect(backwards, expected);
  });

  test('kibble and mice are had in the order they fell', () {
    final life = CatLife(Random(3))
      ..drop(.1)
      ..dropMouse(.5)
      ..drop(.9);
    final expected = [...life.treats];
    final had = <Treat>[];

    while (life.treats.isNotEmpty) {
      life.advance(_frame, _room);
      had.addAll(
        expected.where((t) => !life.treats.contains(t) && !had.contains(t)),
      );
    }

    expect(had, expected);
  });

  test('a pane resized during a hunt still ends in a catch', () {
    const expected = true;
    final life = CatLife(Random(4))..dropMouse(.5);
    _until(life, () => life.pose == CatPose.leap);

    _live(life, 15, room: CatRoom(const Size(320, 120)));

    expect(life.treats.isEmpty, expected);
  });

  test('the cat is off the floor only in a leap', () {
    const expected = {CatPose.leap};
    final life = CatLife(Random(4))..dropMouse(.5);
    final aloft = <CatPose>{};

    _live(
      life,
      20,
      each: () {
        if (life.lift > .01) aloft.add(life.pose);
      },
    );

    expect(aloft, expected);
  });

  test('a planted foot keeps step with the floor', () {
    const expected = 0;
    final life = CatLife(Random(2))..astir = true;
    var slipped = 0;
    var before = (_room.at(life.spot), life.beat);
    var covered = 0.0;

    _live(
      life,
      60,
      each: () {
        final now = (_room.at(life.spot), life.beat);
        if (life.pose == CatPose.walk) {
          final way = (now.$1 - before.$1) / _room.scale;
          covered += max(way.dx.abs(), way.dy.abs() / CatRoom.lean);
          if (now.$2 != before.$2) {
            if (covered > 1.6) slipped++;
            covered = 0;
          }
        } else {
          covered = 0;
        }
        before = now;
      },
    );

    expect(slipped, expected);
  });

  test('the cat keeps to the floor in every pane', () {
    const expected = <Size>{};
    final strayed = <Size>{};
    for (final size in const [
      Size(1, 1),
      Size(100, 60),
      Size(320, 120),
      Size(1900, 300),
    ]) {
      final room = CatRoom(size);
      final life = CatLife(Random(5))
        ..astir = true
        ..drop(0)
        ..drop(1);
      _live(
        life,
        40,
        room: room,
        each: () {
          final at = room.at(life.spot);
          final across = at.dx >= -1 && at.dx <= size.width + 1;
          final down = at.dy >= room.farthest - 1 && at.dy <= room.nearest + 1;
          if (!across || !down) strayed.add(size);
        },
      );
      if (life.treats.isNotEmpty) strayed.add(size);
    }

    expect(strayed, expected);
  });

  test(
    'a long gap between frames moves the cat no further than a short one',
    () {
      const expected = .1;
      final life = CatLife(Random(1))..advance(3600, _room);

      expect(life.clock, expected);
    },
  );
}
