import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/link_pane.dart';
import 'package:orthanc/link_cat.dart';
import 'package:orthanc/link_cat_coat.dart';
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
import 'package:orthanc/pane_bar.dart';
import 'package:orthanc/session.dart';
import 'package:orthanc/terminal_color_schemes.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/tool_pane.dart';
import 'package:orthanc/workspace.dart';
import 'package:orthanc/workspace_view.dart';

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
  VoidCallback? onToggleCollapse,
  void Function(Offset globalPosition)? onDragUpdate,
  void Function(String id)? onDragEnd,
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
            coat: CatCoat.orange,
          ),
          onSelect: onSelect ?? (_) {},
          slot: ToolPaneSlot(
            paneId: linkPaneId,
            focusNode: focusNode ?? FocusNode(),
            focused: false,
            theme: terminalThemeFor(TerminalColorScheme.defaultScheme),
            onFocus: () {},
            onKeyEvent: (node, event) => KeyEventResult.ignored,
            canCollapse: onToggleCollapse != null,
            collapsed: collapsed,
            onToggleCollapse: onToggleCollapse ?? () {},
            onExpand: () {},
            canDrag: onDragEnd != null,
            onDragStart: (_) {},
            onDragUpdate: (_, position) => onDragUpdate?.call(position),
            onDragEnd: onDragEnd ?? (_) {},
            isBeingDragged: false,
            isDropTarget: false,
          ),
        ),
      ),
    ),
  );
}

/// The point on the bar's midline [across] of the way along it.
Offset _onBar(WidgetTester tester, double across) {
  final pane = tester.getRect(find.byType(LinkPaneView));
  return pane.topLeft + Offset(pane.width * across, PaneBar.height / 2);
}

/// Drags the bar from [across] of its width to [to], in steps as a hand
/// would, and lets go there.
Future<void> _dragBar(
  WidgetTester tester, {
  required double across,
  required Offset to,
}) async {
  final from = _onBar(tester, across);
  await tester.timedDragFrom(
    from,
    to - from,
    const Duration(milliseconds: 200),
  );
  await tester.pumpAndSettle();
}

List<String> _staged(WidgetTester tester) => [
  for (final session
      in tester.widget<LinkStage>(find.byType(LinkStage)).sessions)
    session.id,
];

void main() {
  group('holdsOnlyToolPanes', () {
    test('is true once the Link pane is all that is left', () {
      const expected = true;
      final workspace = Workspace.single(linkPaneId);

      expect(holdsOnlyToolPanes(workspace), expected);
    });

    test('is false while a terminal pane remains', () {
      const expected = false;
      final workspace = Workspace.single(
        'a',
      ).dock(paneId: linkPaneId, edge: DockEdge.top, share: linkPaneShare);

      expect(holdsOnlyToolPanes(workspace), expected);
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

  group('dragging the bar', () {
    // Down the middle of the bar, at fractions of its width: on the title,
    // and on the blank stretches either side of the counts.
    for (final (place, across) in [
      ('the title', 0.03),
      ('the blank beside the title', 0.4),
      ('the blank at the far end', 0.9),
    ]) {
      testWidgets('starts from $place', (tester) async {
        const expected = [linkPaneId];
        final dragged = <String>[];
        await _pump(tester, [], onDragEnd: dragged.add);

        await _dragBar(tester, across: across, to: const Offset(400, 300));

        expect(dragged, expected);
      });
    }

    testWidgets('reports a drop point that moves it beside a pane', (
      tester,
    ) async {
      const expected = (order: 'a,$linkPaneId', axis: SplitAxis.row);
      final docked = Workspace.single(
        'a',
      ).dock(paneId: linkPaneId, edge: DockEdge.top, share: linkPaneShare);
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      var dropped = Offset.zero;
      await _pump(
        tester,
        [],
        onDragUpdate: (position) => dropped = position,
        onDragEnd: (_) {},
      );

      await _dragBar(
        tester,
        across: 0.9,
        to: Offset(window.width * 0.95, window.height * 0.6),
      );
      final target = dropTargetAt(
        docked,
        dropped.dx / window.width,
        dropped.dy / window.height,
      )!;
      final moved = docked.move(
        sourceId: linkPaneId,
        targetId: target.id,
        side: target.side!,
      );

      expect((
        order: moved.sessionIds.join(','),
        axis: (moved.root as SplitNode).axis,
      ), expected);
    });

    testWidgets('a click on its blank still only collapses the pane', (
      tester,
    ) async {
      const expected = (collapses: 1, drags: 0, menus: 0);
      var collapses = 0;
      var drags = 0;
      await _pump(
        tester,
        [],
        onToggleCollapse: () => collapses++,
        onDragEnd: (_) => drags++,
      );

      await tester.tapAt(_onBar(tester, 0.4));
      await tester.pumpAndSettle(kDoubleTapTimeout);

      expect((
        collapses: collapses,
        drags: drags,
        menus: find.text('Sequencer').evaluate().length,
      ), expected);
    });

    testWidgets('a click on the title still opens the menu', (tester) async {
      const expected = 1;
      await _pump(tester, [], onToggleCollapse: () {}, onDragEnd: (_) {});

      await tester.tap(find.text('◉ Heartbeat ▾'));
      // A collapsible bar waits out a possible double click first.
      await tester.pumpAndSettle(kDoubleTapTimeout);

      expect(find.text('Sequencer').evaluate().length, expected);
    });

    testWidgets('a right click on its blank still opens the menu', (
      tester,
    ) async {
      const expected = 1;
      await _pump(tester, [], onDragEnd: (_) {});

      await tester.tapAt(_onBar(tester, 0.4), buttons: kSecondaryButton);
      await tester.pumpAndSettle();

      expect(find.text('Sequencer').evaluate().length, expected);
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
      const expected = [LinkTheme.cat];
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
      CatHome,
    ];

    final made = [
      for (final theme in LinkTheme.values)
        linkDisplayFor(theme, seed: 1, coat: CatCoat.orange)(),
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
                coat: CatCoat.orange,
              ),
              onSelect: (_) {},
              slot: ToolPaneSlot(
                paneId: linkPaneId,
                focusNode: focus,
                focused: false,
                theme: terminalThemeFor(TerminalColorScheme.defaultScheme),
                onFocus: () {},
                onKeyEvent: (node, event) {
                  if (event is KeyDownEvent) passed.add(event.logicalKey);
                  return KeyEventResult.handled;
                },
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
              ),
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
