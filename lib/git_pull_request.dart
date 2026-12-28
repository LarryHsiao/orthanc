import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'git_report.dart';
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

/// The glyph and colour that say what a reviewer decided, or null while
/// nothing is decided.
(String, Color)? prReviewMark(PrReview review, TerminalTheme theme) =>
    switch (review) {
      PrReview.approved => ('★', theme.green),
      PrReview.changesRequested => ('✎', theme.red),
      PrReview.required || PrReview.none => null,
    };

/// [child] made to open the request at [url] when clicked — left as it is
/// when the address is not one to launch.
class PullRequestLink extends StatelessWidget {
  const PullRequestLink({
    super.key,
    required this.url,
    required this.onOpen,
    required this.child,
  });

  final String url;
  final void Function(Uri url) onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isLaunchableHyperlink(url)) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpen(Uri.parse(url)),
        child: child,
      ),
    );
  }
}

/// The line over a worktree's changes naming its pull request — or, when
/// pull requests could not be learned, why. Nothing for a branch with no
/// request. A click opens the request.
class GitPullRequestLine extends StatelessWidget {
  const GitPullRequestLine({
    super.key,
    required this.report,
    required this.checkout,
    required this.theme,
    required this.onOpen,
  });

  static const _edge = 8.0;
  static const _markWidth = 16.0;

  final PrReport? report;
  final GitTree? checkout;
  final TerminalTheme theme;
  final void Function(Uri url) onOpen;

  GitText get _text => GitText(theme);

  @override
  Widget build(BuildContext context) => switch (report) {
    PrUnavailable(:final reason) => _line(null, reason, _text.dim),
    PrFound() && final found when checkout != null => _request(
      found.forTree(checkout!),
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
    return PullRequestLink(url: pr.url, onOpen: onOpen, child: line);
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
