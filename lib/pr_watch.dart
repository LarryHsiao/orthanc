import 'dart:async';

import 'package:clock/clock.dart';

import 'gh_command.dart';
import 'git_report.dart';
import 'pr_status.dart';

const prGhMissingMessage = 'GitHub CLI (gh) is not installed';
const prSignedOutMessage = 'gh is not signed in — run gh auth login';
const prNotGitHubMessage = 'Not a GitHub repository';
const prUnreachableMessage = 'GitHub could not be reached';

/// A repository's pull requests change slowly and each question goes over the
/// network, so an answer is only reused this long.
const prCacheLifetime = Duration(seconds: 60);

const _openRequests = [
  'pr',
  'list',
  '--json',
  'number,headRefName,headRefOid,isCrossRepository,url,isDraft,'
      'reviewDecision,statusCheckRollup',
  '--limit',
  '100',
];

/// What was learned about a repository's pull requests.
sealed class PrReport {
  const PrReport();
}

/// The open pull requests of a repository.
class PrFound extends PrReport {
  const PrFound(this.pullRequests);

  final List<PullRequest> pullRequests;

  /// The request opened from the branch [tree] has checked out, or null when
  /// there is none. A fork's branch may bear the same name, so its request
  /// counts only where [tree] stands on the very commit it was opened at.
  PullRequest? forTree(GitTree tree) => pullRequests
      .where((pr) => pr.branch == tree.branch)
      .where((pr) => !pr.isFork || pr.headOid == tree.head)
      .firstOrNull;
}

/// The reason no pull requests could be learned.
class PrUnavailable extends PrReport {
  const PrUnavailable(this.reason);

  final String reason;
}

/// Asks gh for each repository's open pull requests, and reuses what it was
/// told for [prCacheLifetime]. A failure is reused as well, so a gh that is
/// broken is not run again at every look.
class PrWatch {
  PrWatch(GhRun run) : _run = run;

  final GhRun _run;
  final _cache = <String, ({DateTime at, Future<PrReport> report})>{};

  /// The pull requests of the repository [folder] is in. Never throws.
  Future<PrReport> report(String folder) {
    final now = clock.now();
    final cached = _cache[folder];
    if (cached != null && now.difference(cached.at) < prCacheLifetime) {
      return cached.report;
    }
    final report = _load(folder);
    _cache[folder] = (at: now, report: report);
    return report;
  }

  /// Drops what was learned of [folder], so the next look asks gh again.
  void forget(String folder) => _cache.remove(folder);

  Future<PrReport> _load(String folder) async {
    try {
      return PrFound(parsePullRequests(await _run(folder, _openRequests)));
    } on GhMissing {
      return const PrUnavailable(prGhMissingMessage);
    } on GhRefused catch (refused) {
      return PrUnavailable(_reasonFor(refused));
    } on Exception {
      // A format error, or anything else the run threw: gh gave no answer.
      return const PrUnavailable(prUnreachableMessage);
    }
  }

  String _reasonFor(GhRefused refused) {
    if (refused.isSignedOut) return prSignedOutMessage;
    return refused.isNotGitHub ? prNotGitHubMessage : prUnreachableMessage;
  }
}
