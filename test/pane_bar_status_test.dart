import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/pane_bar.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/session.dart';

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
  });

  testWidgets('shows the status as the program reports it', (tester) async {
    const expected = 'working';
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(ProgramState.working, '');
    await tester.pump();

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('shows why a program is blocked, in full on hover', (
    tester,
  ) async {
    const expected = 'blocked: trust this folder';
    final session = await pumpPaneBar(tester);

    session.programStatus.value = const ProgramStatus(
      ProgramState.blocked,
      'trust this folder',
    );
    await tester.pump();

    expect(find.text(expected), findsOneWidget);
    expect(find.byTooltip(expected), findsOneWidget);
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
    expect(tester.getSize(find.byKey(PaneBar.statusKey)).width, lessThan(120));
  });
}
