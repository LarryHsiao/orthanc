import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/link_pane.dart';
import 'package:orthanc/link_heartbeat.dart';
import 'package:orthanc/link_neural.dart';
import 'package:orthanc/link_night_city.dart';
import 'package:orthanc/link_night_road.dart';
import 'package:orthanc/link_night_sky.dart';
import 'package:orthanc/link_night_train.dart';
import 'package:orthanc/link_power_grid.dart';
import 'package:orthanc/link_stage.dart';
import 'package:orthanc/link_step_sequence.dart';
import 'package:orthanc/link_theme.dart';
import 'package:orthanc/link_village.dart';
import 'package:orthanc/link_warp_drive.dart';
import 'package:orthanc/session.dart';
import 'package:orthanc/terminal_color_schemes.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/workspace.dart';

String _osc(String body) => '\x1b]7501;$body\x1b\\';

Session _reporting(String id, String state) {
  final session = Session(id: id, executable: 'claude-$id');
  session.terminal.write(_osc('state=$state'));
  return session;
}

Future<void> _pump(
  WidgetTester tester,
  List<Session> sessions, {
  void Function(String id)? onSelect,
  bool collapsed = false,
  LinkTheme linkTheme = LinkTheme.heartbeat,
  DockEdge? edge = DockEdge.top,
  void Function(LinkTheme theme)? onTheme,
  void Function(DockEdge edge)? onMove,
  VoidCallback? onClose,
  FocusNode? focusNode,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: LinkPaneView(
          sessions: ValueNotifier(sessions),
          controls: LinkPaneControls(
            focusNode: focusNode ?? FocusNode(),
            theme: linkTheme,
            edge: edge,
            onTheme: onTheme ?? (_) {},
            onMove: onMove ?? (_) {},
            onClose: onClose ?? () {},
            seed: 1,
          ),
          focused: false,
          theme: terminalThemeFor(TerminalColorScheme.defaultScheme),
          onFocus: () {},
          onKeyEvent: (node, event) => KeyEventResult.ignored,
          onSelect: onSelect ?? (_) {},
          canCollapse: false,
          collapsed: collapsed,
          onToggleCollapse: () {},
          onExpand: () {},
          canDrag: false,
          onDragStart: (_) {},
          onDragUpdate: (_, _) {},
          onDragEnd: (_) {},
          isBeingDragged: false,
          isDropTarget: false,
          dropSide: null,
        ),
      ),
    ),
  );
}

List<String> _staged(WidgetTester tester) => [
  for (final session
      in tester.widget<LinkStage>(find.byType(LinkStage)).sessions)
    session.id,
];

void main() {
  group('holdsOnlyLinkPane', () {
    test('is true once the Link pane is all that is left', () {
      const expected = true;
      final workspace = Workspace.single(linkPaneId);

      expect(holdsOnlyLinkPane(workspace), expected);
    });

    test('is false while a terminal pane remains', () {
      const expected = false;
      final workspace = Workspace.single(
        'a',
      ).dock(paneId: linkPaneId, edge: DockEdge.top, share: linkPaneShare);

      expect(holdsOnlyLinkPane(workspace), expected);
    });
  });

  testWidgets('stages the sessions that report a status, and only those', (
    tester,
  ) async {
    const expected = ['a'];

    await _pump(tester, [
      _reporting('a', 'working'),
      Session(id: 'b', executable: 'zsh-b'),
    ]);

    expect(_staged(tester), expected);
  });

  testWidgets('says so when no session reports a status', (tester) async {
    const expected = LinkPaneView.emptyMessage;

    await _pump(tester, [Session(id: 'b', executable: 'zsh-b')]);

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('a session joins the stage once it starts reporting', (
    tester,
  ) async {
    const expected = ['a'];
    final session = Session(id: 'a', executable: 'claude-a');
    await _pump(tester, [session]);

    session.terminal.write(_osc('state=working'));
    await tester.pump();

    expect(_staged(tester), expected);
  });

  testWidgets('clicking a session on the stage asks for its pane', (
    tester,
  ) async {
    const expected = 'a';
    String? selected;
    await _pump(tester, [
      _reporting('a', 'working'),
    ], onSelect: (id) => selected = id);

    await tester.tapAt(
      tester.getTopLeft(find.byType(LinkStage)) + const Offset(40, 10),
    );

    expect(selected, expected);
  });

  testWidgets('the bar counts the linked sessions by state', (tester) async {
    const expected = '⏳ 2 · ❓ 1';

    await _pump(tester, [
      _reporting('a', 'working'),
      _reporting('b', 'blocked'),
      _reporting('c', 'working'),
    ]);

    expect(find.text(expected, findRichText: true), findsOneWidget);
  });

  testWidgets('the bar reads its counts in words to a screen reader', (
    tester,
  ) async {
    const expected = '2 working · 1 blocked';
    final semantics = tester.ensureSemantics();

    await _pump(tester, [
      _reporting('a', 'working'),
      _reporting('b', 'blocked'),
      _reporting('c', 'working'),
    ]);

    expect(find.bySemanticsLabel(expected), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a collapsed Link pane stages nothing and nothing ticks', (
    tester,
  ) async {
    const expected = (stages: 0, ticks: 0);

    await _pump(tester, [_reporting('a', 'working')], collapsed: true);

    expect((
      stages: find.byType(LinkStage).evaluate().length,
      ticks: tester.binding.transientCallbackCount,
    ), expected);
  });

  group('the bar menu', () {
    testWidgets('the bar names the theme shown', (tester) async {
      const expected = '◉ Night Sky ▾';

      await _pump(tester, [], linkTheme: LinkTheme.nightSky);

      expect(find.text(expected), findsOneWidget);
    });

    testWidgets('clicking the title offers every theme', (tester) async {
      final expected = [for (final theme in LinkTheme.values) theme.label];
      await _pump(tester, []);

      await tester.tap(find.text('◉ Heartbeat ▾'));
      await tester.pumpAndSettle();

      expect([
        for (final label in expected)
          if (find.text(label).evaluate().isNotEmpty) label,
      ], expected);
    });

    testWidgets('choosing a theme asks for it', (tester) async {
      const expected = [LinkTheme.city];
      final chosen = <LinkTheme>[];
      await _pump(tester, [], onTheme: chosen.add);

      await tester.tap(find.text('◉ Heartbeat ▾'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('City at Night'));
      await tester.pumpAndSettle();

      expect(chosen, expected);
    });

    testWidgets('a right click on the bar opens the same menu', (tester) async {
      const expected = [LinkTheme.sequencer];
      final chosen = <LinkTheme>[];
      await _pump(tester, [], onTheme: chosen.add);

      await tester.tap(find.text('◉ Heartbeat ▾'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sequencer'));
      await tester.pumpAndSettle();

      expect(chosen, expected);
    });

    testWidgets('docked at the top, it offers the bottom', (tester) async {
      const expected = [DockEdge.bottom];
      final moves = <DockEdge>[];
      await _pump(tester, [], onMove: moves.add);

      await tester.tap(find.text('◉ Heartbeat ▾'));
      await tester.pumpAndSettle();
      // The themes fill the menu past a short window; it scrolls.
      await tester.ensureVisible(find.text('Move to Bottom'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Bottom'));
      await tester.pumpAndSettle();

      expect(moves, expected);
    });

    testWidgets('docked at the bottom, it offers the top', (tester) async {
      const expected = [DockEdge.top];
      final moves = <DockEdge>[];
      await _pump(tester, [], edge: DockEdge.bottom, onMove: moves.add);

      await tester.tap(find.text('◉ Heartbeat ▾'));
      await tester.pumpAndSettle();
      // The themes fill the menu past a short window; it scrolls.
      await tester.ensureVisible(find.text('Move to Top'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Top'));
      await tester.pumpAndSettle();

      expect(moves, expected);
    });

    testWidgets('moved in among the panes, it offers both edges', (
      tester,
    ) async {
      const expected = (top: true, bottom: true);
      await _pump(tester, [], edge: null);

      await tester.tap(find.text('◉ Heartbeat ▾'));
      await tester.pumpAndSettle();

      expect((
        top: find.text('Move to Top').evaluate().isNotEmpty,
        bottom: find.text('Move to Bottom').evaluate().isNotEmpty,
      ), expected);
    });

    testWidgets('it closes the Link pane', (tester) async {
      const expected = 1;
      var closes = 0;
      await _pump(tester, [], onClose: () => closes++);

      await tester.tap(find.text('◉ Heartbeat ▾'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Close Link Pane'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close Link Pane'));
      await tester.pumpAndSettle();

      expect(closes, expected);
    });
  });

  group('the bracket keys, while the Link pane holds focus', () {
    testWidgets('] steps to the next theme', (tester) async {
      const expected = [LinkTheme.neuralLink];
      final chosen = <LinkTheme>[];
      final focus = FocusNode();
      await _pump(
        tester,
        [],
        linkTheme: LinkTheme.sequencer,
        onTheme: chosen.add,
        focusNode: focus,
      );
      focus.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);

      expect(chosen, expected);
    });

    testWidgets('[ steps back to the previous theme', (tester) async {
      const expected = [LinkTheme.nightRoad];
      final chosen = <LinkTheme>[];
      final focus = FocusNode();
      await _pump(tester, [], onTheme: chosen.add, focusNode: focus);
      focus.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);

      expect(chosen, expected);
    });
  });

  test('each theme makes its own display', () {
    const expected = [
      Heartbeat,
      StepSequence,
      NeuralLink,
      NightCity,
      NightSky,
      Village,
      WarpDrive,
      PowerGrid,
      NightTrain,
      NightRoad,
    ];

    final made = [
      for (final theme in LinkTheme.values) linkDisplayFor(theme, seed: 1)(),
    ];

    expect([for (final display in made) display.runtimeType], expected);
    for (final display in made) {
      display.dispose();
    }
  });

  group('keys the Link pane passes on', () {
    Future<(List<LinkTheme>, List<LogicalKeyboardKey>)> press(
      WidgetTester tester,
      List<LogicalKeyboardKey> held,
      LogicalKeyboardKey key,
    ) async {
      final chosen = <LinkTheme>[];
      final passed = <LogicalKeyboardKey>[];
      final focus = FocusNode();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LinkPaneView(
              sessions: ValueNotifier(const []),
              controls: LinkPaneControls(
                focusNode: focus,
                theme: LinkTheme.heartbeat,
                edge: DockEdge.top,
                onTheme: chosen.add,
                onMove: (_) {},
                onClose: () {},
                seed: 1,
              ),
              focused: false,
              theme: terminalThemeFor(TerminalColorScheme.defaultScheme),
              onFocus: () {},
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent) passed.add(event.logicalKey);
                return KeyEventResult.handled;
              },
              onSelect: (_) {},
              canCollapse: false,
              collapsed: false,
              onToggleCollapse: () {},
              onExpand: () {},
              canDrag: false,
              onDragStart: (_) {},
              onDragUpdate: (_, _) {},
              onDragEnd: (_) {},
              isBeingDragged: false,
              isDropTarget: false,
              dropSide: null,
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      for (final modifier in held) {
        await tester.sendKeyDownEvent(modifier);
      }
      await tester.sendKeyEvent(key);
      for (final modifier in held.reversed) {
        await tester.sendKeyUpEvent(modifier);
      }
      return (chosen, passed);
    }

    testWidgets('a bracket under a held modifier is another chord', (
      tester,
    ) async {
      const expectedChosen = <LinkTheme>[];
      const expectedPassed = [LogicalKeyboardKey.bracketRight];

      final (chosen, passed) = await press(tester, [
        LogicalKeyboardKey.metaLeft,
      ], LogicalKeyboardKey.bracketRight);

      expect(chosen, expectedChosen);
      expect(passed, contains(expectedPassed.single));
    });

    testWidgets('any other key goes on to the window', (tester) async {
      const expectedChosen = <LinkTheme>[];
      const expectedPassed = [LogicalKeyboardKey.keyA];

      final (chosen, passed) = await press(tester, [], LogicalKeyboardKey.keyA);

      expect(chosen, expectedChosen);
      expect(passed, expectedPassed);
    });
  });

  test("this run's seed is within range", () {
    final expected = inInclusiveRange(0, seedRange - 1);

    final seed = seedOfThisRun;

    expect(seed, expected);
  });
}
