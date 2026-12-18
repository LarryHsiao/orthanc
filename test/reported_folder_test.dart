import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/reported_folder.dart';
import 'package:orthanc/session.dart';

void main() {
  late ReportedFolder reported;
  var now = DateTime(2026);

  setUp(() {
    now = DateTime(2026);
    reported = ReportedFolder.fresh();
  });
  tearDown(() => reported.clear());

  void write(String text) => reported.file.writeAsStringSync(text);

  String? readAfter(Duration passed) {
    now = now.add(passed);
    withClock(Clock.fixed(now), reported.refresh);
    return reported.path;
  }

  test('is nothing until a program writes', () {
    const String? expected = null;

    expect(readAfter(Duration.zero), expected);
  });

  test('the first folder counts at once, whatever ends its line', () {
    const expected = '/work/專案';
    write('/work/專案\r\n');

    expect(readAfter(Duration.zero), expected);
  });

  test('a move counts only once it has lasted', () {
    const expected = ['/a', '/a', '/b'];
    write('/a');
    final first = readAfter(Duration.zero);

    write('/b');

    expect([
      first,
      readAfter(Duration.zero),
      readAfter(ReportedFolder.settleTime),
    ], expected);
  });

  test('a brief visit elsewhere never shows', () {
    const expected = (path: '/a', isSettling: false);
    write('/a');
    readAfter(Duration.zero);
    write('/b');
    readAfter(const Duration(seconds: 1));
    write('/a');

    final path = readAfter(const Duration(seconds: 1));

    expect((path: path, isSettling: reported.isSettling), expected);
  });

  test('anything but one full path is ignored', () {
    const expected = [null, null, null, null];

    final read = [
      for (final text in ['', 'lib', '/a\n/b', '/${'x' * 5000}'])
        () {
          write(text);
          return readAfter(ReportedFolder.settleTime);
        }(),
    ];

    expect(read, expected);
  });

  test('two panes never share a file', () {
    const expected = false;

    final isShared = reported.file.path == ReportedFolder.fresh().file.path;

    expect(isShared, expected);
  });

  test('a pane handed over keeps its file, but no other kind of file', () {
    final expected = (own: reported.file.path, isForeignKept: false);

    final own = ReportedFolder.handedOver(reported.file.path);
    final foreign = ReportedFolder.handedOver('/work/notes.txt');

    expect((
      own: own.file.path,
      isForeignKept: foreign.file.path == '/work/notes.txt',
    ), expected);
  });

  group('a session', () {
    late Session session;

    setUp(
      () => session = Session(
        id: 'a',
        executable: '/bin/zsh',
        isWindows: false,
        reportedFolder: reported,
      )..name.value = '/shell',
    );
    tearDown(() => session.dispose());

    test('is where its program says, over where its shell was', () {
      const expected = '/program';
      write('/program');
      readAfter(Duration.zero);

      expect(session.folder, expected);
    });

    test('is back where its shell is once the program has ended', () {
      const expected = (folder: '/shell', isKept: false);
      write('/program');
      readAfter(Duration.zero);

      session.terminal.write('\x1b]133;A\x1b\\');

      expect((
        folder: session.folder,
        isKept: File(reported.file.path).existsSync(),
      ), expected);
    });
  });
}
