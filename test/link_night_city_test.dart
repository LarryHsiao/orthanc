import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_night_city.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _size = Size(560, 300);

LinkMember _member(String id, [ProgramState state = ProgramState.working]) =>
    LinkMember(id: id, name: 'session $id', state: state);

NightCity _city(List<String> ids) =>
    NightCity(random: Random(5))..sync([for (final id in ids) _member(id)]);

void main() {
  test('a new building stands the starting floors tall', () {
    const expected = NightCity.startFloors;

    expect(_city(['a']).floors('a'), expected);
  });

  test('an answer raises one more floor', () {
    const expected = NightCity.startFloors + 2;
    final city = _city(['a']);

    city
      ..answer('a')
      ..answer('a');

    expect(city.floors('a'), expected);
  });

  test('a building keeps rising with no top floor', () {
    const expected = NightCity.startFloors + 100;
    final city = _city(['a']);

    for (var k = 0; k < 100; k++) {
      city.answer('a');
    }

    expect(city.floors('a'), expected);
  });

  test('an answer for a session not linked raises nothing', () {
    const expected = NightCity.startFloors;
    final city = _city(['a']);

    city.answer('gone');

    expect(city.floors('a'), expected);
  });

  test('a new floor is carried down, then stands', () {
    const expected = (carried: 0.0, landed: 1.0);
    final city = _city(['a'])..answer('a');
    final carried = city.carry('a');

    city.advance(const Duration(seconds: 1));

    expect((carried: carried, landed: city.carry('a')), expected);
  });

  test('a floor on the hook is not yet part of the building', () {
    const expected = NightCity.startFloors;
    final city = _city(['a'])..answer('a');
    final floor = NightCity.floorHeight(_size, NightCity.startFloors + 1);

    expect(city.bodyRect('a', _size).height / floor, expected);
  });

  group('the crane', () {
    test('stands over a working site and a blocked one', () {
      const expected = [1.0, 1.0];
      final city = NightCity(random: Random(5))
        ..sync([_member('a'), _member('b', ProgramState.blocked)]);

      expect([city.crane('a'), city.crane('b')], expected);
    });

    test('is taken down once the site is done', () {
      const expected = true;
      final city = _city(['a'])
        ..sync([_member('a', ProgramState.done)])
        ..advance(const Duration(seconds: 2));

      expect(city.crane('a') < .01, expected);
    });

    test('is put up to set down a floor answered after the site is done', () {
      const expected = true;
      final city = NightCity(random: Random(5))
        ..sync([_member('a', ProgramState.done)])
        ..answer('a')
        ..advance(const Duration(milliseconds: 300));

      expect(city.crane('a') > .5, expected);
    });
  });

  test('a session staying linked keeps its floors through a sync', () {
    const expected = NightCity.startFloors + 1;
    final city = _city(['a'])..answer('a');

    city.sync([_member('a', ProgramState.done), _member('b')]);

    expect(city.floors('a'), expected);
  });

  test('a session that leaves is dropped', () {
    const expected = ['b'];
    final city = _city(['a', 'b']);

    city.sync([_member('b')]);

    expect(city.members.map((m) => m.id).toList(), expected);
  });

  group('floorHeight', () {
    test('is full height where a young city fits', () {
      const expected = NightCity.fullFloorHeight;

      expect(NightCity.floorHeight(_size, NightCity.startFloors), expected);
    });

    test('shrinks in a short pane so a young city still fits', () {
      const expected = (120 - 22 - 46) / NightCity.minScaleFloors;

      expect(NightCity.floorHeight(const Size(560, 120), 3), expected);
    });

    test('shrinks as the tallest building outgrows the pane', () {
      const expected = (300 - 22 - 46) / 40;

      expect(NightCity.floorHeight(_size, 40), expected);
    });
  });

  group('the street', () {
    test('a building grows no wider than its lot in a wide pane', () {
      const expected = true;
      final city = _city(['a']);

      expect(
        city.bodyRect('a', const Size(1200, 300)).width <=
            NightCity.maxLot - 10,
        expected,
      );
    });

    test('a short street stands in the middle of the pane', () {
      const expected = 600.0;
      final city = _city(['a', 'b']);
      const size = Size(1200, 300);

      final middle =
          (city.bodyRect('a', size).center.dx +
              city.bodyRect('b', size).center.dx) /
          2;

      expect(middle, expected);
    });

    test('a click on the empty ground beside a short street finds nothing', () {
      const String? expected = null;
      final city = _city(['a', 'b']);

      expect(
        city.memberAt(const Offset(10, 250), const Size(1200, 300)),
        expected,
      );
    });
  });

  group('windows', () {
    test('a floor on the hook shows no windows', () {
      const Rect? expected = null;
      final city = _city(['a'])
        ..answer('a')
        ..advance(const Duration(milliseconds: 200));

      expect(city.windowRect('a', NightCity.startFloors, 0, _size), expected);
    });

    test('a landed floor\'s windows stay inside the building', () {
      const expected = (aboveRoof: false, belowStreet: false);
      final city = _city(['a'])
        ..answer('a')
        ..advance(const Duration(seconds: 2));

      final body = city.bodyRect('a', _size);
      final window = city.windowRect('a', NightCity.startFloors, 0, _size)!;

      expect((
        aboveRoof: window.top < body.top,
        belowStreet: window.bottom > body.bottom,
      ), expected);
    });

    test('a wider building has more windows a floor', () {
      const expected = true;
      final city = _city(['a']);
      int count(Size size) {
        var w = 0;
        while (city.windowRect('a', 0, w, size) != null) {
          w++;
        }
        return w;
      }

      expect(
        count(const Size(1200, 300)) > count(const Size(40, 300)),
        expected,
      );
    });

    test('a floor too low for a window shows none', () {
      const Rect? expected = null;
      final city = _city(['a']);

      expect(city.windowRect('a', 0, 0, const Size(560, 40)), expected);
    });

    test('a lot too narrow for its windows shows none', () {
      const Rect? expected = null;
      final city = _city([for (var i = 0; i < 200; i++) '$i']);

      expect(city.windowRect('0', 0, 0, _size), expected);
    });
  });

  group('memberAt', () {
    test('finds every building of an overflowing street', () {
      final ids = [for (var i = 0; i < 14; i++) '$i'];
      final expected = ids;
      final city = _city(ids);
      final lot = _size.width / ids.length;

      expect([
        for (var i = 0; i < ids.length; i++)
          city.memberAt(Offset(lot * (i + .5), 250), _size),
      ], expected);
    });

    test('finds the last building at the street\'s very end', () {
      // Thirteen lots fill the pane — each under the cap — so the street's
      // end is the pane's edge, where the arithmetic could round past it.
      const expected = '12';
      final city = _city([for (var i = 0; i < 13; i++) '$i']);

      expect(city.memberAt(Offset(_size.width - 1e-9, 250), _size), expected);
    });

    test('finds nothing on an empty street', () {
      const String? expected = null;

      expect(NightCity().memberAt(const Offset(10, 250), _size), expected);
    });

    test('finds nothing off the street', () {
      const expected = [null, null];
      final city = _city(['a', 'b']);

      expect([
        city.memberAt(const Offset(-1, 250), _size),
        city.memberAt(const Offset(560, 250), _size),
      ], expected);
    });
  });

  testWidgets('paints an overflowing street in every state without fault', (
    tester,
  ) async {
    const expected = null;
    final city = NightCity(random: Random(5))
      ..sync([
        for (var i = 0; i < 14; i++)
          LinkMember(
            id: '$i',
            name: 'a session name long enough to need an ellipsis $i',
            state: ProgramState.values[i % ProgramState.values.length],
          ),
      ]);
    for (var i = 0; i < 14 * 3; i++) {
      city
        ..answer('${i % 14}')
        ..advance(const Duration(milliseconds: 200));
    }

    final recorder = PictureRecorder();
    city.paint(
      Canvas(recorder),
      _size,
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );
    recorder.endRecording().dispose();
    city.dispose();

    expect(tester.takeException(), expected);
  });

  testWidgets('paints an empty street, a short pane, and a departure', (
    tester,
  ) async {
    const expected = null;
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );
    void paintAt(NightCity city, Size size) {
      final recorder = PictureRecorder();
      city.paint(Canvas(recorder), size, palette);
      recorder.endRecording().dispose();
    }

    final city = NightCity(random: Random(5));
    paintAt(city, _size);
    city.sync([_member('a', ProgramState.blocked), _member('b')]);
    paintAt(city, const Size(560, 40));
    city.sync([_member('b')]);
    paintAt(city, _size);
    city.dispose();

    expect(tester.takeException(), expected);
  });
}
