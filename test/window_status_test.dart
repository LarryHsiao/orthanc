import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/window_status.dart';
import 'package:path/path.dart' as p;

void main() {
  final now = DateTime(2026, 12, 23, 12);
  late Directory directory;

  setUp(() => directory = Directory.systemTemp.createTempSync('status-test-'));
  tearDown(() => directory.deleteSync(recursive: true));

  int secondsBefore(Duration age) =>
      now.subtract(age).millisecondsSinceEpoch ~/ 1000;

  void write(String name, Object? json) =>
      File(p.join(directory.path, name)).writeAsStringSync(jsonEncode(json));

  WindowStatus read() => readWindowStatus(directory, now: now);

  Map<String, Object?> quota({
    String account = 'personal',
    Duration age = Duration.zero,
    Object? used = 18,
  }) => {
    'account': account,
    'mark': '🏠',
    'updatedAt': secondsBefore(age),
    'fiveHour': {
      'usedPercent': used,
      'resetsAt': secondsBefore(const Duration(hours: -2)),
    },
  };

  test('is empty when the directory is not there', () {
    final missing = Directory(p.join(directory.path, 'missing'));

    final report = readWindowStatus(missing, now: now);

    expect(report.servers, isEmpty);
    expect(report.quotas, isEmpty);
    expect(report.weather, isNull);
    expect(report.quote, isNull);
  });

  test('reads what is left of a quota, and when it resets', () {
    const expectedRemaining = 82;
    final expectedReset = now.add(const Duration(hours: 2));
    write('quota-a.json', quota());

    final result = read().quotas.single;

    expect(result.fiveHour!.remainingPercent, expectedRemaining);
    expect(result.fiveHour!.resetsAt, expectedReset);
    expect(result.sevenDay, isNull);
  });

  test('keeps the accounts apart, in the order of their names', () {
    const expected = ['acme', 'personal'];
    write('quota-1.json', quota());
    write('quota-2.json', quota(account: 'acme'));

    final result = read().quotas.map((quota) => quota.account);

    expect(result, expected);
  });

  test('holds a percentage within 0 and 100', () {
    const expected = 0;
    write('quota-a.json', quota(used: 130.4));

    expect(read().quotas.single.fiveHour!.remainingPercent, expected);
  });

  test('takes a quota as stale only after quotaFreshFor', () {
    write('quota-a.json', quota(age: quotaFreshFor));
    write(
      'quota-b.json',
      quota(account: 'z', age: quotaFreshFor + const Duration(seconds: 1)),
    );
    const expected = [false, true];

    final result = read().quotas.map((quota) => quota.isStale(now));

    expect(result, expected);
  });

  test('drops a quota whose windows have all started over', () {
    write(
      'quota-a.json',
      quota(age: quotaKeptFor + const Duration(seconds: 1)),
    );

    expect(read().quotas, isEmpty);
  });

  test('drops a quota with no window, or a time in milliseconds', () {
    write('quota-a.json', quota(used: 'many'));
    write('quota-b.json', {
      ...quota(),
      'updatedAt': now.millisecondsSinceEpoch,
    });

    expect(read().quotas, isEmpty);
  });

  test('drops a file that is not JSON, and one that is no object', () {
    File(p.join(directory.path, 'quota-a.json')).writeAsStringSync('{"acc');
    write('servers.json', ['x']);
    write('weather.json', 'sunny');

    final report = read();

    expect(report.quotas, isEmpty);
    expect(report.servers, isEmpty);
    expect(report.weather, isNull);
  });

  test('lists only web servers on this machine', () {
    const expected = ['Board', 'Six'];
    write('servers.json', {
      'servers': [
        {'label': 'Board', 'url': 'http://localhost:10000/'},
        {'label': 'Six', 'url': 'http://[::1]:10001/'},
        {'label': 'Elsewhere', 'url': 'http://example.com/'},
        {'label': 'File', 'url': 'file://localhost/etc/hosts'},
        {'label': ' ', 'url': 'http://localhost:1/'},
        {'label': 'No such port', 'url': 'http://localhost:99999/'},
        {'label': 'No address'},
        7,
      ],
    });

    final result = read().servers.map((server) => server.label);

    expect(result, expected);
  });

  test('reads the weather until it is too old', () {
    const expected = '☁️ 20°C';
    write('weather.json', {
      'text': '$expected ',
      'updatedAt': secondsBefore(weatherKeptFor),
    });
    expect(read().weather, expected);

    write('weather.json', {
      'text': expected,
      'updatedAt': secondsBefore(weatherKeptFor + const Duration(seconds: 1)),
    });
    expect(read().weather, isNull);
  });

  test('reads the quote until it is too old', () {
    const expected = 'So it begins.';
    write('quote.json', {
      'text': '$expected ',
      'updatedAt': secondsBefore(quoteKeptFor),
    });
    expect(read().quote, expected);

    write('quote.json', {
      'text': expected,
      'updatedAt': secondsBefore(quoteKeptFor + const Duration(seconds: 1)),
    });
    expect(read().quote, isNull);
  });

  test('drops a blank quote, and one with no time', () {
    write('quote.json', {
      'text': '  ',
      'updatedAt': secondsBefore(Duration.zero),
    });
    expect(read().quote, isNull);

    write('quote.json', {'text': 'So it begins.'});
    expect(read().quote, isNull);
  });
}
