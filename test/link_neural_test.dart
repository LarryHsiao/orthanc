import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_neural.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _size = Size(560, 300);

LinkMember _member(String id, [ProgramState state = ProgramState.working]) =>
    LinkMember(id: id, name: 'session $id', state: state);

NeuralLink _wired(List<String> ids) =>
    NeuralLink(random: Random(3))..sync([for (final id in ids) _member(id)]);

Duration _seconds(double s) =>
    Duration(microseconds: (s * Duration.microsecondsPerSecond).round());

void main() {
  test('an answer fires one signal inward', () {
    const expected = 1;
    final link = _wired(['a']);

    link.answer('a');

    expect(link.signalCount, expected);
  });

  test('an answer for a session not linked fires nothing', () {
    const expected = 0;
    final link = _wired(['a']);

    link.answer('gone');

    expect(link.signalCount, expected);
  });

  test('a signal wakes the synapse it passes', () {
    const expected = 1.0;
    final link = _wired(['a'])..answer('a');

    link.advance(_seconds(.4));

    expect(link.activation('a'), expected);
  });

  test('a signal reaching the core is spent and flashes it', () {
    const expected = (signals: 0, flash: 1.0);
    final link = _wired(['a'])..answer('a');

    link.advance(_seconds(.75));

    expect((signals: link.signalCount, flash: link.coreFlash), expected);
  });

  test('the core flash fades', () {
    const expected = 0.0;
    final link = _wired(['a'])..answer('a');
    link.advance(_seconds(.75));

    link.advance(_seconds(1));

    expect(link.coreFlash, expected);
  });

  test('a lone session draws no chord to itself', () {
    const expected = 0;
    final link = _wired(['a'])..answer('a');

    link.advance(_seconds(1));

    expect(link.chordCount, expected);
  });

  test('a chord runs from the session that answered before', () {
    const expected = [('a', 'b')];
    final link = _wired(['a', 'b']);

    link
      ..answer('a')
      ..advance(_seconds(1))
      ..answer('b')
      ..advance(_seconds(1));

    expect(link.chords, expected);
  });

  test('a session answering twice in a row draws no chord', () {
    const expected = 0;
    final link = _wired(['a', 'b']);

    link
      ..answer('a')
      ..advance(_seconds(1))
      ..answer('a')
      ..advance(_seconds(1));

    expect(link.chordCount, expected);
  });

  test('a chord fades in at its own pace', () {
    const expected = .25;
    final link = _wired(['a', 'b'])
      ..answer('a')
      ..advance(_seconds(1))
      ..answer('b')
      ..advance(_seconds(1 / 1.4));

    link.advance(_seconds(.5));

    expect(link.chordGrowth.single, closeTo(expected, 1e-9));
  });

  test('past the cap, a new chord pushes out the oldest', () {
    const expected = (count: NeuralLink.chordCap, newest: ('1', '2'));
    final ids = [for (var i = 0; i < 3; i++) '$i'];
    final link = _wired(ids);

    for (var round = 0; round < 3 * 10 + 3; round++) {
      link
        ..answer(ids[round % 3])
        ..advance(_seconds(1));
    }

    expect((count: link.chordCount, newest: link.chords.last), expected);
  });

  test('a chord is gone once its life is over', () {
    const expected = 0;
    final link = _wired(['a', 'b'])
      ..answer('a')
      ..advance(_seconds(1))
      ..answer('b')
      ..advance(_seconds(1));

    link.advance(_seconds(NeuralLink.chordLife));

    expect(link.chordCount, expected);
  });

  test('a session that leaves takes its signals and chords with it', () {
    const expected = (
      before: (signals: 1, chords: 1),
      after: (signals: 0, chords: 0),
    );
    final link = _wired(['a', 'b'])
      ..answer('a')
      ..advance(_seconds(1))
      ..answer('b')
      ..advance(_seconds(1))
      ..answer('a');
    final before = (signals: link.signalCount, chords: link.chordCount);

    link.sync([_member('b')]);

    expect((
      before: before,
      after: (signals: link.signalCount, chords: link.chordCount),
    ), expected);
  });

  test('when a session leaves, the others glide to their new places', () {
    final expected = (
      atOnce: NeuralLink.neuronAt(2, 3, _size),
      settled: NeuralLink.neuronAt(1, 2, _size),
    );
    final link = _wired(['a', 'b', 'c']);

    link.sync([_member('a'), _member('c')]);
    final atOnce = link.neuronOf('c', _size);
    link.advance(_seconds(3));
    final settled = link.neuronOf('c', _size);

    expect(
      (atOnce - expected.atOnce).distance +
          (settled - expected.settled).distance,
      closeTo(0, .01),
    );
  });

  test('a woken synapse settles back to rest', () {
    const expected = 0.0;
    final link = _wired(['a'])..answer('a');
    link.advance(_seconds(.4));

    link.advance(_seconds(1.5));

    expect(link.activation('a'), expected);
  });

  test('a session staying linked stays awake through a sync', () {
    const expected = 1.0;
    final link = _wired(['a'])..answer('a');
    link.advance(_seconds(.4));

    link.sync([_member('a', ProgramState.done), _member('b')]);

    expect(link.activation('a'), expected);
  });

  test('the first neuron sits at the top of the ring', () {
    final expected = Offset(_size.width / 2, _size.height * (.5 - .37));

    final at = NeuralLink.neuronAt(0, 5, _size);

    expect(at.dx, closeTo(expected.dx, 1e-9));
    expect(at.dy, closeTo(expected.dy, 1e-9));
  });

  group('memberAt', () {
    test('finds every neuron of an overflowing ring', () {
      final ids = [for (var i = 0; i < 14; i++) '$i'];
      final expected = ids;
      final link = _wired(ids);

      expect([
        for (var i = 0; i < ids.length; i++)
          link.memberAt(NeuralLink.neuronAt(i, ids.length, _size), _size),
      ], expected);
    });

    test('finds nothing just beyond a neuron', () {
      const String? expected = null;
      final link = _wired(['a', 'b', 'c']);
      final first = NeuralLink.neuronAt(0, 3, _size);

      expect(link.memberAt(first + const Offset(23, 0), _size), expected);
    });

    test('picks the nearer neuron where two are in reach', () {
      const expected = '1';
      final ids = [for (var i = 0; i < 40; i++) '$i'];
      final link = _wired(ids);
      final first = NeuralLink.neuronAt(0, 40, const Size(200, 120));
      final second = NeuralLink.neuronAt(1, 40, const Size(200, 120));
      final nearSecond = Offset.lerp(first, second, .8)!;

      expect(link.memberAt(nearSecond, const Size(200, 120)), expected);
    });

    test('finds nothing at the core', () {
      const String? expected = null;
      final link = _wired(['a', 'b', 'c']);

      expect(link.memberAt(_size.center(Offset.zero), _size), expected);
    });
  });

  testWidgets('paints an overflowing ring in every state without fault', (
    tester,
  ) async {
    const expected = null;
    final link = NeuralLink(random: Random(3))
      ..sync([
        for (var i = 0; i < 14; i++)
          LinkMember(
            id: '$i',
            name: 'a session name long enough to need an ellipsis $i',
            state: ProgramState.values[i % ProgramState.values.length],
          ),
      ]);
    for (var i = 0; i < 14; i++) {
      link
        ..answer('$i')
        ..advance(_seconds(.3));
    }

    final recorder = PictureRecorder();
    link.paint(
      Canvas(recorder),
      _size,
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );
    recorder.endRecording().dispose();
    link.dispose();

    expect(tester.takeException(), expected);
  });
}
