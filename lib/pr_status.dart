/// What `gh pr list --json` prints, read into plain values. No I/O.
library;

import 'dart:convert';

/// How a pull request's checks stand, as one word.
enum PrChecks { passing, pending, failing, none }

/// Where a pull request stands with its reviewers.
enum PrReview { approved, changesRequested, required, none }

/// The conclusions of a finished check run that count against the request.
const _failingConclusions = {
  'FAILURE',
  'CANCELLED',
  'TIMED_OUT',
  'ACTION_REQUIRED',
  'STARTUP_FAILURE',
  'STALE',
};

/// The conclusions of a finished check run that do not hold it back.
const _passingConclusions = {'SUCCESS', 'NEUTRAL', 'SKIPPED'};

const _failingStates = {'FAILURE', 'ERROR'};

/// One open pull request and the state of its checks.
class PullRequest {
  const PullRequest({
    required this.number,
    required this.branch,
    required this.headOid,
    required this.isFork,
    required this.url,
    required this.isDraft,
    required this.review,
    required this.checks,
    required this.checksPassed,
    required this.checksTotal,
  });

  final int number;

  /// The branch the request is opened from.
  final String branch;

  /// The commit at the tip of that branch.
  final String headOid;

  /// Whether the branch lies in another repository than the one asked about.
  final bool isFork;
  final String url;
  final bool isDraft;
  final PrReview review;
  final PrChecks checks;
  final int checksPassed;
  final int checksTotal;
}

/// The pull requests in [json], the text of `gh pr list --json number,
/// headRefName,headRefOid,isCrossRepository,url,isDraft,reviewDecision,
/// statusCheckRollup`. Throws a [FormatException] when it is not that.
List<PullRequest> parsePullRequests(String json) {
  final decoded = jsonDecode(json);
  if (decoded is! List) throw const FormatException('not a list');
  try {
    return [for (final entry in decoded) _pullRequest(entry as Map)];
  } on TypeError {
    throw const FormatException('a pull request is not shaped as expected');
  }
}

PullRequest _pullRequest(Map entry) {
  final rollup = (entry['statusCheckRollup'] as List?) ?? const [];
  final outcomes = [for (final check in rollup) _outcome(check as Map)];
  return PullRequest(
    number: entry['number'] as int,
    branch: entry['headRefName'] as String,
    headOid: entry['headRefOid'] as String? ?? '',
    isFork: entry['isCrossRepository'] as bool? ?? false,
    url: entry['url'] as String,
    isDraft: entry['isDraft'] as bool? ?? false,
    review: _review(entry['reviewDecision'] as String?),
    checks: _combined(outcomes),
    checksPassed: outcomes.where((o) => o == PrChecks.passing).length,
    checksTotal: outcomes.length,
  );
}

PrReview _review(String? decision) => switch (decision) {
  'APPROVED' => PrReview.approved,
  'CHANGES_REQUESTED' => PrReview.changesRequested,
  'REVIEW_REQUIRED' => PrReview.required,
  _ => PrReview.none,
};

/// One check's own standing. A check of a kind not known is pending: it must
/// never be counted as passing.
PrChecks _outcome(Map check) {
  if (check['__typename'] == 'StatusContext') {
    final state = check['state'];
    if (state == 'SUCCESS') return PrChecks.passing;
    return _failingStates.contains(state) ? PrChecks.failing : PrChecks.pending;
  }
  if (check['__typename'] != 'CheckRun') return PrChecks.pending;
  if (check['status'] != 'COMPLETED') return PrChecks.pending;
  final conclusion = check['conclusion'];
  if (_passingConclusions.contains(conclusion)) return PrChecks.passing;
  return _failingConclusions.contains(conclusion)
      ? PrChecks.failing
      : PrChecks.pending;
}

/// All checks as one: failing outranks pending, which outranks passing.
PrChecks _combined(List<PrChecks> outcomes) {
  if (outcomes.isEmpty) return PrChecks.none;
  if (outcomes.contains(PrChecks.failing)) return PrChecks.failing;
  if (outcomes.contains(PrChecks.pending)) return PrChecks.pending;
  return PrChecks.passing;
}

/// What a pull request's chip says when rested on: `PR #482 · 5/6 checks ·
/// approved`.
String prTooltip(PullRequest pr) {
  final checks = pr.checksTotal == 0
      ? 'no checks'
      : '${pr.checksPassed}/${pr.checksTotal} checks';
  final review = switch (pr.review) {
    PrReview.approved => 'approved',
    PrReview.changesRequested => 'changes requested',
    PrReview.required => 'review required',
    PrReview.none => null,
  };
  return [
    'PR #${pr.number}',
    if (pr.isDraft) 'draft',
    checks,
    ?review,
  ].join(' · ');
}
