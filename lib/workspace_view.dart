import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:path/path.dart' as p;

import 'font_zoom.dart';
import 'gh_command.dart';
import 'git_pane.dart';
import 'git_watch.dart';
import 'handoff_endpoint.dart';
import 'handoff_offer.dart';
import 'layout_node.dart';
import 'link_cat_coat.dart';
import 'link_pane.dart';
import 'link_theme.dart';
import 'jira_link.dart';
import 'jira_tickets.dart';
import 'jira_tokens.dart';
import 'link_preview_fetch.dart';
import 'link_preview_source.dart';
import 'new_instance.dart';
import 'pr_watch.dart';
import 'reported_folder.dart';
import 'session.dart';
import 'session_clipboard.dart';
import 'session_drop.dart';
import 'sessions.dart';
import 'settings.dart';
import 'settings_validation.dart';
import 'split_shortcuts.dart';
import 'split_view.dart';
import 'terminal_color_schemes.dart';
import 'terminal_font_families.dart';
import 'tool_pane.dart';
import 'workspace.dart';

/// The pane under whole-window fractional coordinates [fx]/[fy] — the same
/// 0..1 space [Workspace.paneRects] speaks — paired with the drop zone
/// within its own rect, or null when the point falls outside every pane
/// (the divider gutter, or off the tree entirely).
///
/// The pure half of what a drag's pointer position resolves to: turning a
/// raw global [Offset] into this fractional space needs a real rendered
/// box, so that conversion stays in [_WorkspaceViewState]
/// (`_fractionalPosition`); everything past that point — which pane, which
/// zone — does not, and lives here so it is testable with no widget tree.
({String id, Direction? side})? dropTargetAt(
  Workspace workspace,
  double fx,
  double fy,
) {
  for (final entry in workspace.paneRects().entries) {
    final rect = entry.value;
    if (fx >= rect.left &&
        fx <= rect.right &&
        fy >= rect.top &&
        fy <= rect.bottom) {
      return (id: entry.key, side: rect.zoneAt(fx, fy));
    }
  }
  return null;
}

/// [dropTargetAt]'s pane id alone, with its drop zone discarded — a file
/// dropped near a pane's edge must land *in* that pane, never split it the
/// way a pane-rearranging drag does with the same geometry. The zone only
/// ever meant something for [_onDragUpdate]/[_onDragEnd]'s session-swap; a
/// dropped file has no "side" to be on.
String? dropPaneAt(Workspace workspace, double fx, double fy) {
  return dropTargetAt(workspace, fx, fy)?.id;
}

/// The liveness probe for [liveHandoffEndpoints]: the pid must be running
/// this same executable, not merely be running — see [isLiveInstance].
bool _isProcessAlive(int pid) => isLiveInstance(
  pid,
  executableName: p.basename(Platform.resolvedExecutable),
);

/// The window: the sessions, their arrangement, and the keys that change it.
class WorkspaceView extends StatefulWidget {
  const WorkspaceView({
    super.key,
    required this.settings,
    required this.onEmpty,
    required this.supportDir,
    required this.paneOffers,
    required this.linkPaneRequests,
    required this.gitPaneRequests,
    required this.saveSettings,
    required this.isQuake,
    this.startSession = _startProcess,
  });

  final ValueNotifier<Settings> settings;

  /// Keeps [settings] as given — in memory, and in the settings file every
  /// window reads — when this widget changes one: the Link pane's theme, a
  /// tool pane's edge or open state, or the terminal text size.
  final void Function(Settings settings) saveSettings;

  /// Whether this is the quake window, which opens with the Link and Git
  /// panes last left open in it, and records their opening and closing apart
  /// from ordinary windows.
  final bool isQuake;

  /// Starts a new pane's process. A test passes its own, since a widget test
  /// cannot spawn a pty.
  final void Function(Session session) startSession;

  static void _startProcess(Session session) => session.start();

  /// Called once the last pane closes, with the exit code of whichever
  /// session closed it (0 for a close by hotkey, which has no process exit
  /// code yet). What "empty" means is the caller's call: an ordinary window
  /// exits the process; the quake window hides itself instead, and this
  /// widget reopens a fresh session either way once [onEmpty] returns — an
  /// [exit] call never returns, so that reopening is unreachable for an
  /// ordinary window, exactly as today.
  final void Function(int exitCode) onEmpty;

  /// Where this instance's own outgoing handoffs are addressed from, and
  /// where a sender looks to find this instance at all — see
  /// `handoff_endpoint.dart`.
  final Directory supportDir;

  /// Panes arriving from another window, one [PtyOffer] per drag —
  /// `main()`'s single [Pty.listen] call for this process's whole life.
  final Stream<PtyOffer> paneOffers;

  /// One event per "Link Pane" menu choice — the app menu on macOS, the
  /// window's system menu on Windows. The Windows chord arrives as a key
  /// instead, through [paneAction].
  final Stream<void> linkPaneRequests;

  /// One event per "Git Pane" menu choice, as [linkPaneRequests] has for the
  /// Link pane.
  final Stream<void> gitPaneRequests;

  @override
  State<WorkspaceView> createState() => _WorkspaceViewState();
}

class _WorkspaceViewState extends State<WorkspaceView> {
  late final sessions = Sessions(settings: widget.settings);

  // One fetcher for the whole window, so a link's answer is cached across
  // every pane rather than fetched again by each.
  final _linkPreviewFetcher = LinkPreviewFetcher();
  final _jiraLink = JiraLink(
    tickets: JiraTickets(),
    tokens: const KeychainJiraTokens(),
  );
  late Workspace workspace;
  final _boundsKey = GlobalKey();
  String? _dragSourceId;
  String? _dragHoverId;
  Direction? _dragHoverSide;

  /// The pane a file dragged in from outside the window is currently
  /// hovering over — set by [_onFileDragUpdated], cleared on
  /// [_onFileDragExited] or [_onFileDrop] itself.
  String? _fileDropHoverId;

  // Sessions.remove() ends a pane's process without waiting for it: the
  // exitCode future, and thus the listener registered in _watchExit() below,
  // may complete once the OS reaps the process, after _close() has already
  // handled the same id. Track ids already closed so the late arrival is a
  // no-op rather than a second close of a pane already gone.
  final _closed = <String>{};

  StreamSubscription<PtyOffer>? _offerSubscription;
  StreamSubscription<void>? _linkRequestSubscription;
  StreamSubscription<void>? _gitRequestSubscription;

  /// The Link pane's keyboard focus. It belongs to no session, so the
  /// window holds it — see [_focusNodeFor].
  final _linkFocus = FocusNode(debugLabel: 'link pane');

  /// The Git pane's, held here for the same reason.
  final _gitFocus = FocusNode(debugLabel: 'git pane');

  /// Follows the focus from the window's first pane on, open or not.
  late final GitWatch _gitWatch;

  @override
  void initState() {
    super.initState();
    // First run opens one session — there is no empty state to design.
    final first = _open();
    _gitWatch = GitWatch(sessions: sessions.all, prs: PrWatch(runGh));
    final remembered = widget.settings.value;
    final linked = restoreToolPane(
      Workspace.single(first.id),
      paneId: linkPaneId,
      open: remembered.linkOpenIn(quake: widget.isQuake),
      edge: remembered.linkEdge,
      share: linkPaneShare,
    );
    workspace = restoreToolPane(
      linked,
      paneId: gitPaneId,
      open: remembered.gitOpenIn(quake: widget.isQuake),
      edge: remembered.gitEdge,
      share: gitPaneShare,
    );
    _requestFocus(first.id, before: () => widget.startSession(first));
    _offerSubscription = widget.paneOffers.listen(_handleOffer);
    _linkRequestSubscription = widget.linkPaneRequests.listen(
      (_) => _openLinkPane(),
    );
    _gitRequestSubscription = widget.gitPaneRequests.listen(
      (_) => _openGitPane(),
    );
  }

  /// The focus node behind pane [id], whether a session's or a tool pane's.
  FocusNode? _focusNodeFor(String id) => switch (id) {
    linkPaneId => _linkFocus,
    gitPaneId => _gitFocus,
    _ => sessions[id]?.focusNode,
  };

  /// Docks the Link pane along the remembered edge, or focuses it when this
  /// window already has one.
  void _openLinkPane() {
    setState(() {
      workspace = workspace.dock(
        paneId: linkPaneId,
        edge: widget.settings.value.linkEdge,
        share: linkPaneShare,
      );
    });
    _requestFocus(linkPaneId);
    _rememberLinkOpen(true);
  }

  /// Docks the Git pane along the remembered edge, leaving the focus on the
  /// terminal it is to show — or focuses the pane when this window already
  /// has one.
  void _openGitPane() {
    if (workspace.sessionIds.contains(gitPaneId)) {
      return _onPaneFocus(gitPaneId);
    }
    setState(() {
      workspace = restoreToolPane(
        workspace,
        paneId: gitPaneId,
        open: true,
        edge: widget.settings.value.gitEdge,
        share: gitPaneShare,
      );
    });
    _rememberGitOpen(true);
  }

  /// As [_rememberLinkOpen] does for the Link pane.
  void _rememberGitOpen(bool open) {
    final settings = widget.settings.value;
    if (settings.gitOpenIn(quake: widget.isQuake) == open) return;
    widget.saveSettings(settings.withGitOpen(open, quake: widget.isQuake));
  }

  /// Docks the Git pane along [edge], and opens it there from now on.
  void _moveGitPane(DockEdge edge) {
    setState(() {
      workspace = moveToolPane(
        workspace,
        paneId: gitPaneId,
        to: edge,
        share: gitPaneShare,
      );
    });
    _requestFocus(gitPaneId);
    widget.saveSettings(widget.settings.value.withGit(edge: edge));
  }

  GitPaneControls _gitControls() => GitPaneControls(
    focusNode: _gitFocus,
    watch: _gitWatch,
    edge: workspace.dockedEdge(gitPaneId),
    onMove: _moveGitPane,
    onClose: () => _close(gitPaneId),
  );

  /// Notes whether the Link pane is open, for the windows of this kind
  /// (quake or ordinary) opened next.
  ///
  /// A window closing with the pane still in it records nothing: closing
  /// the window is not closing the pane, so the next window opens with it.
  void _rememberLinkOpen(bool open) {
    final changed = linkOpenChange(
      widget.settings.value,
      open: open,
      quake: widget.isQuake,
    );
    if (changed != null) widget.saveSettings(changed);
  }

  /// Shows [theme] in the Link pane, and in every Link pane opened after.
  void _chooseLinkTheme(LinkTheme theme) {
    final changed = linkThemeChange(
      widget.settings.value,
      theme,
      random: Random(),
    );
    if (changed != null) widget.saveSettings(changed);
  }

  /// Docks the Link pane along [edge], and opens it there from now on.
  void _moveLinkPane(DockEdge edge) {
    setState(() {
      workspace = moveToolPane(
        workspace,
        paneId: linkPaneId,
        to: edge,
        share: linkPaneShare,
      );
    });
    _requestFocus(linkPaneId);
    widget.saveSettings(widget.settings.value.withLink(edge: edge));
  }

  LinkPaneControls _linkControls(Settings settings) => LinkPaneControls(
    focusNode: _linkFocus,
    theme: settings.linkTheme,
    edge: workspace.dockedEdge(linkPaneId),
    onTheme: _chooseLinkTheme,
    onMove: _moveLinkPane,
    onClose: () => _close(linkPaneId),
    seed: seedOfThisRun,
    // Choosing the theme gives the cat its coat; only a settings file edited
    // by hand names the theme without one.
    coat: settings.catCoat ?? CatCoat.orange,
  );

  /// Answers a pane offered by another window. Rejects outright — never
  /// reaching [Pty.accept] — for anything that doesn't decode as exactly
  /// [PaneOffer.currentVersion]'s shape, or if this widget is no longer
  /// mounted to place it. Otherwise accepts immediately (the sender's own
  /// [Pty.send] only needs to know ownership was taken, not that every
  /// last bit of session/tree wiring below has finished), lands beside
  /// [Workspace.focusedId] — the "dumb" discovery this step deliberately
  /// ships with, real drop-point geometry is later work — and wires the
  /// pty in via the same end-of-frame [_requestFocus] seam [Session.start]
  /// already uses, so it runs only once the new pane's `TerminalView` has
  /// laid out and can report its real geometry.
  void _handleOffer(PtyOffer offer) {
    final metadata = decodePaneOffer(
      utf8.decode(offer.metadata, allowMalformed: true),
    );
    if (metadata == null || !mounted) {
      Pty.offerReply(offer, false);
      return;
    }

    final Pty pty;
    try {
      pty = Pty.accept(offer, pid: metadata.pid);
    } on StateError {
      Pty.offerReply(offer, false);
      return;
    }
    Pty.offerReply(offer, true);

    final session = sessions.adopt(
      executable: metadata.executable,
      reportedFolder: ReportedFolder.handedOver(metadata.folderFile),
    );
    _watchExit(session);
    session.manualName.value = metadata.manualName;
    session.name.value = metadata.name;
    session.activity.value = metadata.activity;

    setState(() {
      workspace = workspace.insert(
        newSessionId: session.id,
        targetId: workspace.focusedId,
      );
    });
    _requestFocus(session.id, before: () => session.adoptPty(pty));
  }

  Session _open() {
    final session = sessions.spawn();
    _watchExit(session);
    return session;
  }

  /// Closes [session]'s own pane once its process exits on its own —
  /// registered for every session this window comes to hold, however it
  /// arrived: freshly spawned ([_open]) or adopted from a handoff
  /// ([_handleOffer]). Easy to forget for the latter, since adoption has
  /// no other reason to reach into [WorkspaceView] at all — the pty's own
  /// exit signal is already correctly wired regardless (see
  /// [Session.adoptPty]/`_wire`), only *this* window's reaction to it is
  /// each session's own responsibility to ask for.
  void _watchExit(Session session) {
    session.exitCode.then((code) {
      if (mounted) _close(session.id, exitCode: code);
    });
  }

  /// A finished session closes its own pane; the last one empties this
  /// window. What that means is [WorkspaceView.onEmpty]'s call — an ordinary
  /// window exits the process directly, carrying the shell's exit code out
  /// as its own and leaving any other window standing, untouched; the quake
  /// window hides itself instead and is reopened fresh right here, since
  /// [onEmpty] returns rather than terminating the process. A close by
  /// hotkey has no process exit code yet, so it keeps using 0.
  void _close(String id, {int exitCode = 0}) {
    // No process stands behind a tool pane, so no late exit can race its
    // close — and it must stay closable again after being reopened.
    if (toolPaneIds.contains(id)) {
      if (id == linkPaneId) {
        _rememberLinkOpen(false);
      } else {
        _rememberGitOpen(false);
      }
      return _finishRemoval(id);
    }
    if (!_closed.add(id)) return;
    _finishRemoval(id, exitCode: exitCode);
  }

  /// The shared tail of a pane leaving this window's tree and registry,
  /// for good — whether it died ([_close]) or departed alive to another
  /// window ([_attemptCrossInstanceHandoff]). Callers are responsible for
  /// their own claim on [_closed] *before* calling this: [_close] claims
  /// it itself; [_attemptCrossInstanceHandoff] must already hold it by the
  /// time a handoff is confirmed accepted, since [sessions.remove] here is
  /// safe to call on a departed session only because its pty is already
  /// gone by then — see [Session.handOffTo].
  void _finishRemoval(String id, {int exitCode = 0}) {
    final next = workspace.close(id);
    // A window left with only tool panes has nothing left to watch.
    if (next == null || holdsOnlyToolPanes(next)) {
      sessions.disposeAll();
      widget.onEmpty(exitCode);
      _reopen();
      return;
    }
    // Claims focus before the departing session's node is disposed, so
    // primary focus never passes through the root scope — a key pressed in
    // that gap would otherwise be dropped entirely (see _onKey's doc).
    _focusNodeFor(next.focusedId)?.requestFocus();
    sessions.remove(id);
    setState(() => workspace = next);
    _requestFocus(next.focusedId);
  }

  /// Opens a fresh session in a fresh single-pane workspace — what
  /// [initState] does for the very first pane, and what an empty window
  /// [onEmpty] declined to end the process over does again.
  void _reopen() {
    final first = _open();
    setState(() => workspace = Workspace.single(first.id));
    _requestFocus(first.id, before: () => widget.startSession(first));
  }

  void _split(SplitAxis axis) {
    final session = _open();
    setState(() {
      workspace = workspace.split(axis: axis, newSessionId: session.id);
    });
    _requestFocus(session.id, before: () => widget.startSession(session));
  }

  void _moveFocus(Direction direction) {
    final target = workspace.neighbour(direction);
    if (target == null) return;
    setState(() => workspace = workspace.focus(target));
    _requestFocus(target);
  }

  void _onPaneFocus(String id) {
    setState(() => workspace = workspace.focus(id));
    _requestFocus(id);
  }

  void _toggleCollapse(String id) {
    setState(() => workspace = workspace.toggleCollapse(id));
    _requestFocus(id);
  }

  void _expand(String id) {
    setState(() => workspace = workspace.toggleExpand(id));
    _requestFocus(id);
  }

  void _onDragStart(String id) {
    setState(() => _dragSourceId = id);
  }

  /// A file (or several) dragged in from outside the window and released —
  /// resolved through the same [_fractionalPosition] + [dropPaneAt] geometry
  /// [_onDragUpdate] uses for pane-rearranging, so the two never disagree
  /// about which pane a point belongs to. Landing on the divider gutter, or
  /// outside the tree entirely, is a silent no-op — nothing to fling this at.
  ///
  /// Focuses the pane it lands in, matching [_split]/[_onDragEnd]'s own
  /// convention that an action naming a pane also focuses it.
  void _onFileDrop(DropDoneDetails details) {
    final fraction = _fractionalPosition(details.globalPosition);
    final id = fraction == null
        ? null
        : dropPaneAt(workspace, fraction.dx, fraction.dy);
    if (id == null) return;
    final session = sessions[id];
    if (session == null) return;
    setState(() => _fileDropHoverId = null);
    _onPaneFocus(id);
    dropPathsInto(
      session,
      details.files
          .map((file) => file.path)
          .where((p) => p.isNotEmpty)
          .toList(),
      isWindows: Platform.isWindows,
    );
  }

  /// A file dragging over the window, not yet released — mirrors
  /// [_onDragUpdate]'s own geometry and its no-change early return, so
  /// [setState] fires only when the hovered pane actually changes.
  void _onFileDragUpdated(DropEventDetails details) {
    final fraction = _fractionalPosition(details.globalPosition);
    final id = fraction == null
        ? null
        : dropPaneAt(workspace, fraction.dx, fraction.dy);
    if (id == _fileDropHoverId) return;
    setState(() => _fileDropHoverId = id);
  }

  /// The drag left the window (or [DropTarget] itself was disabled) without
  /// dropping — clears whatever pane was glowing.
  void _onFileDragExited(DropEventDetails details) {
    setState(() => _fileDropHoverId = null);
  }

  void _onDragUpdate(String id, Offset globalPosition) {
    final fraction = _fractionalPosition(globalPosition);
    final hit = fraction == null
        ? null
        : dropTargetAt(workspace, fraction.dx, fraction.dy);
    final next = (hit != null && hit.id != id) ? hit.id : null;
    final side = next == null ? null : hit!.side;
    if (next == _dragHoverId && side == _dragHoverSide) return;
    setState(() {
      _dragHoverId = next;
      _dragHoverSide = side;
    });
  }

  /// Converts [globalPosition] into the same 0..1 fractional space
  /// [Workspace.paneRects] speaks, through [_boundsKey]'s own rendered
  /// box — or null before that box has ever been laid out.
  Offset? _fractionalPosition(Offset globalPosition) {
    final box = _boundsKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || box.size.isEmpty) return null;
    final local = box.globalToLocal(globalPosition);
    return Offset(local.dx / box.size.width, local.dy / box.size.height);
  }

  void _onDragEnd(String id) {
    final target = _dragHoverId;
    final side = _dragHoverSide;
    setState(() {
      _dragSourceId = null;
      _dragHoverId = null;
      _dragHoverSide = null;
      if (target != null) {
        workspace = side == null
            ? workspace.swap(id, target)
            : workspace.move(sourceId: id, targetId: target, side: side);
      }
    });
    // A drop with no in-tree target means the pointer left this window
    // entirely — the one existing case (the divider gutter, or off the
    // tree) and the new one (another instance's window) share this same
    // signal; only a real handoff attempt tells them apart.
    if (target == null) unawaited(_attemptCrossInstanceHandoff(id));
  }

  /// Tries to hand [id]'s pane to another running instance, when a drag
  /// ends outside this window's own tree. The "dumb" discovery this step
  /// ships with: the first other live instance found, landing beside its
  /// own `focusedId` — real drop-point geometry is separate, later work.
  ///
  /// A no-op on Windows (see [crossInstanceHandoffSupported]) — the drag
  /// simply cancels, same as dropping on the divider gutter.
  ///
  /// Claims [_closed] for [id] *before* any `await`, for the whole
  /// in-flight window, so an ordinary hotkey close reaching this same id
  /// mid-attempt cannot remove a pane whose fate is not yet known. Every
  /// early return releases the claim again; only a confirmed acceptance
  /// keeps it, feeding into [_finishRemoval] (which
  /// never re-claims it — the claim already made is what it relies on).
  Future<void> _attemptCrossInstanceHandoff(String id) async {
    if (!crossInstanceHandoffSupported(isWindows: Platform.isWindows)) {
      return;
    }
    if (!_closed.add(id)) return;

    final session = sessions[id];
    final childPid = session?.pid;
    if (session == null || childPid == null) {
      _closed.remove(id);
      return;
    }

    final endpoints = liveHandoffEndpoints(
      supportDir: widget.supportDir,
      ownPid: pid,
      isAlive: _isProcessAlive,
    );
    if (endpoints.isEmpty) {
      _closed.remove(id); // nobody else running — pane stays exactly put
      return;
    }
    final metadata = utf8.encode(
      encodePaneOffer(
        PaneOffer(
          manualName: session.manualName.value,
          name: session.name.value,
          activity: session.activity.value,
          executable: session.executable,
          folderFile: session.reportedFolder.file.path,
          pid: childPid,
          rows: session.terminal.viewHeight,
          columns: session.terminal.viewWidth,
        ),
      ),
    );

    // A refused offer, and a send that throws, both resume the pane inside
    // handOffTo, so the next candidate starts clean. A throw from detach()
    // itself leaves the pty untouched; firstAcceptingEndpoint reads any throw
    // as a rejection.
    final target = await firstAcceptingEndpoint(
      endpoints,
      (endpoint) => session.handOffTo(
        endpoint.file.path,
        metadata: metadata,
        targetPid: endpoint.pid,
      ),
    );

    if (!mounted) return;
    if (target == null) {
      _closed.remove(id); // rejected, or the send itself failed — the
      // pane already resumed inside handOffTo; nothing here changed.
      return;
    }
    _finishRemoval(id);
  }

  /// Moves keyboard focus onto [id]'s session, once end of frame arrives.
  ///
  /// `autofocus` is honoured only once, when a node first registers into a
  /// scope holding no other focus — a rebuild with a new focused id does
  /// nothing on its own, so every focus change must request it explicitly.
  /// Deferred to end of frame: a session's node is not attached until its
  /// TerminalView has been built — true of a freshly split pane and of the
  /// very first pane at startup alike. [before] runs first, inside the same
  /// deferral, for callers that also need to start the session.
  void _requestFocus(String id, {VoidCallback? before}) {
    WidgetsBinding.instance.endOfFrame.then((_) {
      if (!mounted) return;
      before?.call();
      _focusNodeFor(id)?.requestFocus();
    });
  }

  /// Steals a key before the terminal can have it, or lets it through.
  ///
  /// In a terminal app every keystroke belongs to the terminal, so a binding
  /// that is not taken here lands in the running program's prompt instead.
  /// Passed to every TerminalView as `onKeyEvent`, which xterm consults
  /// before its own shortcut keytab and before writing to the pty. The
  /// ancestor [Focus] in [build] runs this same handler, but Flutter
  /// dispatches a key to the primary-focus node and walks upward from
  /// there — so that ancestor `Focus` is reached only while some terminal
  /// holds primary focus, which is the one case needing no backstop. When
  /// no terminal holds focus, primary focus rests on the root scope, of
  /// which this widget is a descendant rather than an ancestor, and the
  /// key never reaches either handler. That window is instead closed by
  /// requesting focus onto a session's node whenever `focusedId` changes
  /// (see [_requestFocus]) — not by this widget.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;

    final action = _paneActionFor(event);
    if (action == null) return KeyEventResult.ignored;

    // A held hotkey streams KeyRepeatEvents; re-firing split/close on every
    // one would cascade panes into existence or out of it — a held
    // Ctrl+Shift+V would likewise paste on every repeat instead of once. The
    // repeat is still swallowed here rather than falling through to the pty,
    // but it triggers no second action. Font size is the exception: holding
    // the chord is how one runs it up or down.
    if (event is! KeyRepeatEvent || action is ZoomFont) _dispatch(action);
    return KeyEventResult.handled;
  }

  PaneAction? _paneActionFor(KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    return paneAction(
      isWindows: Platform.isWindows,
      key: event.logicalKey,
      isControlPressed: keys.isControlPressed,
      isShiftPressed: keys.isShiftPressed,
      isAltPressed: keys.isAltPressed,
      isMetaPressed: keys.isMetaPressed,
    );
  }

  void _dispatch(PaneAction action) {
    switch (action) {
      case SplitPane(:final axis):
        _split(axis);
      case ClosePane():
        _close(workspace.focusedId);
      case MoveFocus(:final direction):
        _moveFocus(direction);
      case ToggleCollapse():
        _toggleCollapse(workspace.focusedId);
      case NewWindow():
        startNewInstance();
      case CopySelection():
        _copyFocusedSelection();
      case PasteClipboard():
        _pasteIntoFocused();
      case OpenLinkPane():
        _openLinkPane();
      case OpenGitPane():
        _openGitPane();
      case ZoomFont(:final zoom):
        _zoomFont(zoom);
    }
  }

  void _zoomFont(FontZoom zoom) {
    final zoomed = zoomedSettings(widget.settings.value, zoom);
    if (zoomed != null) widget.saveSettings(zoomed);
  }

  void _copyFocusedSelection() {
    final session = sessions[workspace.focusedId];
    if (session == null) return;
    copySelection(session);
  }

  void _pasteIntoFocused() {
    final session = sessions[workspace.focusedId];
    if (session == null) return;
    unawaited(pasteIntoSession(session, isWindows: Platform.isWindows));
  }

  @override
  void dispose() {
    _offerSubscription?.cancel();
    _linkRequestSubscription?.cancel();
    _gitRequestSubscription?.cancel();
    _linkFocus.dispose();
    _gitFocus.dispose();
    _gitWatch.dispose();
    sessions.disposeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Settings>(
      valueListenable: widget.settings,
      builder: (context, settings, _) {
        return Focus(
          // Re-runs _onKey for keys a terminal returns `ignored` on; see
          // _onKey's doc for why this is not a backstop for the no-focus
          // case.
          onKeyEvent: _onKey,
          // Wraps _boundsKey's Container rather than sitting inside it, so
          // the box paneRects() is measured against — and every pane-drag
          // regression that leans on it — stays exactly as it was before
          // this feature existed.
          child: DropTarget(
            onDragDone: _onFileDrop,
            onDragUpdated: _onFileDragUpdated,
            onDragExited: _onFileDragExited,
            child: Container(
              key: _boundsKey,
              child: SplitView(
                node: workspace.root,
                sessions: sessions,
                focusedId: workspace.focusedId,
                highlightFocus: workspace.isSplit,
                collapsedIds: workspace.collapsedIds,
                collapsibleIds: workspace.collapsibleIds,
                theme: terminalThemeFor(settings.colorScheme),
                fontFamily: terminalFontFamilyName(settings.fontFamily),
                fontSize: clampFontSize(
                  settings.fontSize ?? defaultTerminalFontSize,
                ),
                linkPreview: LinkPreviewSource.forSettings(
                  settings,
                  _linkPreviewFetcher,
                  jira: _jiraLink,
                ),
                onFocus: _onPaneFocus,
                onKeyEvent: _onKey,
                onToggleCollapse: _toggleCollapse,
                onExpand: _expand,
                onResize: (split, index, delta) => setState(() {
                  workspace = workspace.resizeSplit(
                    split: split,
                    dividerIndex: index,
                    delta: delta,
                  );
                }),
                // Unlike highlightFocus above, drag is never gated on
                // isSplit: a lone pane is exactly the case someone will
                // want to fling into another window (cross-instance
                // handoff) even though there is nothing to swap or move it
                // with in-tree.
                canDrag: true,
                onDragStart: _onDragStart,
                onDragUpdate: _onDragUpdate,
                onDragEnd: _onDragEnd,
                dragSourceId: _dragSourceId,
                dragHoverId: _dragHoverId,
                dragHoverSide: _dragHoverSide,
                fileDropHoverId: _fileDropHoverId,
                link: _linkControls(settings),
                git: _gitControls(),
              ),
            ),
          ),
        );
      },
    );
  }
}
