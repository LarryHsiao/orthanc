import 'dart:io';

import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'git_pull_request.dart';
import 'git_report.dart';
import 'git_repository.dart';
import 'git_text.dart';
import 'git_watch.dart';
import 'home_directory.dart';
import 'pane_bar.dart';
import 'pane_title.dart';
import 'pr_status.dart';
import 'pr_watch.dart';
import 'program_status.dart';
import 'session.dart';
import 'working_ring.dart';

/// [path] with the user's home folder written `~`.
String tildePath(String path, {required String? home}) {
  if (home == null || home.isEmpty) return path;
  final plain = path.replaceAll(r'\', '/');
  final plainHome = home.replaceAll(r'\', '/');
  if (plain == plainHome) return '~';
  if (!plain.startsWith('$plainHome/')) return path;
  return '~${plain.substring(plainHome.length)}';
}

/// The upper half of the Git pane: each repository, the worktrees sessions
/// are in, and under each the sessions there. Worktrees with no session are
/// counted on one line until it is clicked.
class GitTreeList extends StatelessWidget {
  const GitTreeList({
    super.key,
    required this.sessions,
    required this.watch,
    required this.theme,
    required this.onSelect,
    required this.onOpen,
  });

  static const strayHeading = 'Not in a git repository';

  static final _home = homeDirectory(
    isWindows: Platform.isWindows,
    environment: Platform.environment,
  );

  static const _edge = 8.0;
  static const _indent = 12.0;
  static const _selectedMark = 3.0;

  /// How strongly the chosen worktree's row is tinted.
  static const _selectedTint = 0.14;

  final List<Session> sessions;
  final GitWatch watch;
  final TerminalTheme theme;
  final void Function(String sessionId) onSelect;

  /// Asked for when a request's number is clicked: show it in a browser.
  final void Function(Uri url) onOpen;

  GitText get _text => GitText(theme);

  @override
  Widget build(BuildContext context) {
    final strays = watch.view.strays;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.brightBlack)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final repository in watch.view.repositories)
              ..._repository(repository),
            if (strays.isNotEmpty) _heading(strayHeading),
            for (final session in sessions)
              if (strays[session.id] case final folder?)
                _stray(session, folder),
          ],
        ),
      ),
    );
  }

  Widget _heading(String name) => Padding(
    padding: const EdgeInsets.fromLTRB(_edge, 5, _edge, 2),
    child: Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _text.dim.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  Iterable<Widget> _repository(GitRepository repository) sync* {
    final homes = watch.view.homes.values.toSet();
    bool isListed(GitTree tree) =>
        homes.contains(tree.path) || tree.path == watch.treePath;
    final rest = repository.trees.where((tree) => !isListed(tree)).toList();
    final isExpanded = watch.isExpanded(repository);
    final report = watch.prReportFor(repository);
    Widget tree(GitTree each) => _tree(each, report);
    yield _heading(repository.name);
    yield* repository.trees.where(isListed).map(tree);
    if (rest.isNotEmpty) yield _restLine(repository, rest.length, isExpanded);
    if (isExpanded) yield* rest.map(tree);
  }

  Widget _restLine(GitRepository repository, int count, bool isExpanded) {
    final noun = count == 1 ? 'worktree' : 'worktrees';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => watch.toggleExpanded(repository),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _indent + _selectedMark,
          2,
          _edge,
          3,
        ),
        child: Text(
          '${isExpanded ? '▾' : '▸'} $count more $noun',
          style: _text.dim,
        ),
      ),
    );
  }

  Widget _tree(GitTree tree, PrReport? report) {
    final isShown = tree.path == watch.treePath;
    final pr = report is PrFound ? report.forTree(tree) : null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => watch.pin(tree.path),
      child: _row(
        isShown: isShown,
        children: [
          Row(
            children: [
              Expanded(child: _branch(tree.label)),
              const SizedBox(width: _edge),
              if (pr != null) ...[_pullRequest(pr), const SizedBox(width: 6)],
              _counts(watch.view.statuses[tree.path]),
            ],
          ),
          _path(tree.path),
          for (final session in sessions)
            if (watch.view.homes[session.id] == tree.path) _agent(session),
        ],
      ),
    );
  }

  Widget _stray(Session session, String folder) => _row(
    isShown: session.id == watch.followed,
    children: [_path(folder), _agent(session)],
  );

  Widget _row({required bool isShown, required List<Widget> children}) {
    final tint = Color.lerp(theme.background, theme.blue, _selectedTint)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(_indent, 3, _edge, 3),
      decoration: BoxDecoration(
        color: isShown ? tint : null,
        border: Border(
          left: BorderSide(
            width: _selectedMark,
            color: isShown ? theme.blue : Colors.transparent,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _branch(String label) => Tooltip(
    message: label,
    child: Text(
      '⎇ $label',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _text.strong,
    ),
  );

  Widget _path(String path) => GitPathText(
    tildePath(path, home: _home),
    folderStyle: _text.code(theme.brightBlack),
    nameStyle: _text.code(theme.brightBlack),
  );

  /// `#482 ✓ ★`: the request opened from the branch, where its checks stand
  /// and what a reviewer decided. A draft's number is dimmed; no checks and
  /// no decision leave the number alone. A click opens the request, and does
  /// not reach the row under it.
  Widget _pullRequest(PullRequest pr) {
    final (glyph, color) = prMark(pr.checks, theme);
    final number = pr.isDraft ? theme.brightBlack : theme.foreground;
    final review = prReviewMark(pr.review, theme);
    final chip = Tooltip(
      message: prTooltip(pr),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '#${pr.number}', style: _text.code(number)),
            if (glyph != null)
              TextSpan(text: ' $glyph', style: _text.code(color)),
            if (review != null)
              TextSpan(text: ' ${review.$1}', style: _text.code(review.$2)),
          ],
        ),
      ),
    );
    return PullRequestLink(url: pr.url, onOpen: onOpen, child: chip);
  }

  /// `↑1 ↓2 ●3`: commits ahead and behind, and files changed. Nothing at all
  /// for a worktree whose status was not read.
  Widget _counts(GitStatus? status) {
    if (status == null) return const SizedBox.shrink();
    final changed = status.changes.length;
    return Text.rich(
      TextSpan(
        children: [
          if (status.ahead > 0) _count('↑${status.ahead} ', theme.green),
          if (status.behind > 0) _count('↓${status.behind} ', theme.red),
          changed > 0
              ? _count('●$changed', theme.yellow)
              : _count('✓', theme.brightBlack),
        ],
      ),
      semanticsLabel:
          '${status.ahead} ahead, ${status.behind} behind, $changed changed',
    );
  }

  TextSpan _count(String text, Color color) =>
      TextSpan(text: text, style: _text.code(color));

  Widget _agent(Session session) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onDoubleTap: () => onSelect(session.id),
    child: Padding(
      padding: const EdgeInsets.only(left: _indent, top: 1),
      child: Row(
        children: [
          _mark(session.programStatus.value?.state),
          Expanded(child: _agentName(session)),
        ],
      ),
    ),
  );

  Widget _agentName(Session session) => ValueListenableBuilder(
    valueListenable: session.activity,
    builder: (context, activity, _) {
      final name = agentName(
        manualName: session.manualName.value,
        activity: activity,
        executable: session.executable,
      );
      return Tooltip(
        message: name,
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: session.id == watch.followed ? _text.strong : _text.plain,
        ),
      );
    },
  );

  /// The same marks [PaneBar] shows, in a column of their own.
  Widget _mark(ProgramState? state) => SizedBox(
    width: WorkingRing.size + 6,
    child: switch (state) {
      null => null,
      ProgramState.working => Align(
        alignment: Alignment.centerLeft,
        child: WorkingRing(color: theme.foreground, semanticsLabel: state.name),
      ),
      _ => Text(
        statusMark(state),
        semanticsLabel: state.name,
        style: PaneBar.emojiStyle.copyWith(
          fontSize: 10,
          color: theme.foreground,
        ),
      ),
    },
  );
}
