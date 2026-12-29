import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat_art.dart';
import 'package:orthanc/link_cat_life.dart';
import 'package:orthanc/link_cat_room.dart';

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
    expect(life.kibble, isEmpty);
  });

  test('a helping is still in the air at first, then lands with dust', () {
    const expected = (air: false, landed: true, dust: 1);
    final life = CatLife(Random(1))..drop(.5);
    final helping = life.kibble.single;
    final inAir = helping.landed;

    _live(life, Kibble.fall + _frame);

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
    final expected = [...life.kibble];
    final eaten = <Kibble>[];

    _live(
      life,
      60,
      each: () => eaten.addAll(
        expected.where(
          (helping) =>
              !life.kibble.contains(helping) && !eaten.contains(helping),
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
      if (_until(life, () => life.kibble.isEmpty, limit: 15) == null) {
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
      final ahead = life.kibble.single.spot.dx >= life.spot.dx;
      if (ahead != life.facesRight) backwards.add(seed);
    }

    expect(backwards, expected);
  });

  test('a pane resized during a meal keeps the cat at its food', () {
    const expected = 8.5;
    final wider = CatRoom(const Size(1900, 200));
    final life = CatLife(Random(4))..drop(.5);
    _until(life, () => life.pose == CatPose.eat);
    final food = life.kibble.single;

    _live(life, .2, room: wider);
    while (life.pose != CatPose.eat) {
      life.advance(_frame, wider);
    }

    final apart = (wider.at(food.spot) - wider.at(life.spot)).dx.abs();
    expect(apart / wider.scale, closeTo(expected, .7));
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
      if (life.kibble.isNotEmpty) strayed.add(size);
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
