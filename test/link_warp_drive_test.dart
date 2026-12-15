import 'dart:math';
import 'dart:typed_data';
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

final _palette = LinkPalette.of(
  terminalThemeFor(TerminalColorScheme.defaultScheme),
);

/// [drive] painted at [size], as raw RGBA bytes.
Future<ByteData> _pixels(WarpDrive drive, Size size) async {
  final recorder = PictureRecorder();
  drive.paint(Canvas(recorder), size, _palette);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final bytes = (await image.toByteData())!;
  picture.dispose();
  image.dispose();
  return bytes;
}

/// The colour at [at] in [pixels] of a picture [width] wide.
Color _colorAt(ByteData pixels, int width, Offset at) {
  final offset = (at.dy.toInt() * width + at.dx.toInt()) * 4;
  return Color.fromARGB(
    pixels.getUint8(offset + 3),
    pixels.getUint8(offset),
    pixels.getUint8(offset + 1),
    pixels.getUint8(offset + 2),
  );
}

/// The brightest green channel along row [y] between [left] and [right].
int _brightestAlong(ByteData pixels, int width, int y, int left, int right) {
  var brightest = 0;
  for (var x = left; x < right; x++) {
    final green =
        (_colorAt(pixels, width, Offset(x.toDouble(), y.toDouble())).g * 255)
            .round();
    brightest = max(brightest, green);
  }
  return brightest;
}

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

  test('a failed engine shows red in every frame', () async {
    const expected = true;
    final drive = _flying([_member('a', ProgramState.error)]);
    final width = _size.width.toInt();
    final reds = <bool>[];
    for (var k = 0; k < 20; k++) {
      drive.advance(const Duration(milliseconds: 50));
      final at = drive.engineAt('a', _size);
      final pixels = await _pixels(drive, _size);
      final color = _colorAt(pixels, width, at + const Offset(4, 0));
      reds.add(color.r - color.g > .15 && color.r - color.b > .15);
    }

    expect(reds.every((red) => red), expected);
  });

  test('a hovered engine brightens its name', () async {
    const expected = true;
    WarpDrive drive() => _after(_flying([_member('a', ProgramState.idle)]), 1);
    final plain = drive();
    final hovered = drive()..hover('a');
    final width = _size.width.toInt();
    final x = plain.engineAt('a', _size).dx.toInt();
    final y = _size.height.toInt() - 11;

    final plainLight = _brightestAlong(
      await _pixels(plain, _size),
      width,
      y,
      x - 20,
      x + 20,
    );
    final hoveredLight = _brightestAlong(
      await _pixels(hovered, _size),
      width,
      y,
      x - 20,
      x + 20,
    );

    expect(hoveredLight > plainLight, expected);
  });

  test('the speed bar fills as the ship speeds up', () async {
    const expected = (false, true);
    final slow = _after(_flying([_member('a', ProgramState.idle)]), 30);
    final fast = _after(
      _flying([
        for (var i = 0; i < 6; i++) _member('$i', ProgramState.working),
      ]),
      30,
    );
    final width = _size.width.toInt();
    final atQuarter = WarpDrive.speedBarAt(.25);

    final slowColor = _colorAt(await _pixels(slow, _size), width, atQuarter);
    final fastColor = _colorAt(await _pixels(fast, _size), width, atQuarter);

    expect((
      slowColor == _palette.working,
      fastColor == _palette.working,
    ), expected);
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
