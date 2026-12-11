import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_night_sky.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _size = Size(560, 300);

LinkMember _member(String id, [ProgramState state = ProgramState.working]) =>
    LinkMember(id: id, name: 'session $id', state: state);

/// Stars at their pattern places with no stray, so which is nearest is
/// known: star 1 lies nearer star 0 than star 2 does.
NightSky _sky(List<String> ids) =>
    NightSky(random: _Middle())..sync([for (final id in ids) _member(id)]);

void main() {
  test('an answer draws a line to the nearest star', () {
    const expected = [('0', '1')];
    final sky = _sky(['0', '1', '2']);

    sky.answer('0');

    expect(sky.lines, expected);
  });

  test('the next answer reaches the next nearest star', () {
    const expected = [('0', '1'), ('0', '2')];
    final sky = _sky(['0', '1', '2']);

    sky
      ..answer('0')
      ..answer('0');

    expect(sky.lines, expected);
  });

  test('a star joined to every other draws no new line', () {
    const expected = [('0', '1')];
    final sky = _sky(['0', '1']);

    sky
      ..answer('0')
      ..answer('0')
      ..answer('1');

    expect(sky.lines, expected);
  });

  test('the constellations stop growing at their cap', () {
    const expected = NightSky.lineCap;
    final sky = _sky([for (var i = 0; i < 14; i++) '$i']);

    for (var round = 0; round < 14 * 14; round++) {
      sky.answer('${round % 14}');
    }

    expect(sky.lines.length, expected);
  });

  test('an answer throws a shooting star, which burns out', () {
    const expected = (thrown: 1, after: 0);
    final sky = _sky(['0', '1'])..answer('0');
    final thrown = sky.shootingStars;

    sky.advance(const Duration(seconds: 1));

    expect((thrown: thrown, after: sky.shootingStars), expected);
  });

  test('a new line is drawn out over time, then stands whole', () {
    const expected = (drawing: .4, whole: 1.0);
    final sky = _sky(['0', '1'])..answer('0');

    sky.advance(const Duration(milliseconds: 500));
    final drawing = sky.lineGrowth.single;
    sky.advance(const Duration(seconds: 2));

    expect((drawing: drawing, whole: sky.lineGrowth.single), expected);
  });

  test('an answer for a session not linked draws nothing', () {
    const expected = (lines: 0, shooting: 0);
    final sky = _sky(['0', '1']);

    sky.answer('gone');

    expect((lines: sky.lines.length, shooting: sky.shootingStars), expected);
  });

  test('a session that leaves takes its lines and shooting stars', () {
    const expected = (lines: 0, shooting: 0);
    final sky = _sky(['0', '1'])..answer('0');

    sky.sync([_member('1')]);

    expect((lines: sky.lines.length, shooting: sky.shootingStars), expected);
  });

  test('a session staying linked keeps its lines through a sync', () {
    const expected = [('0', '1')];
    final sky = _sky(['0', '1'])..answer('0');

    sky.sync([_member('0', ProgramState.done), _member('1'), _member('2')]);

    expect(sky.lines, expected);
  });

  group('memberAt', () {
    test('finds every star of an overflowing sky', () {
      final ids = [for (var i = 0; i < 14; i++) '$i'];
      final expected = ids;
      final sky = _sky(ids);

      expect([
        for (final id in ids) sky.memberAt(sky.starAt(id, _size), _size),
      ], expected);
    });

    test('finds nothing out of reach of every star', () {
      const String? expected = null;
      final sky = _sky(['0']);

      expect(sky.memberAt(const Offset(550, 290), _size), expected);
    });
  });

  testWidgets('paints an overflowing sky in every state without fault', (
    tester,
  ) async {
    const expected = null;
    final sky = NightSky(random: Random(9))
      ..sync([
        for (var i = 0; i < 14; i++)
          LinkMember(
            id: '$i',
            name: 'a session name long enough to need an ellipsis $i',
            state: ProgramState.values[i % ProgramState.values.length],
          ),
      ]);
    for (var i = 0; i < 14 * 2; i++) {
      sky
        ..answer('${i % 14}')
        ..advance(const Duration(milliseconds: 150));
    }

    final recorder = PictureRecorder();
    sky.paint(
      Canvas(recorder),
      _size,
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );
    recorder.endRecording().dispose();
    sky.dispose();

    expect(tester.takeException(), expected);
  });
}

/// Answers the middle of every range, so stars sit at their pattern
/// places and shooting stars fly a known course.
class _Middle implements Random {
  @override
  int nextInt(int max) => max ~/ 2;

  @override
  double nextDouble() => .5;

  @override
  bool nextBool() => false;
}
