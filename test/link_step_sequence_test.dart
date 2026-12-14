import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_step_sequence.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

LinkMember _member(String id, ProgramState state) =>
    LinkMember(id: id, name: 'session $id', state: state);

/// [steps] steps of the loop, in time.
Duration _steps(int steps) => Duration(
  microseconds:
      steps * Duration.microsecondsPerSecond ~/ StepSequence.stepsPerSecond,
);

void main() {
  test('the playhead moves one step per beat', () {
    const expected = 5;
    final sequence = StepSequence()..sync([_member('a', ProgramState.idle)]);

    sequence.advance(_steps(5));

    expect(sequence.step, expected);
  });

  test('the playhead loops back to the start', () {
    const expected = 1;
    final sequence = StepSequence()..sync([_member('a', ProgramState.idle)]);

    sequence.advance(_steps(StepSequence.steps + 1));

    expect(sequence.step, expected);
  });

  test('a track starts with no notes', () {
    const expected = <int>{};
    final sequence = StepSequence()..sync([_member('a', ProgramState.working)]);

    expect(sequence.notes('a'), expected);
  });

  test('an answer writes a note where the playhead stands', () {
    const expected = {3};
    final sequence = StepSequence()..sync([_member('a', ProgramState.working)]);
    sequence.advance(_steps(3));

    sequence.answer('a');

    expect(sequence.notes('a'), expected);
  });

  test('two answers on one step leave one note', () {
    const expected = {0};
    final sequence = StepSequence()..sync([_member('a', ProgramState.working)]);

    sequence
      ..answer('a')
      ..answer('a');

    expect(sequence.notes('a'), expected);
  });

  test('a second answer on a note strikes it again from small', () {
    const expected = 0.0;
    final sequence = StepSequence()..sync([_member('a', ProgramState.working)]);
    sequence
      ..answer('a')
      ..advance(const Duration(milliseconds: 1));

    sequence.answer('a');

    expect(sequence.growth('a', 0), expected);
  });

  test('a note is gone once its life is over', () {
    const expected = (before: true, after: false);
    final sequence = StepSequence()
      ..sync([_member('a', ProgramState.working)])
      ..answer('a');

    sequence.advance(Duration(seconds: StepSequence.noteLife.toInt() - 1));
    final before = sequence.notes('a');
    sequence.advance(const Duration(seconds: 2));

    expect((
      before: before.contains(0),
      after: sequence.notes('a').contains(0),
    ), expected);
  });

  test('striking a note again gives it a new life', () {
    const expected = {0};
    final sequence = StepSequence()
      ..sync([_member('a', ProgramState.working)])
      ..answer('a')
      ..advance(Duration(seconds: StepSequence.noteLife.toInt() - 2));
    // Back at step 0, with seconds to spare: 598 s is a whole number of laps.
    sequence.advance(_steps(StepSequence.steps - sequence.step));

    sequence
      ..answer('a')
      ..advance(const Duration(seconds: 10));

    expect(sequence.notes('a'), expected);
  });

  group('heldSpans', () {
    test('is one span while the bar fits before the loop\'s end', () {
      const expected = [(start: 3, length: 4)];

      expect(StepSequence.heldSpans(from: 3, length: 4), expected);
    });

    test('splits at the loop\'s end and carries on from its start', () {
      const expected = [(start: 30, length: 2), (start: 0, length: 3)];

      expect(StepSequence.heldSpans(from: 30, length: 5), expected);
    });
  });

  test('an answer for a session not linked is ignored', () {
    const expected = <int>{};
    final sequence = StepSequence()..sync([_member('a', ProgramState.working)]);

    sequence.answer('gone');

    expect(sequence.notes('a'), expected);
  });

  test('a session staying linked keeps its notes through a sync', () {
    const expected = {0};
    final sequence = StepSequence()..sync([_member('a', ProgramState.working)]);
    sequence.answer('a');

    sequence.sync([
      _member('a', ProgramState.done),
      _member('b', ProgramState.idle),
    ]);

    expect(sequence.notes('a'), expected);
  });

  test('a session that leaves is dropped', () {
    const expected = ['b'];
    final sequence = StepSequence()
      ..sync([
        _member('a', ProgramState.idle),
        _member('b', ProgramState.idle),
      ]);

    sequence.sync([_member('b', ProgramState.idle)]);

    expect(sequence.members.map((m) => m.id).toList(), expected);
  });

  group('a blocked track', () {
    test('holds from the step it was blocked at', () {
      const expected = 2;
      final sequence = StepSequence()
        ..sync([_member('a', ProgramState.working)]);
      sequence.advance(_steps(2));

      sequence.sync([_member('a', ProgramState.blocked)]);
      sequence.advance(_steps(3));
      sequence.sync([_member('a', ProgramState.blocked)]);

      expect(sequence.heldFrom('a'), expected);
    });

    test('stays held through the loop\'s end', () {
      // Steps 30, 31, then 0 to 3 where the playhead now stands.
      const expected = 6;
      final sequence = StepSequence()
        ..sync([_member('a', ProgramState.working)]);
      sequence.advance(_steps(30));

      sequence.sync([_member('a', ProgramState.blocked)]);
      sequence.advance(_steps(StepSequence.steps - 30 + 3));

      expect(sequence.heldLength('a'), expected);
    });

    test('never holds more than one whole loop', () {
      const expected = StepSequence.steps;
      final sequence = StepSequence()
        ..sync([_member('a', ProgramState.blocked)]);

      sequence.advance(_steps(StepSequence.steps * 2));

      expect(sequence.heldLength('a'), expected);
    });

    test('lets go once it is no longer blocked', () {
      const int? expected = null;
      final sequence = StepSequence()
        ..sync([_member('a', ProgramState.blocked)]);

      sequence.sync([_member('a', ProgramState.working)]);

      expect(sequence.heldFrom('a'), expected);
    });
  });

  test('finds the track under a point', () {
    const expected = ['0', '13', null];
    final sequence = StepSequence()
      ..sync([
        for (var i = 0; i < 14; i++) _member('$i', ProgramState.working),
      ]);
    const size = Size(560, 300);

    expect([
      sequence.memberAt(const Offset(300, 10), size),
      sequence.memberAt(const Offset(300, 290), size),
      sequence.memberAt(const Offset(300, 299), size),
    ], expected);
  });

  testWidgets('paints an overflowing roster without fault', (tester) async {
    const expected = null;
    final sequence = StepSequence()
      ..sync([
        for (var i = 0; i < 14; i++)
          LinkMember(
            id: '$i',
            name: 'a session name long enough to need an ellipsis $i',
            state: ProgramState.values[i % ProgramState.values.length],
          ),
      ]);
    for (var i = 0; i < 14; i++) {
      sequence
        ..advance(_steps(1))
        ..answer('$i');
    }
    sequence
      ..hover('3')
      ..advance(_steps(StepSequence.steps - 1));

    final recorder = PictureRecorder();
    sequence.paint(
      Canvas(recorder),
      const Size(560, 300),
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );
    recorder.endRecording().dispose();
    sequence.dispose();

    expect(tester.takeException(), expected);
  });
}
