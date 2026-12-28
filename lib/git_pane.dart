import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'git_detail.dart';
import 'git_follow.dart';
import 'git_tree_list.dart';
import 'git_view.dart';
import 'git_watch.dart';
import 'layout_node.dart';
import 'session.dart';
import 'tool_pane.dart';

/// How much of the window a newly docked Git pane takes.
const gitPaneShare = 0.3;

/// What the window hands its Git pane: its focus, what it watches, where it
/// lies, and how to move or close it.
class GitPaneControls {
  const GitPaneControls({
    required this.focusNode,
    required this.watch,
    required this.edge,
    required this.onMove,
    required this.onClose,
  });

  /// The pane's keyboard focus, held by the window rather than by any
  /// session — see [gitPaneId].
  final FocusNode focusNode;

  final GitWatch watch;

  /// The window edge the pane lies docked along, or null where it was moved
  /// in among the other panes.
  final DockEdge? edge;

  final void Function(DockEdge edge) onMove;
  final VoidCallback onClose;
}

/// A standalone pane showing the git worktrees the window's agents are in:
/// a list to choose from over the changes and commits of the one chosen. It
/// only reads — nothing here stages, commits or checks out.
class GitPaneView extends StatelessWidget {
  const GitPaneView({
    super.key,
    required this.sessions,
    required this.controls,
    required this.slot,
    required this.onSelect,
    this.onOpen = _launch,
  });

  static const title = '⎇ Git ▾';
  static const close = 'Close Git Pane';

  final ValueListenable<List<Session>> sessions;
  final GitPaneControls controls;
  final ToolPaneSlot slot;

  /// Asked for when a listed session is double-clicked: focus its pane.
  final void Function(String sessionId) onSelect;

  /// Asked for when a pull request's line or number is clicked: show it in a
  /// browser.
  final void Function(Uri url) onOpen;

  static void _launch(Uri url) => launchUrl(url);

  @override
  Widget build(BuildContext context) {
    return ToolPane(
      slot: slot,
      title: title,
      focusesFromBody: false,
      trailing: (style) => ListenableBuilder(
        listenable: controls.watch,
        builder: (context, _) => _FollowButton(controls.watch, style),
      ),
      menuItems: () => [
        for (final edge in DockEdge.values)
          if (controls.edge != edge)
            toolMenuItem(moveLabel(edge), () => controls.onMove(edge)),
        toolMenuItem(close, controls.onClose),
      ],
      body: (context) => _Watching(
        watch: controls.watch,
        child: ListenableBuilder(
          listenable: controls.watch,
          builder: (context, _) => _ScaledToFit(child: _body()),
        ),
      ),
    );
  }

  Widget _body() {
    final view = controls.watch.view;
    final isEmpty = view.homes.isEmpty && view.strays.isEmpty;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          if (!isEmpty || view.repositories.isNotEmpty)
            ConstrainedBox(
              // Never more than half, so the changes are always in sight.
              constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
              child: GitTreeList(
                sessions: sessions.value,
                watch: controls.watch,
                theme: slot.theme,
                onSelect: onSelect,
                onOpen: onOpen,
              ),
            ),
          Expanded(
            child: GitDetail(
              shown: _shown(view),
              theme: slot.theme,
              prReport: controls.watch.shownPrReport,
              checkout: controls.watch.shownCheckout,
              onOpen: onOpen,
            ),
          ),
        ],
      ),
    );
  }

  /// What was last read, unless another worktree has been chosen since: its
  /// own reading is on the way, and the old one would pass for it.
  GitShown? _shown(GitView view) => switch (view.shown) {
    GitShownTree(:final treePath) when treePath != controls.watch.treePath =>
      null,
    final shown => shown,
  };
}

/// Lays [child] out no narrower than [_leastWidth], drawn smaller where there
/// is less room: a figure may shrink, but never lose a digit.
class _ScaledToFit extends StatelessWidget {
  const _ScaledToFit({required this.child});

  static const _leastWidth = 200.0;

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math.max(constraints.maxWidth, _leastWidth);
      final scale = constraints.maxWidth / width;
      if (scale <= 0) return const SizedBox.shrink();
      return FittedBox(
        child: SizedBox(
          width: width,
          height: constraints.maxHeight / scale,
          child: child,
        ),
      );
    },
  );
}

/// Says which worktree the pane stays on, and changes that when clicked.
class _FollowButton extends StatelessWidget {
  const _FollowButton(this.watch, this.style);

  static const _pinnedLabel = '◆ Pinned';

  final GitWatch watch;
  final TextStyle style;

  String get _label => switch (watch.follow) {
    _ when watch.isPinned => _pinnedLabel,
    GitFollow.focus => '◎ ${watch.follow.label}',
    GitFollow.work => '▶ ${watch.follow.label}',
  };

  String get _hint => switch (watch.follow) {
    _ when watch.isPinned =>
      'Stays on this worktree. Click to go back to ${watch.follow.label}.',
    GitFollow.focus =>
      'Shows the focused terminal. Click to show the agent at work instead.',
    GitFollow.work =>
      'Shows the agent at work. Click to show the focused terminal instead.',
  };

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Tooltip(
        message: _hint,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: watch.toggleFollow,
          child: Text(
            _label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ),
    );
  }
}

/// Keeps [watch] reading for as long as [child] can be seen: not while the
/// pane is closed or collapsed, nor while the app is hidden.
class _Watching extends StatefulWidget {
  const _Watching({required this.watch, required this.child});

  final GitWatch watch;
  final Widget child;

  @override
  State<_Watching> createState() => _WatchingState();
}

class _WatchingState extends State<_Watching> {
  late final AppLifecycleListener _lifecycle;
  var _isWatching = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _begin, onHide: _end);
    final state = WidgetsBinding.instance.lifecycleState;
    final isHidden =
        state == AppLifecycleState.hidden || state == AppLifecycleState.paused;
    if (!isHidden) _begin();
  }

  void _begin() {
    if (_isWatching) return;
    _isWatching = true;
    widget.watch.watch();
  }

  void _end() {
    if (!_isWatching) return;
    _isWatching = false;
    widget.watch.unwatch();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _end();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
