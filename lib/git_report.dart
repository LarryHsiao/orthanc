/// What git prints, read into plain values. No I/O: see git_command.dart for
/// the running of it.
library;

/// How a file differs from the last commit, and the letter git marks it by.
enum GitChangeKind {
  modified('M'),
  added('A'),
  deleted('D'),
  renamed('R'),
  conflicted('U'),
  untracked('?');

  const GitChangeKind(this.letter);

  final String letter;
}

/// Lines added to and removed from one file.
typedef GitLineCount = ({int added, int removed});

/// One file that differs from the last commit.
class GitChange {
  const GitChange(this.kind, this.path);

  final GitChangeKind kind;

  /// From the top of the worktree, with forward slashes on every platform.
  final String path;
}

/// Where a worktree stands: how far its branch is from its upstream, and
/// what is changed in it.
class GitStatus {
  const GitStatus({
    required this.ahead,
    required this.behind,
    required this.changes,
  });

  final int ahead;
  final int behind;
  final List<GitChange> changes;
}

/// A checked-out copy of a repository.
class GitTree {
  const GitTree({required this.path, required this.branch, required this.head});

  final String path;

  /// Null when no branch is checked out.
  final String? branch;

  /// The commit checked out.
  final String head;

  /// The branch, or the commit when there is none.
  String get label => branch ?? 'detached at ${shortSha(head)}';
}

const _shortShaLength = 7;

String shortSha(String sha) =>
    sha.length <= _shortShaLength ? sha : sha.substring(0, _shortShaLength);

const _nul = '\x00';
const _branchRef = 'refs/heads/';

/// Arguments whose output [parseGitStatus] reads.
const gitStatusArguments = [
  'status',
  '--porcelain=v2',
  '--branch',
  '--untracked-files=normal',
  '-z',
];

/// How many space-separated fields stand before the path, by entry type.
const _fieldsBeforePath = {'1': 8, '2': 9, 'u': 10};

GitStatus parseGitStatus(String output) {
  var ahead = 0;
  var behind = 0;
  final changes = <GitChange>[];
  final entries = output.split(_nul).iterator;
  while (entries.moveNext()) {
    final entry = entries.current;
    if (_aheadBehind.firstMatch(entry) case final match?) {
      ahead = int.parse(match[1]!);
      behind = int.parse(match[2]!);
    } else if (_change(entry) case final change?) {
      changes.add(change);
      // A rename is followed by the name it had before.
      if (entry.startsWith('2 ')) entries.moveNext();
    }
  }
  return GitStatus(ahead: ahead, behind: behind, changes: changes);
}

final _aheadBehind = RegExp(r'^# branch\.ab \+(\d+) -(\d+)$');

GitChange? _change(String entry) {
  if (entry.startsWith('? ')) {
    return GitChange(GitChangeKind.untracked, entry.substring(2));
  }
  final fields = entry.split(' ');
  final before = _fieldsBeforePath[fields.first];
  if (before == null || fields.length <= before) return null;
  final path = fields.sublist(before).join(' ');
  return GitChange(_kind(fields.first, fields[1]), path);
}

/// [states] is the file's staged and unstaged state, one letter each.
GitChangeKind _kind(String type, String states) {
  if (type == 'u') return GitChangeKind.conflicted;
  if (type == '2') return GitChangeKind.renamed;
  if (states.contains('D')) return GitChangeKind.deleted;
  if (states.contains('A')) return GitChangeKind.added;
  return GitChangeKind.modified;
}

/// Arguments whose output [parseLineCounts] reads: every change since the
/// last commit, staged or not.
const gitLineCountArguments = [
  'diff',
  '--numstat',
  '--no-ext-diff',
  '--no-textconv',
  '--no-relative',
  '--find-renames',
  '-z',
  'HEAD',
  '--',
];

/// Lines added and removed by path. A binary file has none to count and is
/// left out.
Map<String, GitLineCount> parseLineCounts(String output) {
  final counts = <String, GitLineCount>{};
  final entries = output.split(_nul).iterator;
  while (entries.moveNext()) {
    final fields = entries.current.split('\t');
    if (fields.length < 3) continue;
    var path = fields.sublist(2).join('\t');
    if (path.isEmpty) {
      // A rename: the old name follows, then the new one.
      if (!entries.moveNext() || !entries.moveNext()) break;
      path = entries.current;
    }
    final added = int.tryParse(fields[0]);
    final removed = int.tryParse(fields[1]);
    if (added == null || removed == null) continue;
    counts[path] = (added: added, removed: removed);
  }
  return counts;
}

/// Arguments whose output [parseWorktrees] reads.
const gitWorktreeArguments = ['worktree', 'list', '--porcelain'];

/// A repository's worktrees, the main one first. One whose folder is gone is
/// left out; so is a bare repository's own entry, though its path still
/// comes back as `mainPath`.
({String mainPath, List<GitTree> trees}) parseWorktrees(String output) {
  final trees = <GitTree>[];
  var mainPath = '';
  for (final block in output.split(RegExp(r'\r?\n\r?\n'))) {
    final facts = _facts(block);
    final path = facts['worktree'];
    if (path == null) continue;
    if (mainPath.isEmpty) mainPath = path;
    if (facts.containsKey('bare') || facts.containsKey('prunable')) continue;
    trees.add(
      GitTree(
        path: path,
        branch: facts['branch']?.replaceFirst(_branchRef, ''),
        head: facts['HEAD'] ?? '',
      ),
    );
  }
  return (mainPath: mainPath, trees: trees);
}

/// A block of `word rest of line` lines, by word.
Map<String, String> _facts(String block) => {
  for (final line in block.split(RegExp(r'\r?\n')))
    if (line.isNotEmpty)
      line.split(' ').first: line.contains(' ')
          ? line.substring(line.indexOf(' ') + 1)
          : '',
};

/// One commit, as much of it as a row shows.
class GitCommit {
  const GitCommit({
    required this.sha,
    required this.parents,
    required this.isHead,
    required this.names,
    required this.subject,
  });

  final String sha;
  final List<String> parents;

  /// Whether this is the commit checked out.
  final bool isHead;

  /// The branches and tags on it.
  final List<String> names;
  final String subject;
}

/// How many commits are read back, at most.
const gitLogLength = 100;

const _unit = '\x1f';

/// Arguments whose output [parseGitLog] reads: the commits behind the one
/// checked out, and behind [mainRef] when there is one.
List<String> gitLogArguments(String? mainRef) => [
  'log',
  '--date-order',
  '--max-count=$gitLogLength',
  '--no-show-signature',
  '--no-color',
  '-z',
  '--format=%H%x1f%P%x1f%D%x1f%s',
  'HEAD',
  ?mainRef,
  '--',
];

List<GitCommit> parseGitLog(String output) => [
  for (final entry in output.split(_nul))
    if (entry.split(_unit) case [
      final sha,
      final parents,
      final names,
      ...final subject,
    ])
      _commit(sha, parents, names, subject.join(_unit)),
];

const _headArrow = 'HEAD -> ';

/// The remote's own pointer to its main branch, which names nothing new.
final _remoteHead = RegExp(r'^[^/]+/HEAD$');

GitCommit _commit(String sha, String parents, String names, String subject) {
  final all = names.split(', ').where((name) => name.isNotEmpty);
  return GitCommit(
    sha: sha,
    parents: parents.split(' ').where((parent) => parent.isNotEmpty).toList(),
    isHead: all.any((name) => name == 'HEAD' || name.startsWith(_headArrow)),
    names: [
      for (final name in all)
        if (name != 'HEAD' && !_remoteHead.hasMatch(name))
          name.replaceFirst(_headArrow, '').replaceFirst('tag: ', ''),
    ],
    subject: subject,
  );
}

const _originHead = 'refs/remotes/origin/HEAD';
const _originRef = 'refs/remotes/origin/';

/// Arguments whose output [parseMainRef] reads.
const gitRefArguments = [
  'for-each-ref',
  '--format=%(refname)%00%(symref)',
  _originHead,
  'refs/heads',
];

/// Arguments whose output changes when a push or a fetch moves a branch of
/// a remote.
const gitRemoteRefArguments = [
  'for-each-ref',
  '--format=%(objectname) %(refname)',
  'refs/remotes',
];

/// The repository's main branch, or null when none can be told: the one
/// `origin` points to — the local copy if there is one — else `main`, else
/// `master`.
String? parseMainRef(String output) {
  final targets = {
    for (final line in output.split('\n'))
      if (line.trimRight().split(_nul) case [final ref, final target])
        ref: target,
  };
  final origin = targets[_originHead] ?? '';
  final candidates = [
    if (origin.isNotEmpty) origin.replaceFirst(_originRef, _branchRef),
    if (origin.isEmpty) ...['${_branchRef}main', '${_branchRef}master'],
  ];
  final local = candidates.where(targets.containsKey).firstOrNull;
  return local ?? (origin.isEmpty ? null : origin);
}
