import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_preview_card.dart';
import 'package:orthanc/link_preview_sample.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/settings_dialog.dart';
import 'package:orthanc/settings_validation.dart';
import 'package:orthanc/terminal_font_families.dart';
import 'package:orthanc/terminal_preview.dart';

void main() {
  late Directory tempDir;

  final quakeCheckbox = find.widgetWithText(
    CheckboxListTile,
    'Start quake mode at login',
  );
  final linkPreviewCheckbox = find.widgetWithText(
    CheckboxListTile,
    'Preview links on hover',
  );
  final neverField = find.byKey(const Key('linkPreviewNeverField'));
  final onlyField = find.byKey(const Key('linkPreviewOnlyField'));

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync(
      'orthanc_settings_dialog_test',
    );
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  Future<ValueNotifier<Settings>> pumpDialog(
    WidgetTester tester, {
    Settings initial = const Settings(),
    bool Function(String)? exists,
    String version = '1.1.4',
    Future<void> Function(bool)? setLaunchAtLogin,
  }) async {
    final settings = ValueNotifier(initial);
    final file = File('${tempDir.path}/settings.json');
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showSettingsDialog(
              context,
              settings: settings,
              file: file,
              exists: exists ?? (_) => true,
              detectedDefault: 'cmd.exe',
              version: version,
              setLaunchAtLogin: setLaunchAtLogin ?? (_) async {},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return settings;
  }

  testWidgets('field is prefilled with the current executablePath', (
    tester,
  ) async {
    const expected = r'C:\custom\shell.exe';

    await pumpDialog(tester, initial: const Settings(executablePath: expected));

    final field = tester.widget<TextField>(
      find.byKey(const Key('executablePathField')),
    );
    expect(field.controller!.text, expected);
  });

  testWidgets('color scheme dropdown is prefilled with the current selection', (
    tester,
  ) async {
    const expected = TerminalColorScheme.dracula;

    await pumpDialog(tester, initial: const Settings(colorScheme: expected));

    final dropdown = tester.widget<DropdownButton<TerminalColorScheme>>(
      find.byType(DropdownButton<TerminalColorScheme>),
    );
    expect(dropdown.value, expected);
  });

  testWidgets('preview reflects the pending selection before Save', (
    tester,
  ) async {
    const initial = TerminalColorScheme.dracula;
    const expected = TerminalColorScheme.monokai;
    final settings = await pumpDialog(
      tester,
      initial: const Settings(colorScheme: initial),
    );

    final before = tester.widget<TerminalPreview>(find.byType(TerminalPreview));
    expect(before.scheme, initial);

    await tester.tap(find.byType(DropdownButton<TerminalColorScheme>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monokai').last);
    await tester.pumpAndSettle();

    final after = tester.widget<TerminalPreview>(find.byType(TerminalPreview));
    expect(after.scheme, expected);
    expect(settings.value.colorScheme, initial);
  });

  testWidgets('Save persists the picked color scheme', (tester) async {
    const expected = TerminalColorScheme.monokai;
    final settings = await pumpDialog(tester);

    await tester.tap(find.byType(DropdownButton<TerminalColorScheme>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monokai').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(settings.value.colorScheme, expected);
  });

  testWidgets('shows the app version', (tester) async {
    const expected = 'v1.1.4';

    await pumpDialog(tester, version: '1.1.4');

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('shows the detected default as placeholder text when unset', (
    tester,
  ) async {
    const expected = 'default: cmd.exe (detected)';

    await pumpDialog(tester);

    final field = tester.widget<TextField>(
      find.byKey(const Key('executablePathField')),
    );
    expect(field.decoration!.hintText, expected);
  });

  testWidgets('typing a nonexistent path disables Save and shows an error', (
    tester,
  ) async {
    const expected = 'No file exists at this path — the old value is kept.';
    await pumpDialog(tester, exists: (_) => false);

    await tester.enterText(
      find.byKey(const Key('executablePathField')),
      r'C:\missing\shell.exe',
    );
    await tester.pump();

    final save = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Save'),
    );
    expect(save.onPressed, isNull);
    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('Save persists a valid path and updates settings', (
    tester,
  ) async {
    const expected = r'C:\custom\shell.exe';
    final settings = await pumpDialog(tester);

    await tester.enterText(
      find.byKey(const Key('executablePathField')),
      expected,
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(settings.value.executablePath, expected);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Reset clears the field and is disabled when already empty', (
    tester,
  ) async {
    const expected = '';
    await pumpDialog(tester, initial: const Settings(executablePath: 'x'));

    await tester.tap(find.widgetWithText(TextButton, 'Reset to default'));
    await tester.pump();

    final field = tester.widget<TextField>(
      find.byKey(const Key('executablePathField')),
    );
    expect(field.controller!.text, expected);
    final reset = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Reset to default'),
    );
    expect(reset.onPressed, isNull);
  });

  testWidgets('Reset color scheme is disabled when already the default', (
    tester,
  ) async {
    await pumpDialog(tester);

    final reset = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Reset scheme'),
    );
    expect(reset.onPressed, isNull);
  });

  testWidgets('Reset color scheme reverts the pending selection to default', (
    tester,
  ) async {
    const expected = TerminalColorScheme.defaultScheme;
    await pumpDialog(
      tester,
      initial: const Settings(colorScheme: TerminalColorScheme.dracula),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Reset scheme'));
    await tester.pumpAndSettle();

    final dropdown = tester.widget<DropdownButton<TerminalColorScheme>>(
      find.byType(DropdownButton<TerminalColorScheme>),
    );
    expect(dropdown.value, expected);
    final reset = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Reset scheme'),
    );
    expect(reset.onPressed, isNull);
  });

  testWidgets('Cancel closes without persisting', (tester) async {
    const expected = null;
    final settings = await pumpDialog(tester);

    await tester.enterText(
      find.byKey(const Key('executablePathField')),
      r'C:\custom\shell.exe',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(settings.value.executablePath, expected);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('saving carries the link preview settings through unchanged', (
    tester,
  ) async {
    const expected = Settings(
      linkPreviewEnabled: true,
      linkPreviewNever: ['^never/'],
      linkPreviewOnly: ['^only/'],
    );
    final settings = await pumpDialog(tester, initial: expected);

    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(settings.value.linkPreviewEnabled, expected.linkPreviewEnabled);
    expect(settings.value.linkPreviewNever, expected.linkPreviewNever);
    expect(settings.value.linkPreviewOnly, expected.linkPreviewOnly);
  });

  group('link preview', () {
    Future<void> tickLinkPreview(WidgetTester tester) async {
      await tester.ensureVisible(linkPreviewCheckbox);
      await tester.tap(linkPreviewCheckbox);
      await tester.pump();
    }

    Future<void> enter(WidgetTester tester, Finder field, String text) async {
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
      await tester.pump();
    }

    bool saveEnabled(WidgetTester tester) =>
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Save'))
            .onPressed !=
        null;

    testWidgets('the checkbox is off by default', (tester) async {
      const expected = false;

      await pumpDialog(tester);

      final checkbox = tester.widget<CheckboxListTile>(linkPreviewCheckbox);
      expect(checkbox.value, expected);
    });

    double sampleOpacity(WidgetTester tester) => tester
        .widget<Opacity>(
          find.ancestor(
            of: find.byKey(LinkPreviewCard.cardKey),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    testWidgets('the sample card is shown greyed out while the box is off', (
      tester,
    ) async {
      final expected = LinkPreviewSample.disabledOpacity;

      await pumpDialog(tester);

      await tester.ensureVisible(find.byKey(LinkPreviewCard.cardKey));
      expect(find.byKey(LinkPreviewCard.cardKey), findsOneWidget);
      expect(sampleOpacity(tester), expected);
    });

    testWidgets('ticking the box brings the sample card to full strength', (
      tester,
    ) async {
      const expected = 1.0;

      await pumpDialog(tester);
      await tickLinkPreview(tester);

      expect(sampleOpacity(tester), expected);
    });

    testWidgets('the sample card sits below the "Only" note', (tester) async {
      await pumpDialog(tester);

      final noteTop = tester.getTopLeft(find.textContaining('"Never" wins')).dy;
      final expectedBelow = true;

      final cardTop = tester.getTopLeft(find.byKey(LinkPreviewCard.cardKey)).dy;

      expect(cardTop > noteTop, expectedBelow);
    });

    testWidgets('the checkbox is prefilled when the setting is on', (
      tester,
    ) async {
      const expected = true;

      await pumpDialog(
        tester,
        initial: const Settings(linkPreviewEnabled: expected),
      );

      final checkbox = tester.widget<CheckboxListTile>(linkPreviewCheckbox);
      expect(checkbox.value, expected);
    });

    testWidgets('both list fields are inert while the checkbox is off', (
      tester,
    ) async {
      const expected = [false, false];

      await pumpDialog(tester);

      final result = [
        tester.widget<TextField>(neverField).enabled,
        tester.widget<TextField>(onlyField).enabled,
      ];
      expect(result, expected);
    });

    testWidgets('ticking the checkbox enables both list fields', (
      tester,
    ) async {
      const expected = [true, true];
      await pumpDialog(tester);

      await tickLinkPreview(tester);

      final result = [
        tester.widget<TextField>(neverField).enabled,
        tester.widget<TextField>(onlyField).enabled,
      ];
      expect(result, expected);
    });

    testWidgets('each field is prefilled with its list, one pattern per line', (
      tester,
    ) async {
      const expected = ['^a/\n^b/', r'^only\.com/'];

      await pumpDialog(
        tester,
        initial: const Settings(
          linkPreviewNever: ['^a/', '^b/'],
          linkPreviewOnly: [r'^only\.com/'],
        ),
      );

      final result = [
        tester.widget<TextField>(neverField).controller!.text,
        tester.widget<TextField>(onlyField).controller!.text,
      ];
      expect(result, expected);
    });

    testWidgets('both list fields use the terminal monospace font', (
      tester,
    ) async {
      const expected = [defaultTerminalFontFamily, defaultTerminalFontFamily];

      await pumpDialog(tester);

      final result = [
        tester.widget<TextField>(neverField).style?.fontFamily,
        tester.widget<TextField>(onlyField).style?.fontFamily,
      ];
      expect(result, expected);
    });

    testWidgets('the other fields keep the default font', (tester) async {
      const expected = null;

      await pumpDialog(tester);

      final field = tester.widget<TextField>(
        find.byKey(const Key('historyLinesField')),
      );
      expect(field.style?.fontFamily, expected);
    });

    testWidgets('Save persists the toggle and both edited lists', (
      tester,
    ) async {
      const expected = [
        true,
        ['^x/', '^y/'],
        ['^only/'],
      ];
      final settings = await pumpDialog(tester);
      await tickLinkPreview(tester);
      await enter(tester, neverField, '^x/\n^y/');
      await enter(tester, onlyField, '^only/');

      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      final result = [
        settings.value.linkPreviewEnabled,
        settings.value.linkPreviewNever,
        settings.value.linkPreviewOnly,
      ];
      expect(result, expected);
    });

    testWidgets('Save drops blank lines and trims the rest', (tester) async {
      const expected = ['^x/', '^y/'];
      final settings = await pumpDialog(tester);
      await tickLinkPreview(tester);
      await enter(tester, neverField, '  ^x/  \n\n   \n^y/\n');

      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      expect(settings.value.linkPreviewNever, expected);
    });

    testWidgets('an invalid Never pattern names its line and disables Save', (
      tester,
    ) async {
      const expected = (true, false);
      await pumpDialog(tester);
      await tickLinkPreview(tester);

      await enter(tester, neverField, '^ok/\n^https://(broken');

      final result = (
        find.textContaining('Line 2').evaluate().isNotEmpty,
        saveEnabled(tester),
      );
      expect(result, expected);
    });

    testWidgets('an invalid Only pattern names its line and disables Save', (
      tester,
    ) async {
      const expected = (true, false);
      await pumpDialog(tester);
      await tickLinkPreview(tester);

      await enter(tester, onlyField, '(broken');

      final result = (
        find.textContaining('Line 1').evaluate().isNotEmpty,
        saveEnabled(tester),
      );
      expect(result, expected);
    });

    testWidgets('fixing the pattern re-enables Save', (tester) async {
      const expected = true;
      await pumpDialog(tester);
      await tickLinkPreview(tester);
      await enter(tester, neverField, '(broken');

      await enter(tester, neverField, '(fixed)');

      expect(saveEnabled(tester), expected);
    });

    testWidgets('an invalid pattern does not block Save while the box is off', (
      tester,
    ) async {
      const expected = true;

      await pumpDialog(
        tester,
        initial: const Settings(linkPreviewNever: ['(broken']),
      );

      expect(saveEnabled(tester), expected);
    });
  });

  testWidgets('history lines field is prefilled with the current value', (
    tester,
  ) async {
    const expected = '50000';

    await pumpDialog(tester, initial: const Settings(historyLines: 50000));

    final field = tester.widget<TextField>(
      find.byKey(const Key('historyLinesField')),
    );
    expect(field.controller!.text, expected);
  });

  testWidgets('history lines field shows the default as placeholder text', (
    tester,
  ) async {
    const expected = 'default: $defaultHistoryLines';

    await pumpDialog(tester);

    final field = tester.widget<TextField>(
      find.byKey(const Key('historyLinesField')),
    );
    expect(field.decoration!.hintText, expected);
  });

  testWidgets(
    'a non-numeric history lines entry disables Save and shows an error',
    (tester) async {
      const expected =
          'Enter a whole number between $minHistoryLines and $maxHistoryLines.';
      await pumpDialog(tester);

      await tester.enterText(
        find.byKey(const Key('historyLinesField')),
        'not-a-number',
      );
      await tester.pump();

      final save = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Save'),
      );
      expect(save.onPressed, isNull);
      expect(find.text(expected), findsOneWidget);
    },
  );

  testWidgets(
    'an out-of-range history lines entry disables Save and shows an error',
    (tester) async {
      await pumpDialog(tester);

      await tester.enterText(
        find.byKey(const Key('historyLinesField')),
        '${maxHistoryLines + 1}',
      );
      await tester.pump();

      final save = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Save'),
      );
      expect(save.onPressed, isNull);
    },
  );

  testWidgets('Save persists a valid history lines entry', (tester) async {
    const expected = 25000;
    final settings = await pumpDialog(tester);

    await tester.enterText(
      find.byKey(const Key('historyLinesField')),
      '$expected',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(settings.value.historyLines, expected);
  });

  testWidgets('font family dropdown is prefilled with the current selection', (
    tester,
  ) async {
    const expected = TerminalFontFamily.jetBrainsMono;

    await pumpDialog(tester, initial: const Settings(fontFamily: expected));

    final dropdown = tester.widget<DropdownButton<TerminalFontFamily>>(
      find.byType(DropdownButton<TerminalFontFamily>),
    );
    expect(dropdown.value, expected);
  });

  testWidgets('font size shows the default when unset', (tester) async {
    const expected = '13';

    await pumpDialog(tester);

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('font size shows the persisted value when set', (tester) async {
    const expected = '18';

    await pumpDialog(tester, initial: const Settings(fontSize: 18));

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('font size below the minimum displays clamped to the minimum', (
    tester,
  ) async {
    const expected = '8';

    await pumpDialog(tester, initial: const Settings(fontSize: 0));

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('the + button increments font size', (tester) async {
    const expected = '14';
    await pumpDialog(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('the - button decrements font size', (tester) async {
    const expected = '12';
    await pumpDialog(tester);

    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump();

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('the + button disables at the maximum font size', (tester) async {
    await pumpDialog(
      tester,
      initial: const Settings(fontSize: maxTerminalFontSize),
    );

    final button = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.add),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the - button disables at the minimum font size', (tester) async {
    await pumpDialog(
      tester,
      initial: const Settings(fontSize: minTerminalFontSize),
    );

    final button = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.remove),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets(
    'Reset font is disabled when family and size are both already default',
    (tester) async {
      await pumpDialog(tester);

      final reset = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Reset font'),
      );
      expect(reset.onPressed, isNull);
    },
  );

  testWidgets('Reset font reverts family and size to default', (tester) async {
    const expectedFamily = TerminalFontFamily.defaultFamily;
    const expectedSize = '13';
    await pumpDialog(
      tester,
      initial: const Settings(
        fontFamily: TerminalFontFamily.jetBrainsMono,
        fontSize: 20,
      ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Reset font'));
    await tester.pumpAndSettle();

    final dropdown = tester.widget<DropdownButton<TerminalFontFamily>>(
      find.byType(DropdownButton<TerminalFontFamily>),
    );
    expect(dropdown.value, expectedFamily);
    expect(find.text(expectedSize), findsOneWidget);
    final reset = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Reset font'),
    );
    expect(reset.onPressed, isNull);
  });

  testWidgets('preview reflects the pending font family and size before Save', (
    tester,
  ) async {
    const expectedFamily = TerminalFontFamily.jetBrainsMono;
    const expectedSize = 14.0;
    await pumpDialog(tester);

    await tester.tap(find.byType(DropdownButton<TerminalFontFamily>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JetBrains Mono').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    final preview = tester.widget<TerminalPreview>(
      find.byType(TerminalPreview),
    );
    expect(preview.fontFamily, terminalFontFamilyName(expectedFamily));
    expect(preview.fontSize, expectedSize);
  });

  testWidgets('Save persists the picked font family and size', (tester) async {
    const expectedFamily = TerminalFontFamily.jetBrainsMono;
    const expectedSize = 14.0;
    final settings = await pumpDialog(tester);

    await tester.tap(find.byType(DropdownButton<TerminalFontFamily>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JetBrains Mono').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(settings.value.fontFamily, expectedFamily);
    expect(settings.value.fontSize, expectedSize);
  });

  testWidgets(
    'start-quake-at-login checkbox is prefilled with the current setting',
    (tester) async {
      const expected = true;

      await pumpDialog(
        tester,
        initial: const Settings(startQuakeAtLogin: expected),
      );

      final checkbox = tester.widget<CheckboxListTile>(quakeCheckbox);
      expect(checkbox.value, expected);
    },
  );

  testWidgets('Save persists the toggled start-quake-at-login setting', (
    tester,
  ) async {
    const expected = true;
    final settings = await pumpDialog(tester);

    await tester.ensureVisible(quakeCheckbox);
    await tester.tap(quakeCheckbox);
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(settings.value.startQuakeAtLogin, expected);
  });

  testWidgets(
    'Cancel does not persist a toggled start-quake-at-login setting',
    (tester) async {
      const expected = false;
      final settings = await pumpDialog(tester);

      await tester.ensureVisible(quakeCheckbox);
      await tester.tap(quakeCheckbox);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(settings.value.startQuakeAtLogin, expected);
    },
  );

  group('native login-item registration', () {
    testWidgets('Save with a toggled setting calls setLaunchAtLogin', (
      tester,
    ) async {
      const expected = [true];
      final calls = <bool>[];
      await pumpDialog(
        tester,
        setLaunchAtLogin: (enabled) async => calls.add(enabled),
      );

      await tester.ensureVisible(quakeCheckbox);
      await tester.tap(quakeCheckbox);
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      expect(calls, expected);
    });

    testWidgets(
      'Save with an unchanged setting does not call setLaunchAtLogin',
      (tester) async {
        const expected = <bool>[];
        final calls = <bool>[];
        await pumpDialog(
          tester,
          setLaunchAtLogin: (enabled) async => calls.add(enabled),
        );

        await tester.tap(find.widgetWithText(TextButton, 'Save'));
        await tester.pumpAndSettle();

        expect(calls, expected);
      },
    );
  });
}
