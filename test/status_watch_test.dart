import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/status_watch.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory;

  setUp(() => directory = Directory.systemTemp.createTempSync('status-test-'));
  tearDown(() => directory.deleteSync(recursive: true));

  void writeServers(Map<String, int> ports) =>
      File(p.join(directory.path, 'servers.json')).writeAsStringSync(
        jsonEncode({
          'servers': [
            for (final MapEntry(:key, :value) in ports.entries)
              {'label': key, 'url': 'http://localhost:$value/'},
          ],
        }),
      );

  test('passes the quote on', () async {
    const expected = 'So it begins.';
    File(p.join(directory.path, 'quote.json')).writeAsStringSync(
      jsonEncode({
        'text': expected,
        'updatedAt': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      }),
    );
    final watch = StatusWatch(directory: directory);

    await watch.start();

    expect(watch.value.quote, expected);
    watch.dispose();
  });

  test('lists only the servers that answer', () async {
    const expected = ['Up'];
    writeServers({'Up': 1, 'Down': 2});
    final watch = StatusWatch(
      directory: directory,
      isUp: (uri) async => uri.port == 1,
    );

    await watch.start();

    expect(watch.value.servers.map((server) => server.label), expected);
    watch.dispose();
  });

  test('reads again after each interval, until disposed', () {
    fakeAsync((async) {
      const expected = ['Late'];
      var asked = 0;
      final watch = StatusWatch(
        directory: directory,
        isUp: (_) async {
          asked++;
          return true;
        },
      )..start();
      async.flushMicrotasks();
      expect(watch.value.servers, isEmpty);

      writeServers({'Late': 1});
      async.elapse(statusInterval);

      expect(watch.value.servers.map((server) => server.label), expected);
      watch.dispose();
      final askedBefore = asked;
      async.elapse(statusInterval * 3);
      expect(asked, askedBefore);
    });
  });

  test('reads again after a reading that failed', () {
    fakeAsync((async) {
      const expected = ['Up'];
      writeServers({'Up': 1});
      var fails = true;
      final watch = StatusWatch(
        directory: directory,
        isUp: (_) async => fails ? throw StateError('probe') : true,
      );
      Object? failure;
      watch.start().catchError((Object error) => failure = error);
      async.flushMicrotasks();
      expect(failure, isStateError);

      fails = false;
      async.elapse(statusInterval);

      expect(watch.value.servers.map((server) => server.label), expected);
      watch.dispose();
    });
  });

  test('may be disposed while a server is still being asked', () async {
    writeServers({'Slow': 1});
    final watch = StatusWatch(
      directory: directory,
      isUp: (_) => Future.delayed(Duration.zero, () => true),
    );

    final reading = watch.start();
    watch.dispose();

    await expectLater(reading, completes);
  });

  test('answers tells a listening port from a closed one', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final uri = Uri.parse('http://127.0.0.1:${server.port}/');

    expect(await answers(uri), isTrue);
    await server.close();
    expect(await answers(uri), isFalse);
  });
}
