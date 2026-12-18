import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/pane_bar.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/session.dart';
import 'package:orthanc/working_ring.dart';

/// The pane's title, which names its executable until a program says more.
final _title = find.text('cmd.exe');

void main() {
  Future<Session> pumpPaneBar(WidgetTester tester, {double width = 600}) async {
    final session = Session(id: 'a', executable: 'cmd.exe');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: PaneBar(
                session: session,
                focused: true,
                accent: const Color(0xFF268BD2),
                attentionAccent: const Color(0xFFB58900),
                canCollapse: true,
                collapsed: false,
                canDrag: false,
                onDragStart: (_) {},
                onDragUpdate: (_, _) {},
                onDragEnd: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    return session;
  }

  testWidgets('shows no status for a program that reports none', (
    tester,
  ) async {
    await pumpPaneBar(tester);

    expect(find.byKey(PaneBar.statusKey), findsNothing);
    expect(find.byKey(PaneBar.reasonKey), findsNothing);
  });

  testWidgets('puts the working ring left of the title, alone', (tester) async {
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(
      ProgramState.working,
      'compiling',
    );
    await tester.pump();

    expect(find.byType(WorkingRing), findsOneWidget);
    expect(find.text('⏳', findRichText: true), findsNothing);
    expect(
      tester.getTopRight(find.byKey(PaneBar.statusKey)).dx,
      lessThanOrEqualTo(tester.getTopLeft(_title).dx),
    );
    expect(find.byKey(PaneBar.reasonKey), findsNothing);
  });

  testWidgets('keeps why a program is blocked at the right', (tester) async {
    const mark = '❓';
    const reason = 'trust this folder';
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(
      ProgramState.blocked,
      'trust this folder',
    );
    await tester.pump();

    expect(find.text(mark, findRichText: true), findsOneWidget);
    expect(
      tester.getTopRight(find.byKey(PaneBar.statusKey)).dx,
      lessThanOrEqualTo(tester.getTopLeft(_title).dx),
    );
    expect(find.text(reason, findRichText: true), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(PaneBar.reasonKey)).dx,
      greaterThanOrEqualTo(tester.getTopRight(_title).dx),
    );
  });

  testWidgets('keeps why a program failed at the right', (tester) async {
    const mark = '❌';
    const reason = 'rate limit reached';
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(
      ProgramState.error,
      'rate limit reached',
    );
    await tester.pump();

    expect(find.text(mark, findRichText: true), findsOneWidget);
    expect(
      tester.getTopRight(find.byKey(PaneBar.statusKey)).dx,
      lessThanOrEqualTo(tester.getTopLeft(_title).dx),
    );
    expect(find.text(reason, findRichText: true), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(PaneBar.reasonKey)).dx,
      greaterThanOrEqualTo(tester.getTopRight(_title).dx),
    );
  });

  testWidgets('shows a finished program as its mark alone', (tester) async {
    const mark = '✅';
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(
      ProgramState.done,
      'all green',
    );
    await tester.pump();

    expect(find.text(mark, findRichText: true), findsOneWidget);
    expect(
      tester.getTopRight(find.byKey(PaneBar.statusKey)).dx,
      lessThanOrEqualTo(tester.getTopLeft(_title).dx),
    );
    expect(find.byKey(PaneBar.reasonKey), findsNothing);
  });

  testWidgets('shows a blocked program with no reason as its mark alone', (
    tester,
  ) async {
    const mark = '❓';
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(ProgramState.blocked, '');
    await tester.pump();

    expect(find.text(mark, findRichText: true), findsOneWidget);
    expect(
      tester.getTopRight(find.byKey(PaneBar.statusKey)).dx,
      lessThanOrEqualTo(tester.getTopLeft(_title).dx),
    );
    expect(find.byKey(PaneBar.reasonKey), findsNothing);
  });

  testWidgets('keeps the state in words on hover and for screen readers', (
    tester,
  ) async {
    const expected = 'blocked: trust this folder';
    final semantics = tester.ensureSemantics();
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(
      ProgramState.blocked,
      'trust this folder',
    );
    await tester.pump();

    expect(find.byTooltip(expected), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(expected)), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a long reason does not overflow a very narrow pane', (
    tester,
  ) async {
    final session = await pumpPaneBar(tester, width: 60);

    session.programStatus.value = ProgramStatus(
      ProgramState.blocked,
      'allow Bash to run ${'a very long command ' * 10}',
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('a long reason is cut short in a narrow pane, not overflowed', (
    tester,
  ) async {
    final session = await pumpPaneBar(tester, width: 120);

    session.programStatus.value = ProgramStatus(
      ProgramState.blocked,
      'allow Bash to run ${'a very long command ' * 10}',
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(PaneBar.reasonKey)).width, lessThan(120));
  });
}
