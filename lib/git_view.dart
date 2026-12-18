import 'git_command.dart';
import 'git_graph.dart';
import 'git_report.dart';
import 'git_repository.dart';

/// What the Git pane draws: one reading of every folder it watches.
class GitView {
  const GitView({
    this.repositories = const [],
    this.statuses = const {},
    this.homes = const {},
    this.strays = const {},
    this.shown = const GitShownNothing(),
    this.isPinLost = false,
  });

  /// The repositories any listed session is in, in the sessions' order.
  final List<GitRepository> repositories;

  /// By worktree path, for each worktree a session is in and the one shown.
  final Map<String, GitStatus> statuses;

  /// The worktree each session is in, by session id.
  final Map<String, String> homes;

  /// The folder of each session that is in no worktree, by session id.
  final Map<String, String> strays;

  /// What the lower half holds.
  final GitShown shown;

  /// Whether a worktree was pinned that is no longer there.
  final bool isPinLost;
}

/// The lower half of the Git pane.
sealed class GitShown {
  const GitShown();
}

/// No session to look at yet.
class GitShownNothing extends GitShown {
  const GitShownNothing();
}

/// The session is somewhere git has nothing to say about, or would not.
class GitShownProblem extends GitShown {
  const GitShownProblem(this.title, this.detail);

  /// The session's shell has not announced a folder.
  static const folderUnknown = GitShownProblem(
    'Folder unknown.',
    'This terminal has not said which folder it is in.',
  );

  factory GitShownProblem.of(GitFailure failure) => switch (failure) {
    GitMissing() => const GitShownProblem(
      'Git not found.',
      'Install git to see branches and changes here.',
    ),
    GitRefused(isOutsideRepository: true) => const GitShownProblem(
      'No git history here.',
      'Nothing to show until this session moves into a repository.',
    ),
    GitRefused(:final message) => GitShownProblem(
      'Git could not read this folder.',
      message,
    ),
  };

  final String title;
  final String detail;
}

/// One worktree, in detail.
class GitShownTree extends GitShown {
  const GitShownTree({
    required this.treePath,
    required this.changes,
    required this.lineCounts,
    required this.graph,
  });

  final String treePath;
  final List<GitChange> changes;
  final Map<String, GitLineCount> lineCounts;

  /// Null when the commits could not be read.
  final List<GitGraphRow>? graph;
}

/// What git said of one folder: an answer, or why there is none.
typedef _Answer<T> = ({T? value, GitFailure? failure});

Future<_Answer<T>> _answerOf<T>(Future<T> question) async {
  try {
    return (value: await question, failure: null);
  } on GitFailure catch (failure) {
    return (value: null, failure: failure);
  }
}

Future<Map<String, _Answer<T>>> _askEach<T>(
  Set<String> folders,
  Future<T> Function(String folder) ask,
) async {
  final answers = await Future.wait([
    for (final folder in folders) _answerOf(ask(folder)),
  ]);
  return Map.fromIterables(folders, answers);
}

/// Reads every one of [folders], which holds each listed session's folder by
/// its id — null where that is not known — and the details of the [pinned]
/// worktree, or with none pinned, of the one [subject] is in.
Future<GitView> readGitView({
  required Map<String, String?> folders,
  required String? subject,
  required String? pinned,
  required GitRun run,
}) async {
  final places = await _askEach({
    ...folders.values.nonNulls,
    ?pinned,
  }, (folder) => gitPlaceOf(folder, run));
  final homes = {
    for (final MapEntry(key: id, value: folder) in folders.entries)
      id: ?places[folder]?.value?.treePath,
  };
  final path = pinned ?? homes[subject];
  final statuses = await _askEach({
    ...homes.values,
    ?path,
  }, (path) => gitStatusOf(path, run));
  return GitView(
    repositories: _repositoriesOf(places.values.map((place) => place.value)),
    statuses: _valuesOf(statuses),
    homes: homes,
    strays: _straysOf(folders, homes),
    shown: path == null
        ? _withoutTree(folders, subject, places[folders[subject]]?.failure)
        : await _shownTree(path, statuses[path]!, run),
    isPinLost: pinned != null && _isLost(pinned, places[pinned]!),
  );
}

Map<String, String> _straysOf(
  Map<String, String?> folders,
  Map<String, String> homes,
) => {
  for (final id in folders.keys)
    if (!homes.containsKey(id)) id: ?folders[id],
};

Map<String, T> _valuesOf<T extends Object>(Map<String, _Answer<T>> answers) => {
  for (final MapEntry(:key, value: answer) in answers.entries)
    key: ?answer.value,
};

/// Whether the worktree at [path] is gone, rather than only unread this time
/// — git may have been too slow to answer.
bool _isLost(String path, _Answer<GitPlace> place) => switch (place) {
  (value: final found?, failure: _) => found.treePath != path,
  (
    value: _,
    failure: GitRefused(:final isOutsideRepository, :final isMissing),
  ) =>
    isOutsideRepository || isMissing,
  _ => false,
};

/// Each repository once, however many of the [places] are in it.
List<GitRepository> _repositoriesOf(Iterable<GitPlace?> places) => {
  for (final place in places.nonNulls)
    place.repository.mainPath: place.repository,
}.values.toList();

GitShown _withoutTree(
  Map<String, String?> folders,
  String? subject,
  GitFailure? failure,
) {
  if (failure != null) return GitShownProblem.of(failure);
  if (folders.containsKey(subject)) return GitShownProblem.folderUnknown;
  return const GitShownNothing();
}

Future<GitShown> _shownTree(
  String path,
  _Answer<GitStatus> status,
  GitRun run,
) async {
  if (status.failure case final failure?) return GitShownProblem.of(failure);
  final (lineCounts, commits) = await (
    gitLineCountsOf(path, run),
    gitCommitsOf(path, run),
  ).wait;
  return GitShownTree(
    treePath: path,
    changes: status.value!.changes,
    lineCounts: lineCounts,
    graph: commits == null ? null : gitGraph(commits),
  );
}
