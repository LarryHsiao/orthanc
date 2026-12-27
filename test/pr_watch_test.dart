import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/gh_command.dart';
import 'package:orthanc/pr_watch.dart';

final _json = jsonEncode([
  {
    'number': 7,
    'headRefName': 'feat/x',
    'url': 'https://github.com/o/r/pull/7',
    'isDraft': false,
    'reviewDecision': 'APPROVED',
    'statusCheckRollup': <Object>[],
  },
]);

/// A [GhRun] that answers [answer] and remembers what it was asked.
class _FakeGh {
  _FakeGh(this.answer);

  Future<String> Function() answer;
  final asked = <(String, List<String>)>[];

  Future<String> call(String folder, List<String> arguments) {
    asked.add((folder, arguments));
    return answer();
  }
}

PrUnavailable _unavailable(PrReport report) => report as PrUnavailable;

void main() {
  final start = DateTime(2026, 12, 28, 9);

  Future<PrReport> at(PrWatch watch, DateTime when, String folder) =>
      withClock(Clock.fixed(when), () => watch.report(folder));

  group('report', () {
    test('asks gh for the open pull requests in the folder', () async {
      const expected = (
        'C:/repo',
        [
          'pr',
          'list',
          '--json',
          'number,headRefName,url,isDraft,reviewDecision,statusCheckRollup',
          '--limit',
          '100',
        ],
      );
      final gh = _FakeGh(() async => _json);

      await at(PrWatch(gh.call), start, 'C:/repo');

      expect(gh.asked.single, expected);
    });

    test('reads what gh printed into pull requests', () async {
      const expected = [7];
      final gh = _FakeGh(() async => _json);

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect([for (final pr in (report as PrFound).pullRequests) pr.number], expected);
    });

    test('finds the request opened from a branch', () async {
      final gh = _FakeGh(() async => _json);

      final report = await at(PrWatch(gh.call), start, 'C:/repo') as PrFound;

      expect(report.forBranch('feat/x')?.number, 7);
    });

    test('a branch with no request finds none', () async {
      final gh = _FakeGh(() async => _json);

      final report = await at(PrWatch(gh.call), start, 'C:/repo') as PrFound;

      expect(report.forBranch('other'), isNull);
    });

    test('a repository with no open requests is found, and empty', () async {
      final gh = _FakeGh(() async => '[]');

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect((report as PrFound).pullRequests, isEmpty);
    });
  });

  group('reuse', () {
    test('a second question within a minute is not put to gh', () async {
      const expected = 1;
      final gh = _FakeGh(() async => _json);
      final watch = PrWatch(gh.call);

      await at(watch, start, 'C:/repo');
      await at(watch, start.add(const Duration(seconds: 59)), 'C:/repo');

      expect(gh.asked.length, expected);
    });

    test('after a minute gh is asked again', () async {
      const expected = 2;
      final gh = _FakeGh(() async => _json);
      final watch = PrWatch(gh.call);

      await at(watch, start, 'C:/repo');
      await at(watch, start.add(const Duration(seconds: 60)), 'C:/repo');

      expect(gh.asked.length, expected);
    });

    test('two questions at once share one run of gh', () async {
      const expected = 1;
      final gh = _FakeGh(() async => _json);
      final watch = PrWatch(gh.call);

      await Future.wait([
        at(watch, start, 'C:/repo'),
        at(watch, start, 'C:/repo'),
      ]);

      expect(gh.asked.length, expected);
    });

    test('each folder is asked about on its own', () async {
      const expected = 2;
      final gh = _FakeGh(() async => _json);
      final watch = PrWatch(gh.call);

      await at(watch, start, 'C:/one');
      await at(watch, start, 'C:/two');

      expect(gh.asked.length, expected);
    });

    test('a failure is reused too, so a broken gh is not hammered', () async {
      const expected = 1;
      final gh = _FakeGh(() async => throw const GhMissing());
      final watch = PrWatch(gh.call);

      await at(watch, start, 'C:/repo');
      await at(watch, start.add(const Duration(seconds: 30)), 'C:/repo');

      expect(gh.asked.length, expected);
    });
  });

  group('when gh gives no answer', () {
    test('no gh on the machine says so', () async {
      final gh = _FakeGh(() async => throw const GhMissing());

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect(_unavailable(report).reason, prGhMissingMessage);
    });

    test('signed out says so', () async {
      final gh = _FakeGh(
        () async => throw const GhRefused('please run:  gh auth login'),
      );

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect(_unavailable(report).reason, prSignedOutMessage);
    });

    test('a folder that is not on GitHub says so', () async {
      final gh = _FakeGh(
        () async => throw const GhRefused('no git remotes found'),
      );

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect(_unavailable(report).reason, prNotGitHubMessage);
    });

    test('any other refusal says GitHub could not be reached', () async {
      final gh = _FakeGh(() async => throw const GhRefused('HTTP 502'));

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect(_unavailable(report).reason, prUnreachableMessage);
    });

    test('an error of any other kind says the same, and does not escape', () async {
      final gh = _FakeGh(() async => throw const FileSystemException('gone'));

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect(_unavailable(report).reason, prUnreachableMessage);
    });

    test('text gh printed that is not JSON says the same', () async {
      final gh = _FakeGh(() async => 'surprise');

      final report = await at(PrWatch(gh.call), start, 'C:/repo');

      expect(_unavailable(report).reason, prUnreachableMessage);
    });
  });
}
