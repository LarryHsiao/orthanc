import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'git_text.dart';
import 'hyperlink.dart';
import 'pr_status.dart';
import 'pr_watch.dart';

/// The glyph and colour that say where a request's checks stand; no glyph
/// when it has none.
(String?, Color) prMark(PrChecks checks, TerminalTheme theme) =>
    switch (checks) {
      PrChecks.passing => ('✓', theme.green),
      PrChecks.pending => ('…', theme.yellow),
      PrChecks.failing => ('✕', theme.red),
      PrChecks.none => (null, theme.foreground),
    };

/// The line over a worktree's changes naming its pull request — or, when
/// pull requests could not be learned, why. Nothing for a branch with no
/// request. A click opens the request.
class GitPullRequestLine extends StatelessWidget {
  const GitPullRequestLine({
    super.key,
    required this.report,
    required this.branch,
    required this.theme,
    required this.onOpen,
  });

  static const _edge = 8.0;
  static const _markWidth = 16.0;

  final PrReport? report;
  final String? branch;
  final TerminalTheme theme;
  final void Function(Uri url) onOpen;

  GitText get _text => GitText(theme);

  @override
  Widget build(BuildContext context) => switch (report) {
    PrUnavailable(:final reason) => _line(null, reason, _text.dim),
    PrFound() && final found when branch != null => _request(
      found.forBranch(branch!),
    ),
    _ => const SizedBox.shrink(),
  };

  Widget _request(PullRequest? pr) {
    if (pr == null) return const SizedBox.shrink();
    final (glyph, color) = prMark(pr.checks, theme);
    final line = _line(
      glyph == null ? null : Text(glyph, style: _text.code(color)),
      prTooltip(pr),
      _text.plain,
    );
    if (!isLaunchableHyperlink(pr.url)) return line;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpen(Uri.parse(pr.url)),
        child: line,
      ),
    );
  }

  Widget _line(Widget? mark, String message, TextStyle style) => Padding(
    padding: const EdgeInsets.fromLTRB(_edge, 6, _edge, 0),
    child: Row(
      children: [
        SizedBox(width: _markWidth, child: mark),
        Expanded(
          child: Tooltip(
            message: message,
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ),
      ],
    ),
  );
}
