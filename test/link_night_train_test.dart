import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_night_train.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _second = Duration(seconds: 1);
const _size = Size(1060, 200);

LinkMember _member(String id, ProgramState state) =>
    LinkMember(id: id, name: 'session $id', state: state);

NightTrain _running(List<LinkMember> members) =>
    NightTrain(random: Random(7))..sync(members);

/// [train] after [seconds] one-second steps.
NightTrain _after(NightTrain train, int seconds) {
  for (var k = 0; k < seconds; k++) {
    train.advance(_second);
  }
  return train;
}

void _paintFrames(NightTrain train, Size size, int frames) {
  final palette = LinkPalette.of(
    terminalThemeFor(TerminalColorScheme.defaultScheme),
  );
  for (var k = 0; k < frames; k++) {
    train.advance(const Duration(milliseconds: 300));
    final recorder = PictureRecorder();
    train.paint(Canvas(recorder), size, palette);
    recorder.endRecording().dispose();
  }
}

void main() {
  test('the train settles at its pace for each working session', () {
    const expected = 3 * NightTrain.perWorking;
    final train = _running([
      for (var i = 0; i < 3; i++) _member('w$i', ProgramState.working),
      for (var i = 0; i < 5; i++) _member('i$i', ProgramState.idle),
    ]);

    expect(_after(train, 40).speed.roundToDouble(), expected);
  });

  test('more working sessions run faster', () {
    const expected = true;
    final one = _after(_running([_member('a', ProgramState.working)]), 30);
    final three = _after(
      _running([
        for (var i = 0; i < 3; i++) _member('$i', ProgramState.working),
      ]),
      30,
    );

    expect(three.speed > one.speed, expected);
  });

  test('a train with no working session rolls to a stop', () {
    const expected = 0;
    final train = _running([_member('a', ProgramState.working)]);
    _after(train, 30);

    train.sync([_member('a', ProgramState.done)]);

    expect(_after(train, 60).speed.round(), expected);
  });

  test('an answer kicks the train faster for a while', () {
    const expected = true;
    final calm = _after(_running([_member('a', ProgramState.working)]), 30);
    final kicked = _after(_running([_member('a', ProgramState.working)]), 30);

    kicked.answer('a');
    calm.advance(_second);
    kicked.advance(_second);

    expect(kicked.speed > calm.speed, expected);
  });

  test('answers in a burst kick the train no further than the cap', () {
    const expected = true;
    const ceiling = NightTrain.perWorking + NightTrain.kickCap;
    final train = _after(_running([_member('a', ProgramState.working)]), 40);

    for (var k = 0; k < 10; k++) {
      train.answer('a');
    }
    for (var k = 0; k < 60; k++) {
      train.advance(const Duration(milliseconds: 100));
    }

    expect(train.speed <= ceiling, expected);
  });

  test('an answer counts for its session', () {
    const expected = 2;
    final train = _running([_member('a', ProgramState.working)]);

    train
      ..answer('a')
      ..answer('a');

    expect(train.answers('a'), expected);
  });

  test('a failed session does not count an answer', () {
    const expected = 0;
    final train = _running([_member('a', ProgramState.error)]);

    train.answer('a');

    expect(train.answers('a'), expected);
  });

  test('an answer for a session not linked is ignored', () {
    const expected = 0;
    final train = _running([_member('a', ProgramState.working)]);

    train.answer('gone');

    expect(train.answers('a'), expected);
  });

  test('a working carriage keeps its pantograph at the wire', () {
    const expected = 1;
    final train = _running([_member('a', ProgramState.working)]);

    expect(_after(train, 5).arm('a').round(), expected);
  });

  test('a pantograph folds once its session stops working', () {
    const expected = 0;
    final train = _running([_member('a', ProgramState.working)]);

    train.sync([_member('a', ProgramState.blocked)]);

    expect(_after(train, 5).arm('a').round(), expected);
  });

  test('a pantograph rises once its session starts working', () {
    const expected = 1;
    final train = _running([_member('a', ProgramState.idle)]);

    train.sync([_member('a', ProgramState.working)]);

    expect(_after(train, 5).arm('a').round(), expected);
  });

  test('a session keeps its count across a sync', () {
    const expected = 1;
    final train = _running([_member('a', ProgramState.working)]);
    train.answer('a');

    train.sync([
      _member('a', ProgramState.done),
      _member('b', ProgramState.idle),
    ]);

    expect(train.answers('a'), expected);
  });

  test('a point on a carriage finds its session', () {
    const expected = 'b';
    final train = _running([
      _member('a', ProgramState.working),
      _member('b', ProgramState.idle),
      _member('c', ProgramState.done),
    ]);

    expect(train.memberAt(train.carAt('b', _size), _size), expected);
  });

  test('the first carriage rides right behind the locomotive', () {
    const expected = true;
    final train = _running([
      _member('a', ProgramState.working),
      _member('b', ProgramState.idle),
    ]);

    expect(train.carAt('a', _size).dx > train.carAt('b', _size).dx, expected);
  });

  test('a point on open track ahead of the train finds no session', () {
    const expected = null;
    final train = _running([_member('a', ProgramState.working)]);
    final carriage = train.carAt('a', _size);

    expect(
      train.memberAt(Offset(_size.width - 2, carriage.dy), _size),
      expected,
    );
  });

  test('a point up in the sky finds no session', () {
    const expected = null;
    final train = _running([_member('a', ProgramState.working)]);

    expect(
      train.memberAt(Offset(train.carAt('a', _size).dx, 4), _size),
      expected,
    );
  });

  test('a session that leaves is dropped', () {
    const expected = null;
    final train = _running([
      _member('a', ProgramState.working),
      _member('b', ProgramState.idle),
    ]);
    final wasB = train.carAt('b', _size);

    train.sync([_member('a', ProgramState.working)]);

    expect(train.memberAt(wasB, _size), expected);
  });

  test('the rearmost of an overflowing roster stays in the pane', () {
    const expected = true;
    const narrow = Size(560, 200);
    final train = _running([
      for (var i = 0; i < 14; i++) _member('$i', ProgramState.idle),
    ]);

    expect(train.carAt('13', narrow).dx > 0, expected);
  });

  testWidgets('long names keep their plates apart however tight the train', (
    tester,
  ) async {
    const expected = <String>[];
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );
    final overlaps = <String>[];
    for (final (size, count) in const [
      (Size(1060, 200), 6),
      (Size(1060, 200), 22),
      (Size(420, 200), 5),
      (Size(1060, 200), 60),
    ]) {
      final train = _running([
        for (var i = 0; i < count; i++)
          LinkMember(
            id: '$i',
            name: 'a session name long enough to need an ellipsis $i',
            state: ProgramState.working,
          ),
      ]);
      final plates = [
        for (var i = 0; i < count; i++) train.plateOf('$i', size, palette),
      ];
      for (var k = 1; k < plates.length; k++) {
        if (plates[k].right > plates[k - 1].left) overlaps.add('$size:$k');
      }
      train.dispose();
    }

    expect(overlaps, expected);
  });

  testWidgets('paints an overflowing roster without fault', (tester) async {
    const expected = null;
    final train = _running([
      for (var i = 0; i < 14; i++)
        LinkMember(
          id: '$i',
          name: 'a session name long enough to need an ellipsis $i',
          state: ProgramState.values[i % ProgramState.values.length],
        ),
    ]);
    train
      ..answer('0')
      ..hover('6');

    _paintFrames(train, const Size(560, 200), 3);
    train.dispose();

    expect(tester.takeException(), expected);
  });

  testWidgets('paints an empty roster without fault', (tester) async {
    const expected = null;
    final train = _running([]);

    _paintFrames(train, _size, 2);
    train.dispose();

    expect(tester.takeException(), expected);
  });
}
