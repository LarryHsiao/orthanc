import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat.dart';
import 'package:orthanc/link_cat_art.dart';
import 'package:orthanc/link_cat_coat.dart';
import 'package:orthanc/link_cat_room.dart';
import 'package:orthanc/link_cat_treats.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _size = Size(800, 200);

LinkMember _member(String id, [ProgramState state = ProgramState.idle]) =>
    LinkMember(id: id, name: 'session $id', state: state);

CatHome _home(List<LinkMember> members) =>
    CatHome(coat: CatCoat.orange, random: Random(1))..sync(members);

/// Every state in the same colour, so only its line's shape tells it.
const _oneColour = LinkPalette(
  background: Color(0xFF000000),
  foreground: Color(0xFFFFFFFF),
  working: Color(0xFFFFFFFF),
  blocked: Color(0xFFFFFFFF),
  done: Color(0xFFFFFFFF),
  error: Color(0xFFFFFFFF),
  idle: Color(0xFFFFFFFF),
);

LinkPalette _palette(TerminalColorScheme scheme) =>
    LinkPalette.of(terminalThemeFor(scheme));

/// The picture [cat] paints in a pane of [size], four bytes a pixel.
Future<Uint8List> _painted(
  CatHome cat, {
  Size size = _size,
  LinkPalette? palette,
}) async {
  final recorder = PictureRecorder();
  cat.paint(
    Canvas(recorder),
    size,
    palette ?? _palette(TerminalColorScheme.defaultScheme),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.ceil(), size.height.ceil());
  final bytes = await image.toByteData();
  image.dispose();
  picture.dispose();
  return bytes!.buffer.asUint8List();
}

/// The rows the line under the names is drawn in, across the whole pane.
List<int> _lineRows(Uint8List picture) =>
    picture.sublist(18 * _size.width.toInt() * 4, 26 * _size.width.toInt() * 4);

/// The bar with the names and lines, of a picture 800 wide.
Uint8List _barOf(Uint8List picture) =>
    picture.sublist(0, CatRoom.barHeight.toInt() * _size.width.toInt() * 4);

/// Whether [a] and [b], 800 wide, differ anywhere down column [x] of the bar.
bool _columnDiffers(Uint8List a, Uint8List b, int x) {
  for (var y = 0; y < CatRoom.barHeight; y++) {
    final at = (y * _size.width.toInt() + x) * 4;
    if (!listEquals(a.sublist(at, at + 4), b.sublist(at, at + 4))) return true;
  }
  return false;
}

void main() {
  test('a click on a name or its line finds that session', () {
    const expected = ['a', 'b', 'b', null, null];
    final cat = CatHome(coat: CatCoat.orange)
      ..sync([_member('a'), _member('b')]);

    final found = [
      for (final point in const [
        Offset(200, 8),
        Offset(600, 8),
        Offset(600, 22),
        Offset(5, 8),
        Offset(200, CatRoom.barHeight + 20),
      ])
        cat.memberAt(point, _size),
    ];

    expect(found, expected);
  });

  test('finds nobody with no session linked', () {
    const String? expected = null;

    expect(
      (CatHome(
        coat: CatCoat.orange,
      )..sync([])).memberAt(const Offset(9, 9), _size),
      expected,
    );
  });

  test('each state has a line of its own shape, crowded or not', () async {
    final expected = ProgramState.values.length;

    for (final others in [0, 11, 79]) {
      final lines = {
        for (final state in ProgramState.values)
          String.fromCharCodes(
            _lineRows(
              await _painted(
                _home([
                  _member('a', state),
                  for (var k = 0; k < others; k++) _member('$k'),
                ]),
                palette: _oneColour,
              ),
            ),
          ),
      };

      expect(lines.length, expected, reason: 'with $others others');
    }
  });

  test('an answer drops kibble, and one from nobody does not', () {
    const expected = 1;
    final cat = _home([_member('a')])
      ..answer('a')
      ..answer('gone');

    expect(cat.life.treats.length, expected);
  });

  for (final (took, expected) in const [
    (Duration.zero, {Kibble}),
    (Duration(minutes: 1, seconds: 59), {Kibble}),
    (Duration(minutes: 2), {Fish, Yarn}),
    (Duration(minutes: 9, seconds: 59), {Fish, Yarn}),
    (Duration(minutes: 10), {Mouse}),
    (Duration(hours: 2), {Mouse}),
  ]) {
    test('$took of work drops $expected', () {
      final cat = _home([_member('a')]);

      for (var k = 0; k < 40; k++) {
        cat.answer('a', took: took);
      }

      expect({for (final t in cat.life.treats) t.runtimeType}, expected);
    });
  }

  test('a fish is as likely as a ball of yarn', () {
    const answers = 2000;
    const expected = answers / 2;
    final cat = _home([_member('a')]);

    for (var k = 0; k < answers; k++) {
      cat.answer('a', took: const Duration(minutes: 5));
    }

    final fish = cat.life.treats.whereType<Fish>().length;
    expect(fish, closeTo(expected, answers / 20));
  });

  for (final facesRight in [true, false]) {
    test('the cat facing ${facesRight ? 'right' : 'left'} eats a fish from '
        'its far end', () async {
      const expected = true;
      const scales = [0x8F, 0xBF, 0xDB];
      final fish = Fish(from: .5, spot: const Offset(.5, .5))..drop(Treat.fall);
      final cat = _home([_member('a')]);
      cat.life
        ..spot = Offset(facesRight ? 0 : 1, .5)
        ..treats.add(fish);
      final room = CatRoom(_size);
      for (var k = 0; k < 2000 && fish.left > .4; k++) {
        cat.life.advance(1 / 60, room);
      }
      // A cat that turns round leaves the rest where it is.
      cat.life.facesRight = !facesRight;

      final picture = await _painted(cat);

      final middle = room.at(fish.spot).dx;
      final columns = [
        for (var at = 0; at < picture.length; at += 4)
          if (listEquals(picture.sublist(at, at + 3), scales))
            at ~/ 4 % _size.width.toInt(),
      ];
      expect(columns, isNotEmpty);
      expect(columns.every((x) => x < middle == facesRight), expected);
    });
  }

  test('a session leaving keeps the kibble it dropped', () {
    const expected = 1;
    final cat = _home([_member('a')])
      ..answer('a')
      ..sync([]);

    expect(cat.life.treats.length, expected);
  });

  test('the cat strolls about only while a session works', () {
    const expected = {ProgramState.working};

    final astir = {
      for (final state in ProgramState.values)
        if (_home([_member('a', state)]).life.astir) state,
    };

    expect(astir, expected);
  });

  test('the cat calls for the blocked sessions, under their names', () {
    const expected = {'b': .5, 'c': 5 / 6};

    final cat = _home([
      _member('a', ProgramState.error),
      _member('b', ProgramState.blocked),
      _member('c', ProgramState.blocked),
    ]);

    expect(cat.life.callers, expected);
  });

  /// How the cat is right after each of [states] in turn.
  List<bool> frights(List<ProgramState> states) {
    final cat = CatHome(coat: CatCoat.orange, random: Random(1));
    return [
      for (final state in states)
        () {
          cat.sync([_member('a', state)]);
          cat.life.advance(.05, CatRoom(_size));
          final scared = cat.life.pose == CatPose.scared;
          // Long enough for it to calm down.
          for (var k = 0; k < 200; k++) {
            cat.life.advance(.05, CatRoom(_size));
          }
          return scared;
        }(),
    ];
  }

  test('a session failing scares the cat once, and again if it recovers', () {
    const expected = [false, true, false, false, true];

    final scared = frights(const [
      ProgramState.working,
      ProgramState.error,
      ProgramState.error,
      ProgramState.working,
      ProgramState.error,
    ]);

    expect(scared, expected);
  });

  test('a session that had failed before the pane opened scares no cat', () {
    const expected = [false, false];

    final scared = frights(const [ProgramState.error, ProgramState.error]);

    expect(scared, expected);
  });

  test('a calling cat has its word shown, clear of bar and sides', () async {
    const expected = <String>{};
    const word = [0xF2, 0xC9, 0x4C];
    // The letters of the word, at two pixels a cell.
    const wordPixels = 57 * 4;
    final wrong = <String>{};
    for (final width in [160.0, 320.0, 800.0]) {
      for (final count in [1, 2, 12]) {
        for (var k = 0; k < count; k++) {
          final cat = _home([
            for (var j = 0; j < count; j++)
              _member('$j', j == k ? ProgramState.blocked : ProgramState.idle),
          ]);
          final size = Size(width, 120);
          await _painted(cat, size: size);
          bool cries() => cat.life.pose == CatPose.meow && cat.life.beat == 1;
          for (var frame = 0; frame < 3000 && !cries(); frame++) {
            cat.advance(const Duration(milliseconds: 33));
          }
          final picture = await _painted(cat, size: size, palette: _oneColour);
          final floor = CatRoom.barHeight.toInt() * width.toInt() * 4;
          var shown = 0;
          for (var at = floor; at < picture.length; at += 4) {
            if (listEquals(picture.sublist(at, at + 3), word)) shown++;
          }
          if (shown != wordPixels) wrong.add('$width $count $k: $shown');
        }
      }
    }

    expect(wrong, expected);
  });

  test(
    'neither the cat nor what it is after ever covers a name or a line',
    () async {
      const expected = <double>[];
      final covered = <double>[];
      for (final height in [120.0, 160.0, 200.0, 300.0]) {
        final size = Size(800, height);
        final cat = _home([_member('a', ProgramState.done)]);
        final before = _barOf(await _painted(cat, size: size));
        cat.life
          ..callers = const {'a': .5}
          ..scare(.5);
        for (var k = 0; k < 6; k++) {
          cat.answer('a', took: Duration(minutes: k * 2));
        }
        for (var shot = 0; shot < 200; shot++) {
          for (var frame = 0; frame < 6; frame++) {
            cat.advance(const Duration(milliseconds: 33));
          }
          final bar = _barOf(await _painted(cat, size: size));
          if (!listEquals(bar, before)) covered.add(height);
        }
      }

      expect(covered, expected);
    },
  );

  test('a pointer on a shortened name shows all of it', () async {
    // The test font is as wide as it is tall, 11 pixels a letter.
    const name = 'a session with a long name';
    const expected = 11 * name.length;
    final cat = _home([
      for (var k = 0; k < 12; k++)
        LinkMember(id: '$k', name: name, state: ProgramState.idle),
    ]);
    final before = await _painted(cat);

    cat.hover('5');
    final after = await _painted(cat);

    final changed = [
      for (var x = 0; x < _size.width; x++)
        if (_columnDiffers(before, after, x)) x,
    ];
    final wide = changed.last - changed.first;
    // The gaps of the names beneath may match the plate at either end.
    expect(wide, closeTo(expected, 24));
  });

  test('paints any number of sessions in a pane of any size', () {
    const sizes = [
      Size.zero,
      Size(1, 1),
      Size(40, 60),
      Size(320, 120),
      Size(1900, 300),
    ];
    for (final size in sizes) {
      for (final count in [0, 1, 12]) {
        final cat = CatHome(coat: CatCoat.orange)
          ..sync([for (var k = 0; k < count; k++) _member('$k')])
          ..hover('0');
        final recorder = PictureRecorder();
        void paint() => cat.paint(
          Canvas(recorder),
          size,
          _palette(TerminalColorScheme.solarizedLight),
        );

        expect(paint, returnsNormally, reason: '$count in $size');

        recorder.endRecording().dispose();
        cat.dispose();
      }
    }
  });
}
