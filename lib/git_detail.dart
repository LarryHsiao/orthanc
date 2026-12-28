import 'dart:math';

import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'git_commits.dart';
import 'git_pull_request.dart';
import 'git_report.dart';
import 'git_text.dart';
import 'git_view.dart';
import 'pr_watch.dart';

/// [value] with a comma between each three digits, as in `12,480`.
String groupedDigits(int value) =>
    '$value'.replaceAll(RegExp(r'\B(?=(\d{3})+$)'), ',');

/// The lower half of the Git pane: what is changed in the worktree shown and
/// the commits behind it, or why there is nothing to show. [shown] is null
/// while that is still being read.
class GitDetail extends StatelessWidget {
  const GitDetail({
    super.key,
    required this.shown,
    required this.theme,
    required this.onOpen,
    this.prReport,
    this.checkout,
  });

  final GitShown? shown;
  final TerminalTheme theme;

  /// What is known of the shown worktree's repository's pull requests, and
  /// what it has checked out.
  final PrReport? prReport;
  final GitTree? checkout;

  /// Asked for when a pull request's line is clicked.
  final void Function(Uri url) onOpen;

  @override
  Widget build(BuildContext context) => switch (shown) {
    null => const SizedBox.shrink(),
    GitShownNothing() => _message(
      'No session linked yet.',
      'A pane links in once its program reports a status — Claude Code does '
          'on start.',
    ),
    GitShownProblem(:final title, :final detail) => _message(title, detail),
    final GitShownTree tree => GitTreeDetail(
      // Another worktree starts from its own top, folded.
      key: ValueKey(tree.treePath),
      tree: tree,
      theme: theme,
      prReport: prReport,
      checkout: checkout,
      onOpen: onOpen,
    ),
  };

  Widget _message(String title, String detail) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Text.rich(
        TextSpan(
          text: '$title\n',
          style: GitText(theme).plain,
          children: [TextSpan(text: detail, style: GitText(theme).dim)],
        ),
        textAlign: TextAlign.center,
      ),
    ),
  );
}

/// One worktree's changes, over its commits.
class GitTreeDetail extends StatefulWidget {
  const GitTreeDetail({
    super.key,
    required this.tree,
    required this.theme,
    required this.onOpen,
    this.prReport,
    this.checkout,
  });

  static const cleanMessage = 'Working tree clean';
  static const noCommitMessage = 'No commits yet';
  static const unreadMessage = 'Commits could not be read';

  /// How many changes are listed before the rest fold into one line, so that
  /// a large change does not push the commits out of sight.
  static const mostChanges = 10;

  final GitShownTree tree;
  final TerminalTheme theme;
  final PrReport? prReport;
  final GitTree? checkout;
  final void Function(Uri url) onOpen;

  @override
  State<GitTreeDetail> createState() => _GitTreeDetailState();
}

class _GitTreeDetailState extends State<GitTreeDetail> {
  static const _edge = 8.0;
  static const _changeHeight = 18.0;
  static const _letterWidth = 16.0;

  var _isUnfolded = false;

  GitShownTree get tree => widget.tree;
  TerminalTheme get theme => widget.theme;
  GitText get _text => GitText(theme);

  @override
  Widget build(BuildContext context) => CustomScrollView(
    primary: false,
    slivers: [
      SliverToBoxAdapter(
        child: GitPullRequestLine(
          report: widget.prReport,
          checkout: widget.checkout,
          theme: theme,
          onOpen: widget.onOpen,
        ),
      ),
      SliverToBoxAdapter(child: _changesHeading(tree)),
      ..._changes(),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(_edge, 8, _edge, 2),
          child: Text('Commits', style: _text.strong),
        ),
      ),
      switch (tree.graph) {
        null => _note(GitTreeDetail.unreadMessage),
        [] => _note(GitTreeDetail.noCommitMessage),
        final rows => GitCommitList(rows: rows, theme: theme),
      },
    ],
  );

  Widget _note(String message) =>
      SliverToBoxAdapter(child: _line(Text(message, style: _text.dim)));

  List<Widget> _changes() {
    final total = tree.changes.length;
    final rest = total - GitTreeDetail.mostChanges;
    return [
      if (total == 0) _note(GitTreeDetail.cleanMessage),
      SliverFixedExtentList.builder(
        itemExtent: _changeHeight,
        itemCount: _isUnfolded ? total : min(total, GitTreeDetail.mostChanges),
        itemBuilder: (context, index) {
          final change = tree.changes[index];
          return _change(change, tree.lineCounts[change.path]);
        },
      ),
      if (rest > 0) SliverToBoxAdapter(child: _foldLine(rest)),
    ];
  }

  Widget _foldLine(int rest) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => _isUnfolded = !_isUnfolded),
    child: _line(
      Text(
        _isUnfolded
            ? '▾ Show fewer'
            : '▸ ${groupedDigits(rest)} more ${rest == 1 ? 'file' : 'files'}',
        style: _text.dim,
      ),
    ),
  );

  Widget _line(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _edge),
    child: child,
  );

  Widget _changesHeading(GitShownTree tree) {
    final counts = tree.lineCounts.values;
    final files = tree.changes.length;
    final added = counts.fold(0, (sum, count) => sum + count.added);
    final removed = counts.fold(0, (sum, count) => sum + count.removed);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_edge, 6, _edge, 2),
      child: Row(
        children: [
          Expanded(child: Text('Changes', style: _text.strong)),
          if (files > 0)
            Text(
              '${groupedDigits(files)} ${files == 1 ? 'file' : 'files'} ',
              style: _text.code(theme.brightBlack),
            ),
          if (files > 0) _lineCount((added: added, removed: removed)),
        ],
      ),
    );
  }

  Widget _change(GitChange change, GitLineCount? count) => _line(
    Row(
      children: [
        SizedBox(width: _letterWidth, child: _letter(change.kind)),
        Expanded(
          child: GitPathText(
            change.path,
            folderStyle: _text.dim,
            nameStyle: _text.plain,
          ),
        ),
        const SizedBox(width: _edge),
        if (change.kind == GitChangeKind.untracked)
          Text('new', style: _text.code(theme.brightBlack))
        else if (count != null)
          _lineCount(count),
      ],
    ),
  );

  Widget _letter(GitChangeKind kind) => Text(
    kind.letter,
    semanticsLabel: kind.name,
    style: _text.code(_colorOf(kind)),
  );

  Widget _lineCount(GitLineCount count) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '+${groupedDigits(count.added)} ',
          style: _text.code(theme.green),
        ),
        TextSpan(
          text: '−${groupedDigits(count.removed)}',
          style: _text.code(theme.red),
        ),
      ],
    ),
  );

  Color _colorOf(GitChangeKind kind) => switch (kind) {
    GitChangeKind.modified || GitChangeKind.renamed => theme.yellow,
    GitChangeKind.added || GitChangeKind.untracked => theme.green,
    GitChangeKind.deleted || GitChangeKind.conflicted => theme.red,
  };
}
