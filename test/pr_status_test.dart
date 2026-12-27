import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/pr_status.dart';

Map<String, Object?> _pr({
  int number = 7,
  String branch = 'feat/x',
  bool isDraft = false,
  String review = '',
  List<Map<String, Object?>> checks = const [],
}) => {
  'number': number,
  'headRefName': branch,
  'url': 'https://github.com/o/r/pull/$number',
  'isDraft': isDraft,
  'reviewDecision': review,
  'statusCheckRollup': checks,
};

Map<String, Object?> _run(String status, [String conclusion = '']) => {
  '__typename': 'CheckRun',
  'status': status,
  'conclusion': conclusion,
};

Map<String, Object?> _context(String state) => {
  '__typename': 'StatusContext',
  'state': state,
};

List<PullRequest> _parse(List<Map<String, Object?>> prs) =>
    parsePullRequests(jsonEncode(prs));

PullRequest _one(List<Map<String, Object?>> checks) =>
    _parse([_pr(checks: checks)]).single;

void main() {
  group('parsePullRequests', () {
    test('reads the number, branch, address and draft flag', () {
      const expected = (
        number: 12,
        branch: 'fix/y',
        url: 'https://github.com/o/r/pull/12',
        isDraft: true,
      );

      final pr = _parse([
        _pr(number: 12, branch: 'fix/y', isDraft: true),
      ]).single;

      expect((
        number: pr.number,
        branch: pr.branch,
        url: pr.url,
        isDraft: pr.isDraft,
      ), expected);
    });

    test('no pull requests reads as an empty list', () {
      expect(parsePullRequests('[]'), isEmpty);
    });

    test('a reply that is not a list throws, so the cause is not hidden', () {
      expect(() => parsePullRequests('{}'), throwsFormatException);
    });

    test('text that is not JSON throws', () {
      expect(() => parsePullRequests('gh: not found'), throwsFormatException);
    });

    test('an entry missing its number throws a format error, not a cast', () {
      expect(
        () => parsePullRequests('[{"headRefName":"a"}]'),
        throwsFormatException,
      );
    });

    test('reads each review decision', () {
      const expected = [
        PrReview.approved,
        PrReview.changesRequested,
        PrReview.required,
        PrReview.none,
      ];

      final reviews = [
        for (final decision in [
          'APPROVED',
          'CHANGES_REQUESTED',
          'REVIEW_REQUIRED',
          '',
        ])
          _parse([_pr(review: decision)]).single.review,
      ];

      expect(reviews, expected);
    });

    test('a missing review decision reads as none', () {
      final json = jsonEncode([
        {'number': 1, 'headRefName': 'a', 'url': 'u', 'isDraft': false},
      ]);

      expect(parsePullRequests(json).single.review, PrReview.none);
    });
  });

  group('checks', () {
    test('no checks at all read as none, counting nothing', () {
      const expected = (state: PrChecks.none, passed: 0, total: 0);

      final pr = _one([]);

      expect((
        state: pr.checks,
        passed: pr.checksPassed,
        total: pr.checksTotal,
      ), expected);
    });

    test('every check succeeding reads as passing', () {
      const expected = (state: PrChecks.passing, passed: 2, total: 2);

      final pr = _one([_run('COMPLETED', 'SUCCESS'), _context('SUCCESS')]);

      expect((
        state: pr.checks,
        passed: pr.checksPassed,
        total: pr.checksTotal,
      ), expected);
    });

    test('a skipped or neutral check does not hold passing back', () {
      const expected = (state: PrChecks.passing, passed: 3, total: 3);

      final pr = _one([
        _run('COMPLETED', 'SUCCESS'),
        _run('COMPLETED', 'SKIPPED'),
        _run('COMPLETED', 'NEUTRAL'),
      ]);

      expect((
        state: pr.checks,
        passed: pr.checksPassed,
        total: pr.checksTotal,
      ), expected);
    });

    test('a check still running reads as pending', () {
      const expected = (state: PrChecks.pending, passed: 1, total: 2);

      final pr = _one([_run('COMPLETED', 'SUCCESS'), _run('IN_PROGRESS')]);

      expect((
        state: pr.checks,
        passed: pr.checksPassed,
        total: pr.checksTotal,
      ), expected);
    });

    test('a queued check and a pending status both read as pending', () {
      expect(_one([_run('QUEUED')]).checks, PrChecks.pending);
      expect(_one([_context('PENDING')]).checks, PrChecks.pending);
      expect(_one([_context('EXPECTED')]).checks, PrChecks.pending);
    });

    test('each failing conclusion reads as failing', () {
      const expected = PrChecks.failing;

      final states = [
        for (final conclusion in [
          'FAILURE',
          'CANCELLED',
          'TIMED_OUT',
          'ACTION_REQUIRED',
          'STARTUP_FAILURE',
          'STALE',
        ])
          _one([_run('COMPLETED', conclusion)]).checks,
      ];

      expect(states, everyElement(expected));
    });

    test('a failing status context reads as failing', () {
      expect(_one([_context('FAILURE')]).checks, PrChecks.failing);
      expect(_one([_context('ERROR')]).checks, PrChecks.failing);
    });

    test('failing outranks pending when both are present', () {
      const expected = (state: PrChecks.failing, passed: 0, total: 2);

      final pr = _one([_run('IN_PROGRESS'), _run('COMPLETED', 'FAILURE')]);

      expect((
        state: pr.checks,
        passed: pr.checksPassed,
        total: pr.checksTotal,
      ), expected);
    });

    test('a check of a kind not known reads as pending, never as passing', () {
      expect(
        _one([
          {'__typename': 'Mystery'},
        ]).checks,
        PrChecks.pending,
      );
    });
  });

  group('prTooltip', () {
    PullRequest request({
      bool isDraft = false,
      String review = '',
      List<Map<String, Object?>> checks = const [],
    }) => _parse([_pr(isDraft: isDraft, review: review, checks: checks)]).single;

    test('names the request, its checks and its review', () {
      const expected = 'PR #7 · 1/2 checks · approved';

      final text = prTooltip(
        request(
          review: 'APPROVED',
          checks: [_run('COMPLETED', 'SUCCESS'), _run('IN_PROGRESS')],
        ),
      );

      expect(text, expected);
    });

    test('says draft, and that there are no checks', () {
      const expected = 'PR #7 · draft · no checks';

      final text = prTooltip(request(isDraft: true));

      expect(text, expected);
    });

    test('words each review that holds the request back', () {
      const expected = [
        'PR #7 · no checks · changes requested',
        'PR #7 · no checks · review required',
      ];

      final texts = [
        for (final review in ['CHANGES_REQUESTED', 'REVIEW_REQUIRED'])
          prTooltip(request(review: review)),
      ];

      expect(texts, expected);
    });
  });
}
