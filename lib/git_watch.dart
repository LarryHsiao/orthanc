import 'dart:async';

import 'package:flutter/foundation.dart';

import 'git_command.dart';
import 'git_follow.dart';
import 'git_report.dart';
import 'git_repository.dart';
import 'git_view.dart';
import 'pr_watch.dart';
import 'program_status.dart';
import 'session.dart';

/// How long after one reading the next begins, while any agent works and
/// while none does. Counted from the end of the last, so a slow repository
/// is read less often rather than twice at once.
const gitBusyInterval = Duration(seconds: 2);
const gitIdleInterval = Duration(seconds: 10);

/// Keeps a [GitView] of the folders the window's sessions are in, and
/// remembers which worktree the Git pane is on.
///
/// The window holds it rather than the pane, so a pane dragged to another
/// place, or closed and opened again, is still on the same worktree. Git is
/// only asked while something watches — see [watch].
class GitWatch extends ChangeNotifier {
  GitWatch({required this.sessions, this.run = runGit, this.prs}) {
    sessions.addListener(_onSessions);
    _onSessions();
  }

  final ValueListenable<List<Session>> sessions;
  final GitRun run;

  /// Where pull requests are learned from, or null to show none.
  final PrWatch? prs;

  /// How to stop listening to each session, by its id.
  final _watched = <String, VoidCallback>{};
  final _seen = <String, (ProgramState?, String?)>{};
  final _working = <String>[];
  final _expanded = <String>{};
  final _prReports = <String, PrReport>{};

  /// Where each repository's remote branches stood when last looked at.
  final _remoteRefs = <String, String>{};
  String? _focused;
  String? _worked;
  String? _pinned;
  var _follow = GitFollow.focus;
  var _view = const GitView();
  var _watchers = 0;
  var _reading = false;

  /// Whether a session read last has reported a move that does not count yet.
  var _isSettling = false;
  var _stale = false;
  var _disposed = false;
  Timer? _timer;

  GitView get view => _view;
  GitFollow get follow => _follow;
  bool get isPinned => _pinned != null;

  /// The session shown, or null when a worktree is pinned instead.
  String? get followed => isPinned ? null : _subject;

  /// The worktree shown, or null when the session shown is in none.
  String? get treePath => _pinned ?? _view.homes[_subject];

  String? get _subject =>
      followedSession(_follow, focused: _focused, worked: _worked);

  /// What was last learned of [repository]'s pull requests, or null when
  /// nothing was asked yet.
  PrReport? prReportFor(GitRepository repository) =>
      _prReports[repository.mainPath];

  /// What was last learned of the pull requests of the repository the shown
  /// worktree is in, or null.
  PrReport? get shownPrReport {
    final shown = _shownTree;
    return shown == null ? null : _prReports[shown.$1.mainPath];
  }

  /// The shown worktree and what it has checked out, or null when no
  /// worktree is shown.
  GitTree? get shownCheckout => _shownTree?.$2;

  (GitRepository, GitTree)? get _shownTree {
    final path = treePath;
    for (final repository in _view.repositories) {
      for (final tree in repository.trees) {
        if (tree.path == path) return (repository, tree);
      }
    }
    return null;
  }

  /// Whether the worktrees of [repository] that no session is in are listed
  /// out rather than counted on one line.
  bool isExpanded(GitRepository repository) =>
      _expanded.contains(repository.mainPath);

  void toggleExpanded(GitRepository repository) {
    final path = repository.mainPath;
    if (!_expanded.remove(path)) _expanded.add(path);
    notifyListeners();
  }

  /// Stays on [treePath] whatever is focused or at work.
  void pin(String treePath) {
    _pinned = treePath;
    _changed();
  }

  /// Lets go of a pinned worktree, or with none pinned, switches between
  /// following the focus and following work.
  void toggleFollow() {
    if (isPinned) {
      _pinned = null;
    } else {
      _follow = _follow.other;
    }
    _changed();
  }

  /// Begins reading, until a matching [unwatch].
  void watch() {
    _watchers++;
    unawaited(refresh());
  }

  void unwatch() {
    _watchers--;
    if (_watchers == 0) _timer?.cancel();
  }

  void _changed() {
    notifyListeners();
    unawaited(refresh());
  }

  void _onSessions() {
    final present = {for (final session in sessions.value) session.id: session};
    _watched.keys.toSet().difference(present.keys.toSet()).forEach(_forget);
    for (final session in present.values) {
      if (_watched.containsKey(session.id)) continue;
      final signals = _signalsOf(session);
      void listener() => _onSession(session);
      signals.addListener(listener);
      _watched[session.id] = () => signals.removeListener(listener);
      listener();
    }
  }

  static Listenable _signalsOf(Session session) => Listenable.merge([
    session.focusNode,
    session.programStatus,
    session.name,
    session.manualName,
  ]);

  /// The session is on its way out and takes its notifiers with it.
  void _forget(String id) {
    _watched.remove(id)?.call();
    _seen.remove(id);
    _working.remove(id);
    if (_focused == id) _focused = null;
    if (_worked == id) _worked = workedSession(null, _working);
    _changed();
  }

  /// Git is asked again only for what could change its answer; a new name
  /// or message needs no more than a redraw.
  void _onSession(Session session) {
    final id = session.id;
    if (_disposed) return;
    final before = _subject;
    if (session.focusNode.hasFocus) _focused = id;
    final state = session.programStatus.value?.state;
    _noteWork(id, isWorking: state == ProgramState.working);
    final now = (state, session.folder);
    final moved = _seen[id] != now;
    _seen[id] = now;
    if (moved || _subject != before) return _changed();
    notifyListeners();
  }

  void _noteWork(String id, {required bool isWorking}) {
    if (!isWorking) {
      _working.remove(id);
    } else if (!_working.contains(id)) {
      _working.add(id);
    }
    _worked = workedSession(_worked, _working);
  }

  /// Reads every folder again. One reading runs at a time: asked for during
  /// another, it runs once that one ends.
  Future<void> refresh() async {
    if (_reading) {
      _stale = true;
      return;
    }
    if (_watchers == 0) return;
    _timer?.cancel();
    _reading = true;
    try {
      do {
        _stale = false;
        final view = await _read();
        if (_disposed) return;
        // Out of date already: the next reading is the one to show.
        if (_stale) continue;
        _view = view;
        notifyListeners();
        unawaited(_readPullRequests());
      } while (_stale && _watchers > 0);
    } finally {
      _reading = false;
      _scheduleNext();
    }
  }

  void _scheduleNext() {
    if (_disposed || _watchers == 0) return;
    final isBusy = _working.isNotEmpty || _isSettling;
    _timer = Timer(isBusy ? gitBusyInterval : gitIdleInterval, refresh);
  }

  /// Asks for the pull requests of every repository in the view. They are
  /// reused for a minute, or until a remote branch moves, so asking at every
  /// reading costs little.
  Future<void> _readPullRequests() async {
    final prs = this.prs;
    // The pane may have closed while the reading was on its way.
    if (prs == null || _watchers == 0) return;
    final repositories = _view.repositories;
    await Future.wait(
      repositories.map(
        (repository) => _forgetIfMoved(prs, repository.mainPath),
      ),
    );
    if (_disposed || _watchers == 0) return;
    final reports = await Future.wait(
      repositories.map((repository) => prs.report(repository.mainPath)),
    );
    if (!_disposed) _keep(repositories, reports);
  }

  /// Remembers [reports], one for each of [repositories], and says so when
  /// any of them is new.
  void _keep(List<GitRepository> repositories, List<PrReport> reports) {
    var isChanged = false;
    for (final (index, repository) in repositories.indexed) {
      if (identical(_prReports[repository.mainPath], reports[index])) continue;
      _prReports[repository.mainPath] = reports[index];
      isChanged = true;
    }
    if (isChanged) notifyListeners();
  }

  /// A push changes what GitHub would answer, so what [prs] remembers of
  /// [folder] is dropped once its remote branches have moved.
  Future<void> _forgetIfMoved(PrWatch prs, String folder) async {
    final String refs;
    try {
      refs = await run(folder, gitRemoteRefArguments);
    } on GitFailure {
      return;
    }
    final before = _remoteRefs[folder];
    _remoteRefs[folder] = refs;
    if (before != null && before != refs) prs.forget(folder);
  }

  Future<GitView> _read() async {
    final subject = _subject;
    final pinned = _pinned;
    final folders = <String, String?>{};
    _isSettling = false;
    for (final session in sessions.value) {
      if (session.programStatus.value == null && session.id != subject) {
        continue;
      }
      session.reportedFolder.refresh();
      _isSettling |= session.reportedFolder.isSettling;
      folders[session.id] = session.folder;
    }
    final view = await readGitView(
      folders: folders,
      subject: subject,
      pinned: pinned,
      run: run,
    );
    // The pinned worktree is gone: go back to following, and read again.
    if (view.isPinLost && _pinned == pinned) {
      _pinned = null;
      _stale = true;
    }
    return view;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    sessions.removeListener(_onSessions);
    for (final stop in _watched.values) {
      stop();
    }
    super.dispose();
  }
}
