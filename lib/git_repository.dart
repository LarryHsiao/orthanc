import 'git_command.dart';
import 'git_report.dart';

/// A repository and the worktrees checked out of it.
class GitRepository {
  const GitRepository({required this.mainPath, required this.trees});

  /// The main worktree's folder, which tells one repository from another.
  final String mainPath;
  final List<GitTree> trees;

  /// The folder's own name, without the `.git` a bare repository ends in.
  String get name {
    final parts = mainPath.split(_separator).where((part) => part.isNotEmpty);
    if (parts.isEmpty) return mainPath;
    return parts.last.replaceFirst(_bareSuffix, '');
  }

  static final _separator = RegExp(r'[\\/]');
  static final _bareSuffix = RegExp(r'\.git$');
}

/// The worktree a folder lies in, and the repository that worktree is of.
class GitPlace {
  const GitPlace({required this.treePath, required this.repository});

  final String treePath;
  final GitRepository repository;
}

/// Finds which worktree [folder] lies in.
Future<GitPlace> gitPlaceOf(String folder, GitRun run) async {
  final top = await run(folder, const ['rev-parse', '--show-toplevel']);
  final list = await run(folder, gitWorktreeArguments);
  final worktrees = parseWorktrees(list);
  return GitPlace(
    treePath: top.trimRight(),
    repository: GitRepository(
      mainPath: worktrees.mainPath,
      trees: worktrees.trees,
    ),
  );
}

Future<GitStatus> gitStatusOf(String treePath, GitRun run) async =>
    parseGitStatus(await run(treePath, gitStatusArguments));

/// Lines added and removed since the last commit, by path. Empty when git
/// will not say, as in a repository with no commit to compare with: the
/// files are still listed, only without their counts.
Future<Map<String, GitLineCount>> gitLineCountsOf(
  String treePath,
  GitRun run,
) async {
  try {
    return parseLineCounts(await run(treePath, gitLineCountArguments));
  } on GitFailure {
    return const {};
  }
}

/// The commits behind [treePath], newest first, with the main branch's among
/// them. Should that have moved on by more than [gitLogLength] commits, they
/// would crowd this worktree's own out: then only its own are read. Empty on
/// a branch with no commit yet, and null when git would not say.
Future<List<GitCommit>?> gitCommitsOf(String treePath, GitRun run) async {
  try {
    final mainRef = parseMainRef(await run(treePath, gitRefArguments));
    final commits = parseGitLog(await run(treePath, gitLogArguments(mainRef)));
    if (mainRef == null || commits.any((commit) => commit.isHead)) {
      return commits;
    }
    return parseGitLog(await run(treePath, gitLogArguments(null)));
  } on GitFailure catch (failure) {
    return failure is GitRefused && failure.isUnborn ? const [] : null;
  }
}
