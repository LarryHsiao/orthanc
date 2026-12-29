import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/copy_marker.dart';
import 'package:orthanc/copy_marker_chips.dart';
import 'package:orthanc/pane_view.dart';
import 'package:orthanc/session.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';
import 'package:orthanc/terminal_font_families.dart';
import 'package:path/path.dart' as p;
import 'package:xterm/xterm.dart';

void main() {
  final theme = terminalThemeFor(TerminalColorScheme.dracula);
  const blockName = 'chip-test-block.sh';
  String? clipboardText;

  setUp(() {
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> showPane(
    WidgetTester tester,
    Session session, {
    double fontSize = defaultTerminalFontSize,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: PaneView(
          session: session,
          focused: true,
          onFocus: () {},
          onKeyEvent: (node, event) => KeyEventResult.ignored,
          canCollapse: false,
          collapsed: false,
          theme: theme,
          fontFamily: terminalFontFamilyName(TerminalFontFamily.defaultFamily),
          fontSize: fontSize,
          onToggleCollapse: () {},
          onExpand: () {},
          canDrag: false,
          onDragStart: (_) {},
          onDragUpdate: (_, _) {},
          onDragEnd: (_) {},
          isDropTarget: false,
          isBeingDragged: false,
          dropSide: null,
          isFileDropTarget: false,
        ),
      ),
    ),
  );

  Future<Session> pumpPane(WidgetTester tester, String output) async {
    final session = Session(id: 'a', executable: 'cmd.exe');
    addTearDown(session.dispose);
    session.terminal.write(output);
    await showPane(tester, session);
    await tester.pump();
    return session;
  }

  testWidgets('a marker in the pane draws a chip', (tester) async {
    await pumpPane(tester, '⧉ copy:$blockName');

    expect(find.byKey(CopyMarkerChips.chipKey), findsOneWidget);
  });

  String rows(int count) => List.filled(count, 'row\r\n').join();

  /// How far below its marker's cell the chip is drawn, once the frame's own
  /// layout has settled the scroll position.
  double driftOf(WidgetTester tester, Terminal terminal) {
    final render = tester
        .state<TerminalViewState>(find.byType(TerminalView))
        .renderTerminal;
    final lines = terminal.buffer.lines;
    final row = Iterable<int>.generate(
      lines.length,
    ).firstWhere((row) => lines[row].getText().contains('copy:'));
    final cell = render.localToGlobal(render.getOffset(CellOffset(0, row)));
    return tester.getTopLeft(find.byKey(CopyMarkerChips.chipKey)).dy - cell.dy;
  }

  ScrollPosition scrollOf(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(TerminalView),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  testWidgets('output that first overflows the pane keeps the chip on its '
      'row', (tester) async {
    final session = await pumpPane(tester, rows(30));
    const expected = 0.0;

    session.terminal.write('⧉ copy:$blockName\r\n${rows(20)}');
    await tester.pump();

    expect(driftOf(tester, session.terminal), moreOrLessEquals(expected));
  });

  testWidgets('output that scrolls a full pane keeps the chip on its row', (
    tester,
  ) async {
    final session = await pumpPane(tester, rows(200));
    const expected = 0.0;

    session.terminal.write('⧉ copy:$blockName\r\n${rows(5)}');
    await tester.pump();

    expect(driftOf(tester, session.terminal), moreOrLessEquals(expected));
  });

  testWidgets('output while scrolled up keeps the chip on its row', (
    tester,
  ) async {
    final session = await pumpPane(
      tester,
      '${rows(200)}⧉ copy:$blockName\r\n${rows(5)}',
    );
    final position = scrollOf(tester);
    position.jumpTo(position.maxScrollExtent - 60);
    await tester.pump();
    const expected = 0.0;

    session.terminal.write(rows(5));
    await tester.pump();

    expect(driftOf(tester, session.terminal), moreOrLessEquals(expected));
  });

  // The next two scroll in a way the chips cannot foresee, so they settle one
  // frame later, with nothing further written.
  testWidgets('enlarging the text keeps the chip on its row', (tester) async {
    final session = await pumpPane(tester, 'a\r\n⧉ copy:$blockName\r\n');
    const expected = 0.0;

    await showPane(tester, session, fontSize: defaultTerminalFontSize + 6);
    await tester.pump();

    expect(driftOf(tester, session.terminal), moreOrLessEquals(expected));
  });

  testWidgets('clearing the scrollback while scrolled up keeps the chip on '
      'its row', (tester) async {
    final session = await pumpPane(tester, rows(200));
    final position = scrollOf(tester);
    position.jumpTo(position.maxScrollExtent - 600);
    await tester.pump();
    const expected = 0.0;

    session.terminal.write('\x1b[3J\x1b[2J\x1b[H');
    await tester.pump();
    session.terminal.write('⧉ copy:$blockName\r\n${rows(60)}');
    await tester.pump();
    await tester.pump();

    expect(driftOf(tester, session.terminal), moreOrLessEquals(expected));
  });

  testWidgets('the chip label is as wide as the cells it covers', (
    tester,
  ) async {
    await pumpPane(tester, '⧉ copy:$blockName');
    final chip = find.byKey(CopyMarkerChips.chipKey);
    final expected = tester.getSize(chip).width;

    final label = tester.renderObject<RenderParagraph>(
      find.descendant(of: chip, matching: find.byType(RichText)),
    );

    expect(
      label.getMaxIntrinsicWidth(double.infinity),
      moreOrLessEquals(expected, epsilon: 0.01),
    );
  });

  testWidgets('clicking the chip puts the block file on the clipboard', (
    tester,
  ) async {
    const expected = 'echo chip\n';
    final dir = Directory(copyBlockDirectory)..createSync(recursive: true);
    final file = File(p.join(dir.path, blockName))..writeAsStringSync(expected);
    addTearDown(file.deleteSync);
    await pumpPane(tester, '⧉ copy:$blockName');

    await tester.tapAt(tester.getCenter(find.byKey(CopyMarkerChips.chipKey)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(clipboardText, expected);
  });

  testWidgets('hovering the chip brightens it', (tester) async {
    await pumpPane(tester, '⧉ copy:$blockName');
    Color? fill() =>
        (tester
                    .widget<DecoratedBox>(find.byKey(CopyMarkerChips.chipKey))
                    .decoration
                as BoxDecoration)
            .color;
    final idle = fill();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);

    await mouse.moveTo(tester.getCenter(find.byKey(CopyMarkerChips.chipKey)));
    await tester.pump();
    final hover = fill();

    expect(hover, isNot(idle));
  });

  testWidgets('a click flashes Copied, then the chip reverts', (tester) async {
    final dir = Directory(copyBlockDirectory)..createSync(recursive: true);
    final file = File(p.join(dir.path, blockName))..writeAsStringSync('x');
    addTearDown(file.deleteSync);
    await pumpPane(tester, '⧉ copy:$blockName');

    await tester.tapAt(tester.getCenter(find.byKey(CopyMarkerChips.chipKey)));
    await tester.pump(const Duration(milliseconds: 400));
    final during = find.textContaining('✓ Copied').evaluate().length;
    await tester.pump(const Duration(seconds: 2));
    final after = find.textContaining('✓ Copied').evaluate().length;

    expect([during, after], [1, 0]);
  });

  testWidgets('a click on a missing block flashes nothing', (tester) async {
    await pumpPane(tester, '⧉ copy:absent-block.sh');

    await tester.tapAt(tester.getCenter(find.byKey(CopyMarkerChips.chipKey)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('✓ Copied'), findsNothing);
  });

  testWidgets('the chip dims again once the pointer leaves', (tester) async {
    await pumpPane(tester, '⧉ copy:$blockName');
    Color? fill() =>
        (tester
                    .widget<DecoratedBox>(find.byKey(CopyMarkerChips.chipKey))
                    .decoration
                as BoxDecoration)
            .color;
    final idle = fill();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byKey(CopyMarkerChips.chipKey)));
    await tester.pump();

    await mouse.moveTo(const Offset(2000, 2000));
    await tester.pump();

    expect(fill(), idle);
  });
}
