import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_heartbeat.dart';
import 'package:orthanc/link_neural.dart';
import 'package:orthanc/link_night_city.dart';
import 'package:orthanc/link_night_sky.dart';
import 'package:orthanc/link_stage.dart';
import 'package:orthanc/link_step_sequence.dart';
import 'package:orthanc/session.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

String _osc(String body) => '\x1b]7501;$body\x1b\\';

Session _reporting(String id, String state) {
  final session = Session(id: id, executable: 'claude-$id');
  session.terminal.write(_osc('state=$state'));
  return session;
}

/// Remembers what the stage told it, and claims every point for the first
/// member.
class _Recording implements LinkDisplay {
  List<LinkMember> members = const [];
  final answers = <String>[];
  final times = <Duration>[];
  final hovers = <String?>[];
  var advanced = Duration.zero;

  @override
  void sync(List<LinkMember> members) => this.members = members;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    answers.add(id);
    times.add(took);
  }

  @override
  void hover(String? id) => hovers.add(id);

  @override
  void advance(Duration elapsed) => advanced += elapsed;

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {}

  @override
  String? memberAt(Offset point, Size size) => members.firstOrNull?.id;

  @override
  void dispose() {}
}

Future<void> _pump(
  WidgetTester tester,
  List<Session> sessions, {
  required LinkDisplay Function() createDisplay,
  void Function(String id)? onSelect,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox(
          width: 560,
          height: 300,
          child: LinkStage(
            sessions: sessions,
            palette: LinkPalette.of(
              terminalThemeFor(TerminalColorScheme.defaultScheme),
            ),
            createDisplay: createDisplay,
            onSelect: onSelect ?? (_) {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('hands the display each session by its pane title and state', (
    tester,
  ) async {
    const expected = [
      ('a', 'claude-a', 'working'),
      ('b', 'claude-b', 'blocked'),
    ];
    final display = _Recording();

    await _pump(tester, [
      _reporting('a', 'working'),
      _reporting('b', 'blocked'),
    ], createDisplay: () => display);

    expect([
      for (final m in display.members) (m.id, m.name, m.state.name),
    ], expected);
  });

  testWidgets('passes each finished answer to the display', (tester) async {
    const expected = ['a'];
    final display = _Recording();
    final session = _reporting('a', 'working');
    await _pump(tester, [session], createDisplay: () => display);

    session.terminal.write(_osc('state=done'));

    expect(display.answers, expected);
  });

  testWidgets('tells the display how long an answer took', (tester) async {
    const expected = [Duration(minutes: 12)];
    var now = DateTime(2026);
    final display = _Recording();
    final session = withClock(
      Clock(() => now),
      () => _reporting('a', 'working'),
    );
    await _pump(tester, [session], createDisplay: () => display);

    now = now.add(expected.single);
    session.terminal.write(_osc('state=done'));

    expect(display.times, expected);
  });

  testWidgets('moves the display on as frames pass', (tester) async {
    const expected = true;
    final display = _Recording();
    await _pump(tester, [
      _reporting('a', 'working'),
    ], createDisplay: () => display);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(display.advanced > Duration.zero, expected);
  });

  testWidgets('a click asks for the pane of the session under it', (
    tester,
  ) async {
    const expected = 'a';
    String? selected;
    await _pump(
      tester,
      [_reporting('a', 'working')],
      createDisplay: _Recording.new,
      onSelect: (id) => selected = id,
    );

    await tester.tap(find.byType(LinkStage));

    expect(selected, expected);
  });

  testWidgets(
    'a pointer over a session tells the display, and leaving clears it',
    (tester) async {
      const expected = ['a', null];
      final display = _Recording();
      await _pump(tester, [
        _reporting('a', 'working'),
      ], createDisplay: () => display);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(tester.getCenter(find.byType(LinkStage)));
      await tester.pump();
      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();

      expect(display.hovers, expected);
    },
  );

  testWidgets('nothing ticks or listens once the stage is gone', (
    tester,
  ) async {
    const expected = (ticksWhileShown: true, ticksAfter: 0, listens: false);
    final session = _reporting('a', 'working');
    await _pump(tester, [session], createDisplay: _Recording.new);
    final ticksWhileShown = tester.binding.transientCallbackCount > 0;

    await tester.pumpWidget(const SizedBox());

    expect((
      ticksWhileShown: ticksWhileShown,
      ticksAfter: tester.binding.transientCallbackCount,
      // ignore: invalid_use_of_protected_member
      listens: session.answers.hasListeners,
    ), expected);
  });

  testWidgets('the Heartbeat paints fourteen sessions without fault', (
    tester,
  ) async {
    const expected = null;
    final sessions = [
      for (var i = 0; i < 14; i++)
        _reporting('$i', ['working', 'blocked', 'done', 'error'][i % 4]),
    ];
    await _pump(tester, sessions, createDisplay: Heartbeat.new);

    sessions[0].terminal.write(_osc('state=done'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), expected);
  });

  testWidgets('stops listening to a session that leaves', (tester) async {
    const expected = false;
    final display = _Recording();
    final left = _reporting('a', 'working');
    await _pump(tester, [left], createDisplay: () => display);

    await _pump(tester, [
      _reporting('b', 'working'),
    ], createDisplay: () => display);

    // ignore: invalid_use_of_protected_member
    expect(left.answers.hasListeners, expected);
  });

  testWidgets('hears the answers of a session that joins', (tester) async {
    const expected = ['b'];
    final display = _Recording();
    final joined = _reporting('b', 'working');
    await _pump(tester, [
      _reporting('a', 'working'),
    ], createDisplay: () => display);

    await _pump(tester, [joined], createDisplay: () => display);
    joined.terminal.write(_osc('state=done'));

    expect(display.answers, expected);
  });

  testWidgets('the Sequencer plays fourteen sessions without fault', (
    tester,
  ) async {
    const expected = null;
    final sessions = [
      for (var i = 0; i < 14; i++)
        _reporting('$i', ['working', 'blocked', 'done', 'error'][i % 4]),
    ];
    await _pump(tester, sessions, createDisplay: StepSequence.new);

    sessions[0].terminal.write(_osc('state=done'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), expected);
  });

  testWidgets('the Neural Link fires for fourteen sessions without fault', (
    tester,
  ) async {
    const expected = null;
    final sessions = [
      for (var i = 0; i < 14; i++)
        _reporting('$i', ['working', 'blocked', 'done', 'error'][i % 4]),
    ];
    await _pump(tester, sessions, createDisplay: NeuralLink.new);

    sessions[0].terminal.write(_osc('state=done'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), expected);
  });

  testWidgets('the City at night builds for fourteen sessions without fault', (
    tester,
  ) async {
    const expected = null;
    final sessions = [
      for (var i = 0; i < 14; i++)
        _reporting('$i', ['working', 'blocked', 'done', 'error'][i % 4]),
    ];
    await _pump(tester, sessions, createDisplay: NightCity.new);

    sessions[0].terminal.write(_osc('state=done'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), expected);
  });

  testWidgets('the Night sky shines for fourteen sessions without fault', (
    tester,
  ) async {
    const expected = null;
    final sessions = [
      for (var i = 0; i < 14; i++)
        _reporting('$i', ['working', 'blocked', 'done', 'error'][i % 4]),
    ];
    await _pump(tester, sessions, createDisplay: NightSky.new);

    sessions[0].terminal.write(_osc('state=done'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), expected);
  });

  testWidgets("names each session by its project, not its program's words", (
    tester,
  ) async {
    const expected = ['orthanc'];
    final display = _Recording();
    final session = _reporting('a', 'working')
      ..name.value = '/Users/larry/orthanc'
      ..activity.value = '✳ Refactoring the link pane';

    await _pump(tester, [session], createDisplay: () => display);

    expect([for (final m in display.members) m.name], expected);
  });
}
