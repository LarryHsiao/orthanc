import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_heartbeat.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _second = Duration(seconds: 1);

LinkMember _member(String id, ProgramState state) =>
    LinkMember(id: id, name: 'session $id', state: state);

Heartbeat _beating(List<LinkMember> members) =>
    Heartbeat(random: Random(7))..sync(members);

/// Whether the trace moved off the baseline at all.
bool _moved(List<double> trace) => trace.any((v) => v != 0);

void main() {
  test('an answer draws one full spike into the trace', () {
    const expected = (low: -1.0, high: 1.0);
    final heartbeat = _beating([_member('a', ProgramState.idle)]);

    heartbeat.answer('a');
    heartbeat.advance(_second);

    final trace = heartbeat.trace('a');
    expect((low: trace.reduce(min), high: trace.reduce(max)), expected);
  });

  test('an answer for a session not linked is ignored', () {
    const expected = false;
    final heartbeat = _beating([_member('a', ProgramState.idle)]);

    heartbeat.answer('gone');
    heartbeat.advance(_second);

    expect(_moved(heartbeat.trace('a')), expected);
  });

  group('the trace at rest follows the state', () {
    const cases = {
      ProgramState.working: true,
      ProgramState.done: true,
      ProgramState.error: true,
      ProgramState.idle: false,
      ProgramState.blocked: false,
    };
    for (final MapEntry(key: state, value: expected) in cases.entries) {
      test('${state.name} ${expected ? 'moves' : 'stays flat'}', () {
        final heartbeat = _beating([_member('a', state)]);

        heartbeat.advance(const Duration(seconds: 3));

        expect(_moved(heartbeat.trace('a')), expected);
      });
    }
  });

  test('each answer adds one to the session\'s count', () {
    const expected = (a: 2, b: 0);
    final heartbeat = _beating([
      _member('a', ProgramState.working),
      _member('b', ProgramState.working),
    ]);

    heartbeat
      ..answer('a')
      ..answer('a')
      ..answer('gone');

    expect((a: heartbeat.answers('a'), b: heartbeat.answers('b')), expected);
  });

  test('a session staying linked keeps its count through a sync', () {
    const expected = 1;
    final heartbeat = _beating([_member('a', ProgramState.working)])
      ..answer('a');

    heartbeat.sync([_member('a', ProgramState.done)]);

    expect(heartbeat.answers('a'), expected);
  });

  test('a working trace beats faster than a finished one', () {
    const expected = true;
    final heartbeat = _beating([
      _member('a', ProgramState.working),
      _member('b', ProgramState.done),
    ]);
    int peaks(List<double> trace) => [
      for (var k = 1; k < trace.length; k++)
        if (trace[k] <= -.3 && trace[k - 1] > -.3) k,
    ].length;

    heartbeat.advance(const Duration(seconds: 10));

    expect(peaks(heartbeat.trace('a')) > peaks(heartbeat.trace('b')), expected);
  });

  test('a session staying linked keeps its trace through a sync', () {
    const expected = true;
    final heartbeat = _beating([_member('a', ProgramState.idle)]);
    heartbeat.answer('a');
    heartbeat.advance(_second);

    heartbeat.sync([
      _member('a', ProgramState.working),
      _member('b', ProgramState.idle),
    ]);

    expect(heartbeat.trace('a').contains(-1.0), expected);
  });

  test('a session that leaves is dropped', () {
    const expected = <String>['b'];
    final heartbeat = _beating([
      _member('a', ProgramState.idle),
      _member('b', ProgramState.idle),
    ]);

    heartbeat.sync([_member('b', ProgramState.idle)]);

    expect(heartbeat.members.map((m) => m.id).toList(), expected);
  });

  group('memberAt', () {
    const size = Size(560, 300);
    final ids = [for (var i = 0; i < 14; i++) '$i'];
    final heartbeat = _beating([
      for (final id in ids) _member(id, ProgramState.working),
    ]);

    test('finds every row of an overflowing roster', () {
      final expected = ids;
      final rowHeight = (size.height - 8) / ids.length;

      final found = [
        for (var i = 0; i < ids.length; i++)
          heartbeat.memberAt(Offset(300, 4 + rowHeight * (i + .5)), size),
      ];

      expect(found, expected);
    });

    test('finds nothing below the last row', () {
      const String? expected = null;

      expect(heartbeat.memberAt(const Offset(300, 299), size), expected);
    });
  });

  test('a lone session keeps a row of modest height, not the whole pane', () {
    const expected = null;
    final heartbeat = _beating([_member('a', ProgramState.idle)]);

    expect(
      heartbeat.memberAt(const Offset(300, 200), const Size(560, 300)),
      expected,
    );
  });

  testWidgets('paints an overflowing roster without fault', (tester) async {
    const expected = null;
    final heartbeat = _beating([
      for (var i = 0; i < 14; i++)
        LinkMember(
          id: '$i',
          name: 'a session name long enough to need an ellipsis $i',
          state: ProgramState.values[i % ProgramState.values.length],
        ),
    ]);
    heartbeat
      ..answer('3')
      ..hover('6');
    heartbeat.advance(_second);

    final recorder = PictureRecorder();
    heartbeat.paint(
      Canvas(recorder),
      const Size(560, 300),
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );
    recorder.endRecording().dispose();

    expect(tester.takeException(), expected);
  });
}
