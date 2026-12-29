import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/app_root.dart';
import 'package:orthanc/settings.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory;

  setUp(
    () => directory = Directory.systemTemp.createTempSync('app-root-test-'),
  );
  tearDown(() => directory.deleteSync(recursive: true));

  testWidgets('a settings change hides the quote, and brings it back', (
    tester,
  ) async {
    const quote = 'So it begins.';
    File(p.join(directory.path, 'quote.json')).writeAsStringSync(
      jsonEncode({
        'text': quote,
        'updatedAt': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      }),
    );
    final settings = ValueNotifier(const Settings());
    // Unmounted even when an expectation fails, so the watch stops reading.
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppRoot(
            settings: settings,
            // Neither an update check nor the note that follows one.
            isFirstInstance: false,
            onEmpty: (_) {},
            supportDir: directory,
            paneOffers: const Stream.empty(),
            linkPaneRequests: const Stream.empty(),
            gitPaneRequests: const Stream.empty(),
            saveSettings: (next) => settings.value = next,
            isQuake: false,
            startSession: (_) {},
            statusDir: directory,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(quote), findsOneWidget);

    settings.value = const Settings(showStatusQuote: false);
    await tester.pumpAndSettle();
    expect(find.text(quote), findsNothing);

    settings.value = const Settings();
    await tester.pumpAndSettle();
    expect(find.text(quote), findsOneWidget);
  });
}
