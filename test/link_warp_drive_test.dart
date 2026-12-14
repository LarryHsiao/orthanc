import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_warp_drive.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _second = Duration(seconds: 1);
const _size = Size(1060, 200);

LinkMember _member(String id, ProgramState state) =>
    LinkMember(id: id, name: 'session $id', state: state);

WarpDrive _flying(List<LinkMember> members) =>
    WarpDrive(random: Random(7))..sync(members);

/// [drive] after [seconds] one-second steps.
WarpDrive _after(WarpDrive drive, int seconds) {
  for (var k = 0; k < seconds; k++) {
    drive.advance(_second);
  }
  return drive;
}

void main() {
  test('the ship settles at one warp for each working session', () {
    const expected = 3;
    final drive = _flying([
      for (var i = 0; i < 3; i++) _member('w$i', ProgramState.working),
      for (var i = 0; i < 5; i++) _member('i$i', ProgramState.idle),
    ]);

    expect(_after(drive, 30).speed.round(), expected);
  });

  test('more working sessions fly faster', () {
    const expected = true;
    final one = _after(_flying([_member('a', ProgramState.working)]), 30);
    final three = _after(
      _flying([
        for (var i = 0; i < 3; i++) _member('$i', ProgramState.working),
      ]),
      30,
    );

    expect(three.speed > one.speed, expected);
  });

  test('a ship with no working session drifts to a stop', () {
    const expected = 0;
    final drive = _flying([_member('a', ProgramState.working)]);
    _after(drive, 30);

    drive.sync([_member('a', ProgramState.done)]);

    expect(_after(drive, 60).speed.round(), expected);
  });

  test('an answer kicks the ship faster for a while', () {
    const expected = true;
    final calm = _after(_flying([_member('a', ProgramState.working)]), 30);
    final kicked = _after(_flying([_member('a', ProgramState.working)]), 30);

    kicked.answer('a');
    calm.advance(_second);
    kicked.advance(_second);

    expect(kicked.speed > calm.speed, expected);
  });

  test('an answer counts for its session', () {
    const expected = 2;
    final drive = _flying([_member('a', ProgramState.working)]);

    drive
      ..answer('a')
      ..answer('a');

    expect(drive.answers('a'), expected);
  });

  test('an answer for a session not linked is ignored', () {
    const expected = 0;
    final drive = _flying([_member('a', ProgramState.working)]);

    drive.answer('gone');

    expect(drive.answers('a'), expected);
  });

  test('an engine cools once its session stops working', () {
    const expected = 0;
    final drive = _flying([_member('a', ProgramState.working)]);

    drive.sync([_member('a', ProgramState.blocked)]);

    expect(_after(drive, 5).fire('a').round(), expected);
  });

  test('a session keeps its count across a sync', () {
    const expected = 1;
    final drive = _flying([_member('a', ProgramState.working)]);
    drive.answer('a');

    drive.sync([
      _member('a', ProgramState.done),
      _member('b', ProgramState.idle),
    ]);

    expect(drive.answers('a'), expected);
  });

  test('a point under an engine finds its session', () {
    const expected = 'b';
    final drive = _flying([
      _member('a', ProgramState.working),
      _member('b', ProgramState.idle),
      _member('c', ProgramState.done),
    ]);

    expect(drive.memberAt(drive.engineAt('b', _size), _size), expected);
  });

  test('a point up in the stars finds no session', () {
    const expected = null;
    final drive = _flying([_member('a', ProgramState.working)]);

    expect(drive.memberAt(Offset(_size.width / 2, 4), _size), expected);
  });

  test('a session that leaves is dropped', () {
    const expected = null;
    final drive = _flying([
      _member('a', ProgramState.working),
      _member('b', ProgramState.idle),
    ]);

    drive.sync([_member('a', ProgramState.working)]);

    expect(
      drive.memberAt(Offset(_size.width * .9, _size.height - 10), _size),
      expected,
    );
  });

  testWidgets('paints an overflowing roster without fault', (tester) async {
    const expected = null;
    final drive = _flying([
      for (var i = 0; i < 14; i++)
        LinkMember(
          id: '$i',
          name: 'a session name long enough to need an ellipsis $i',
          state: ProgramState.values[i % ProgramState.values.length],
        ),
    ]);
    drive
      ..answer('0')
      ..hover('6');
    for (var k = 0; k < 3; k++) {
      drive.advance(const Duration(milliseconds: 300));
      final recorder = PictureRecorder();
      drive.paint(
        Canvas(recorder),
        const Size(560, 200),
        LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
      );
      recorder.endRecording().dispose();
    }
    drive.dispose();

    expect(tester.takeException(), expected);
  });
}
