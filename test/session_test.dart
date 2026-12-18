import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/session.dart';
import 'package:orthanc/settings.dart';

void main() {
  test('defaults historyLines to defaultHistoryLines', () {
    const expected = defaultHistoryLines;

    final session = Session(id: 'a', executable: 'cmd.exe');

    expect(session.historyLines, expected);
  });

  test('terminal.maxLines reflects the given historyLines', () {
    const expected = 50000;

    final session = Session(
      id: 'a',
      executable: 'cmd.exe',
      historyLines: expected,
    );

    expect(session.terminal.maxLines, expected);
  });

  test('stores the id and executable it is given', () {
    const expectedId = 'a';
    const expectedExecutable = 'cmd.exe';

    final session = Session(id: expectedId, executable: expectedExecutable);

    expect(session.id, expectedId);
    expect(session.executable, expectedExecutable);
  });

  test('starts with its activity set to its executable', () {
    const expectedActivity = 'cmd.exe';

    final session = Session(id: 'a', executable: 'cmd.exe');

    expect(session.activity.value, expectedActivity);
  });

  test('starts with no name', () {
    const expectedName = '';

    final session = Session(id: 'a', executable: 'cmd.exe');

    expect(session.name.value, expectedName);
  });

  test('keeps no name when a program sets its title before any folder', () {
    const expectedName = '';
    const expectedActivity = '✳ Thinking…';
    final session = Session(id: 'a', executable: 'cmd.exe');

    session.terminal.write('\x1b]0;$expectedActivity\x07');

    expect(session.name.value, expectedName);
    expect(session.activity.value, expectedActivity);
  });

  test('takes the folder the shell announces after a program title', () {
    const expectedName = '/Users/larry/orthanc';
    final session = Session(id: 'a', executable: 'cmd.exe');
    session.terminal.write('\x1b]0;✳ Thinking…\x07');

    session.terminal.write('\x1b]1;$expectedName\x07');

    expect(session.name.value, expectedName);
  });

  test('keeps the announced folder when a program sets its title', () {
    const expectedName = '/Users/larry/orthanc';
    final session = Session(id: 'a', executable: 'cmd.exe');
    session.terminal.write('\x1b]1;$expectedName\x07');

    session.terminal.write('\x1b]0;✳ Thinking…\x07');

    expect(session.name.value, expectedName);
  });

  test('starts with no manual name', () {
    const expectedManualName = '';

    final session = Session(id: 'a', executable: 'cmd.exe');

    expect(session.manualName.value, expectedManualName);
  });

  test('starts with needsAttention false', () {
    const expected = false;

    final session = Session(id: 'a', executable: 'cmd.exe');

    expect(session.needsAttention.value, expected);
  });

  test('a single activity change never arms needsAttention', () {
    fakeAsync((async) {
      const expected = false;
      final session = Session(id: 'a', executable: 'cmd.exe');

      session.activity.value = 'thinking';
      async.elapse(const Duration(seconds: 3));

      expect(session.needsAttention.value, expected);
    });
  });

  test('two activity changes further apart than the burst window never arm '
      'needsAttention', () {
    fakeAsync((async) {
      const expected = false;
      final session = Session(id: 'a', executable: 'cmd.exe');

      session.activity.value = 'thinking';
      async.elapse(const Duration(seconds: 2));
      session.activity.value = 'still thinking';
      async.elapse(const Duration(seconds: 3));

      expect(session.needsAttention.value, expected);
    });
  });

  test('a burst of activity followed by quiet sets needsAttention, once '
      'unfocused', () {
    fakeAsync((async) {
      const expected = true;
      final session = Session(id: 'a', executable: 'cmd.exe');

      session.activity.value = 'thinking';
      async.elapse(const Duration(milliseconds: 900));
      session.activity.value = 'still thinking';
      async.elapse(const Duration(seconds: 3));

      expect(session.needsAttention.value, expected);
    });
  });

  test('needsAttention does not fire before the quiet threshold elapses', () {
    fakeAsync((async) {
      const expected = false;
      final session = Session(id: 'a', executable: 'cmd.exe');

      session.activity.value = 'thinking';
      async.elapse(const Duration(milliseconds: 900));
      session.activity.value = 'still thinking';
      async.elapse(const Duration(milliseconds: 500));

      expect(session.needsAttention.value, expected);
    });
  });

  testWidgets('needsAttention never fires while the pane is focused', (
    tester,
  ) async {
    const expected = false;
    final session = Session(id: 'a', executable: 'cmd.exe');
    addTearDown(session.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Focus(focusNode: session.focusNode, child: const SizedBox()),
      ),
    );
    session.focusNode.requestFocus();
    await tester.pump();
    expect(session.focusNode.hasFocus, isTrue);

    session.activity.value = 'thinking';
    await tester.pump(const Duration(milliseconds: 900));
    session.activity.value = 'still thinking';
    await tester.pump(const Duration(seconds: 3));

    expect(session.needsAttention.value, expected);
  });

  testWidgets('gaining focus clears an already-set needsAttention flag', (
    tester,
  ) async {
    const expected = false;
    final session = Session(id: 'a', executable: 'cmd.exe');
    addTearDown(session.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Focus(focusNode: session.focusNode, child: const SizedBox()),
      ),
    );
    session.needsAttention.value = true;

    session.focusNode.requestFocus();
    await tester.pump();

    expect(session.needsAttention.value, expected);
  });

  test('dispose() cancels a pending quiet timer without throwing', () {
    fakeAsync((async) {
      final session = Session(id: 'a', executable: 'cmd.exe');
      session.activity.value = 'thinking';
      async.elapse(const Duration(milliseconds: 900));
      session.activity.value = 'still thinking';

      expect(session.dispose, returnsNormally);
      async.elapse(const Duration(seconds: 3));
    });
  });

  test('releasePty returns null when the session was never started', () {
    const expected = null;
    final session = Session(id: 'a', executable: 'cmd.exe');

    expect(session.releasePty(), expected);
  });

  test('releasePty is safe to call before a later dispose', () {
    final session = Session(id: 'a', executable: 'cmd.exe');

    session.releasePty();

    expect(session.dispose, returnsNormally);
  });

  test('releasePty is idempotent — a second call also returns null', () {
    const expected = null;
    final session = Session(id: 'a', executable: 'cmd.exe');
    session.releasePty();

    expect(session.releasePty(), expected);
  });

  test('handOffTo attempts nothing and returns false for a never-started '
      'session', () async {
    const expected = false;
    final session = Session(id: 'a', executable: 'cmd.exe');

    final result = await session.handOffTo(
      'some-endpoint',
      metadata: Uint8List(0),
    );

    expect(result, expected);
  });

  test('dispose() on a never-started session does not throw', () {
    final session = Session(id: 'a', executable: 'cmd.exe');

    expect(session.dispose, returnsNormally);
  });

  test('dispose() is safe to call twice', () {
    final session = Session(id: 'a', executable: 'cmd.exe');
    session.dispose();

    expect(session.dispose, returnsNormally);
  });
}
