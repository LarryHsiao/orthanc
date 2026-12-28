import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/settings_validation.dart';
import 'package:orthanc/workspace_view.dart';

/// Presses the real chords on the real workspace. No shell is started: the
/// panes are handed a starter that only counts them.
void main() {
  late Directory supportDir;
  late List<Settings> saved;
  late int started;

  setUp(() {
    supportDir = Directory.systemTemp.createTempSync('orthanc_zoom_test');
    saved = [];
    started = 0;
  });

  tearDown(() {
    supportDir.deleteSync(recursive: true);
  });

  Future<void> pumpWorkspace(
    WidgetTester tester, {
    Settings initial = const Settings(),
  }) async {
    final settings = ValueNotifier(initial);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspaceView(
            settings: settings,
            onEmpty: (_) {},
            supportDir: supportDir,
            paneOffers: const Stream.empty(),
            linkPaneRequests: const Stream.empty(),
            gitPaneRequests: const Stream.empty(),
            saveSettings: (next) {
              saved.add(next);
              settings.value = next;
            },
            isQuake: false,
            startSession: (_) => started++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Cmd on macOS, Ctrl on Windows — the workspace reads the real platform.
  final zoomModifier = Platform.isWindows
      ? LogicalKeyboardKey.controlLeft
      : LogicalKeyboardKey.metaLeft;

  Future<void> hold(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    required List<LogicalKeyboardKey> modifiers,
    required int repeats,
  }) async {
    for (final modifier in modifiers) {
      await tester.sendKeyDownEvent(modifier);
    }
    await tester.sendKeyDownEvent(key);
    for (var i = 0; i < repeats; i++) {
      await tester.sendKeyRepeatEvent(key);
    }
    await tester.sendKeyUpEvent(key);
    for (final modifier in modifiers) {
      await tester.sendKeyUpEvent(modifier);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('holding the larger chord saves on the press and each repeat', (
    tester,
  ) async {
    const expected = [14.0, 15.0, 16.0];
    await pumpWorkspace(tester);

    await hold(
      tester,
      LogicalKeyboardKey.equal,
      modifiers: [zoomModifier],
      repeats: 2,
    );

    expect([for (final settings in saved) settings.fontSize], expected);
  });

  testWidgets('a zoom at the size limit saves nothing', (tester) async {
    const expected = <Settings>[];
    await pumpWorkspace(
      tester,
      initial: const Settings(fontSize: maxTerminalFontSize),
    );

    await hold(
      tester,
      LogicalKeyboardKey.equal,
      modifiers: [zoomModifier],
      repeats: 2,
    );

    expect(saved, expected);
  });

  testWidgets('holding the split chord splits only once', (tester) async {
    const expected = 2;
    await pumpWorkspace(tester);
    final (key, modifiers) = Platform.isWindows
        ? (
            LogicalKeyboardKey.equal,
            [LogicalKeyboardKey.altLeft, LogicalKeyboardKey.shiftLeft],
          )
        : (LogicalKeyboardKey.keyD, [LogicalKeyboardKey.metaLeft]);

    await hold(tester, key, modifiers: modifiers, repeats: 2);

    expect(started, expected);
  });
}
