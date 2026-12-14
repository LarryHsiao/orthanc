import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_night_sky.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

/// A Link pane about a quarter of a screen high.
const _size = Size(1060, 200);

LinkMember _member(String id, [ProgramState state = ProgramState.working]) =>
    LinkMember(id: id, name: 'session $id', state: state);

List<String> _ids(int count) => [for (var i = 0; i < count; i++) '$i'];

/// A sky of [ids] laid out over [_size], as a first paint would.
NightSky _sky(List<String> ids, {int seed = 5}) {
  final sky = NightSky(random: Random(seed))
    ..sync([for (final id in ids) _member(id)]);
  for (final id in ids) {
    sky.starAt(id, _size);
  }
  return sky;
}

/// The star nearest [id]'s, of those not in [skip].
String _nearest(
  NightSky sky,
  String id,
  Iterable<String> ids, [
  Set<String> skip = const {},
]) {
  final from = sky.starAt(id, _size);
  final others =
      [
        for (final other in ids)
          if (other != id && !skip.contains(other)) other,
      ]..sort(
        (a, b) => (sky.starAt(a, _size) - from).distance.compareTo(
          (sky.starAt(b, _size) - from).distance,
        ),
      );
  return others.first;
}

void main() {
  group('the layout', () {
    test('differs from one sky to the next', () {
      const expected = true;
      final one = _sky(_ids(5), seed: 1);
      final other = _sky(_ids(5), seed: 2);

      expect(one.starAt('0', _size) != other.starAt('0', _size), expected);
    });

    test('keeps every star inside the pane', () {
      const expected = true;
      final sky = _sky(_ids(12));

      expect(
        _ids(
          12,
        ).every((id) => (Offset.zero & _size).contains(sky.starAt(id, _size))),
        expected,
      );
    });

    test('keeps stars apart enough for their names', () {
      const expected = true;
      final ids = _ids(10);
      final sky = _sky(ids);
      var closest = double.infinity;
      for (final a in ids) {
        for (final b in ids) {
          if (a == b) continue;
          closest = min(
            closest,
            (sky.starAt(a, _size) - sky.starAt(b, _size)).distance,
          );
        }
      }

      expect(closest > 40, expected);
    });

    test('a session leaving moves no other star', () {
      final sky = _sky(_ids(5));
      final expected = [
        for (final id in ['0', '1', '3', '4']) sky.starAt(id, _size),
      ];

      sky.sync([
        for (final id in ['0', '1', '3', '4']) _member(id),
      ]);

      expect([
        for (final id in ['0', '1', '3', '4']) sky.starAt(id, _size),
      ], expected);
    });

    test('a session joining moves no other star', () {
      final sky = _sky(_ids(3));
      final expected = [for (final id in _ids(3)) sky.starAt(id, _size)];

      sky.sync([for (final id in _ids(4)) _member(id)]);

      expect([for (final id in _ids(3)) sky.starAt(id, _size)], expected);
    });
  });

  group('the constellations', () {
    test('an answer draws a line to the nearest star', () {
      final ids = _ids(4);
      final sky = _sky(ids);
      final expected = [('0', _nearest(sky, '0', ids))];

      sky.answer('0');

      expect(sky.lines, expected);
    });

    test('the next answer reaches the next nearest star', () {
      final ids = _ids(10);
      final sky = _sky(ids);
      final first = _nearest(sky, '0', ids);
      final expected = [
        ('0', first),
        ('0', _nearest(sky, '0', ids, {first})),
      ];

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

    test('no star holds more than its share of lines', () {
      const expected = true;
      final ids = _ids(10);
      final sky = _sky(ids);

      for (var round = 0; round < 10 * 10; round++) {
        sky.answer('${round % 10}');
      }

      expect(
        ids.every(
          (id) =>
              sky.lines.where((l) => l.$1 == id || l.$2 == id).length <=
              NightSky.linksPerStar,
        ),
        expected,
      );
    });

    test('no line reaches across the sky', () {
      const expected = true;
      final ids = _ids(10);
      final sky = _sky(ids);
      final reach = NightSky.reachIn(_size, ids.length);

      for (var round = 0; round < 10 * 10; round++) {
        sky.answer('${round % 10}');
      }

      expect(
        sky.lines.every(
          (l) =>
              (sky.starAt(l.$1, _size) - sky.starAt(l.$2, _size)).distance <
              reach,
        ),
        expected,
      );
    });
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
    test('finds every star of a full sky', () {
      final ids = _ids(12);
      final expected = ids;
      final sky = _sky(ids);

      expect([
        for (final id in ids) sky.memberAt(sky.starAt(id, _size), _size),
      ], expected);
    });

    test('finds nothing out of reach of every star', () {
      const String? expected = null;
      final sky = _sky(['0']);
      final star = sky.starAt('0', _size);

      expect(sky.memberAt(star + const Offset(40, 0), _size), expected);
    });
  });

  testWidgets('paints a crowded sky in every state without fault', (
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
      ])
      ..hover('3');
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );
    for (final size in [_size, const Size(560, 300), const Size(40, 30)]) {
      for (var i = 0; i < 14 * 2; i++) {
        sky
          ..answer('${i % 14}')
          ..advance(const Duration(milliseconds: 150));
      }
      final recorder = PictureRecorder();
      sky.paint(Canvas(recorder), size, palette);
      recorder.endRecording().dispose();
    }
    sky.dispose();

    expect(tester.takeException(), expected);
  });
}
