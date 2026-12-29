import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:xterm/xterm.dart';

import 'home_directory.dart';
import 'pane_title.dart';
import 'program_status.dart';
import 'pty_environment.dart';
import 'reported_folder.dart';
import 'session_path.dart';
import 'settings.dart';
import 'shell_prompt_hook.dart';
import 'window_status.dart';

/// One running program, its terminal, and what the window needs to know of it.
///
/// A session outlives any widget: a pane that moves within the layout must not
/// restart its process. That is why the pty lives here rather than in a State,
/// as it did while the app held exactly one terminal for its whole life.
class Session {
  Session({
    required this.id,
    required this.executable,
    this.historyLines = defaultHistoryLines,
    bool? isWindows,
    ReportedFolder? reportedFolder,
  }) : _isWindows = isWindows ?? Platform.isWindows,
       reportedFolder = reportedFolder ?? ReportedFolder.fresh() {
    activity.addListener(_onActivityChanged);
    focusNode.addListener(_onFocusChanged);
    terminal.onPrivateOSC = _onPrivateOsc;
    _wireTitle();
  }

  final String id;
  final String executable;

  // Decides how the pty is released; a parameter so tests can take either
  // platform's path.
  final bool _isWindows;

  /// How many lines of scrollback this session's terminal keeps — fixed for
  /// this session's lifetime, from [Settings.historyLines] at the moment it
  /// was spawned. See [terminal]'s `late` initializer for why this must be
  /// a constructor-set field rather than a plain default.
  final int historyLines;

  /// `late` so its initializer runs after the constructor body has set
  /// [historyLines] — a plain field initializer runs before `this` exists
  /// and cannot read a sibling field, the same reason [focusNode] below is
  /// `late`.
  late final terminal = Terminal(maxLines: historyLines);

  /// Selection state for [terminal] — held here for the same reason
  /// [terminal] itself is: a pane's right-click Copy/Paste menu needs to
  /// read and clear the current selection from outside the widget that
  /// renders it.
  final terminalController = TerminalController();

  /// This pane's keyboard focus, held here rather than in a widget: a pane
  /// that moves within the tree, or loses and regains the focused id, must
  /// not lose or recreate its focus node — the same reason [terminal] lives
  /// here rather than in a State.
  late final focusNode = FocusNode(debugLabel: 'session $id');

  /// What the running program is doing right now, via OSC 2 ("window
  /// title") — Claude Code's current task while it runs, or the shell's own
  /// prompt hook announcing its pwd once idle (see shell_prompt_hook.dart).
  late final ValueNotifier<String> activity = ValueNotifier(executable);

  /// The session's own name, via OSC 1 ("icon name") — set only when the
  /// running program renames itself; empty until then.
  late final ValueNotifier<String> name = ValueNotifier('');

  /// A name the user sets directly, via [PaneBar]'s rename control —
  /// independent of anything the running program sets. See
  /// docs/superpowers/specs/2026-07-23-orthanc-pane-rename-design.md.
  late final ValueNotifier<String> manualName = ValueNotifier('');

  /// The folder the running program says it is in. It outlives a move to
  /// another window, whose session reads the same file.
  final ReportedFolder reportedFolder;

  /// The folder this session is in: the one its program reports, else the
  /// one its shell last announced, or null when there is neither.
  String? get folder {
    final path = reportedFolder.path ?? sessionPath(name.value);
    return path == null ? null : nativeFolder(path, isWindows: _isWindows);
  }

  /// What the program says it is doing, via OSC 7501 (see
  /// program_status.dart); null for a program that does not report.
  late final ValueNotifier<ProgramStatus?> programStatus = ValueNotifier(null);

  /// How many times the program has gone from working to done — one per
  /// answer, which the Link pane shows as it arrives. Only that edge counts:
  /// a done with no work before it, or work that ends in an error, is not an
  /// answer.
  late final ValueNotifier<int> answers = ValueNotifier(0);

  final _work = clock.stopwatch();

  /// How long the program worked on its latest answer, without the time it
  /// was blocked. Already final when [answers] tells its listeners.
  Duration get answerTime => _work.elapsed;

  /// Whether this pane wants looking at and has not been looked at since —
  /// [PaneBar] fills its bar and [PaneView] frames its body until [focusNode]
  /// gains focus. A program that reports [programStatus] says so itself: it
  /// is blocked, done or failed.
  ///
  /// For any other program this is a burst of [activity] changes that ended
  /// while unfocused. That is driven
  /// purely by how often [activity] changes, never by what it says: Claude
  /// Code's title updates roughly once a second while it works and stops
  /// the instant a turn completes, so a burst followed by
  /// [_quietThreshold] of silence is a reliable "done" signal without
  /// reading program-set text for meaning — consistent with
  /// docs/superpowers/specs/2026-07-22-orthanc-pane-title-design.md's "the
  /// title comes from the program, not from us".
  late final ValueNotifier<bool> needsAttention = ValueNotifier(false);

  // A single change (e.g. the shell prompt hook's own idle-pwd reset) must
  // never arm the signal on its own, or an idle pane would flag itself the
  // first time its title happens to be set. Arming needs two changes inside
  // _burstWindow of each other — real, ongoing activity, not one reset.
  static const _burstWindow = Duration(milliseconds: 1500);
  static const _quietThreshold = Duration(seconds: 2);
  DateTime? _lastActivityChangeAt;
  bool _armed = false;
  Timer? _quietTimer;

  // OSC 133;A, which the shell's prompt hook sends as it draws a new prompt.
  static const _shellMarkOsc = '133';
  static const _promptStartMark = 'A';

  // Whether a live program is reporting its status, so its title says nothing
  // the report has not. Ends at the next shell prompt even when the last
  // status stays on show.
  bool _programReports = false;

  void _onPrivateOsc(String code, List<String> args) {
    if (_disposed) return;
    if (code == _shellMarkOsc && args.firstOrNull == _promptStartMark) {
      _onShellPrompt();
      return;
    }
    if (code != programStatusOsc) return;
    // The parser splits on semicolons; put the body back together.
    switch (parseProgramStatus(args.join(';'))) {
      // Answered at once: the program follows its query with a
      // device-attributes request, and takes that answer arriving first to
      // mean the protocol is unsupported.
      case StatusQuery():
        terminal.onOutput?.call(programStatusReply);
      case StatusReport(:final status):
        _onStatusReported(status);
      case null:
        break;
    }
  }

  void _onStatusReported(ProgramStatus? status) {
    _quietTimer?.cancel();
    _armed = false;
    _programReports = status != null;
    _timeWork(before: programStatus.value?.state, after: status?.state);
    if (programStatus.value?.state == ProgramState.working &&
        status?.state == ProgramState.done) {
      answers.value++;
    }
    programStatus.value = status;
    needsAttention.value = switch (status?.state) {
      ProgramState.blocked ||
      ProgramState.done ||
      ProgramState.error => !focusNode.hasFocus,
      _ => false,
    };
  }

  /// Runs [_work] while the program works. Being blocked only pauses an
  /// answer; work after anything else begins a new one.
  void _timeWork({ProgramState? before, ProgramState? after}) {
    if (after != ProgramState.working) return _work.stop();
    if (before != ProgramState.working && before != ProgramState.blocked) {
      _work.reset();
    }
    _work.start();
  }

  /// The shell has its prompt back, so whatever was running has ended. A
  /// program that was killed never withdrew its status: drop one that claims
  /// to be under way. A result (done, error) is still worth reading.
  void _onShellPrompt() {
    _programReports = false;
    reportedFolder.clear();
    final state = programStatus.value?.state;
    if (state != ProgramState.working && state != ProgramState.blocked) return;
    _work.stop();
    programStatus.value = null;
    needsAttention.value = false;
  }

  void _onActivityChanged() {
    // A program that reports its status needs no guessing from its title.
    if (_programReports) return;
    final now = clock.now();
    final last = _lastActivityChangeAt;
    _lastActivityChangeAt = now;
    if (last != null && now.difference(last) <= _burstWindow) {
      _armed = true;
    }
    _quietTimer?.cancel();
    if (_armed) {
      _quietTimer = Timer(_quietThreshold, _onQuiet);
    }
  }

  void _onQuiet() {
    _armed = false;
    if (!focusNode.hasFocus) needsAttention.value = true;
  }

  void _onFocusChanged() {
    if (focusNode.hasFocus) needsAttention.value = false;
  }

  Pty? _pty;
  final _exited = Completer<int>();

  // Ending the process is not instant: the pty's exitCode future may resolve
  // after dispose(), once the OS reaps it. Guard every late callback (exit,
  // output) against touching a ValueNotifier that dispose() already disposed
  // of.
  bool _disposed = false;

  // Set once _handleExit runs: the OS has already reaped this pid, so killing
  // it again could hit an unrelated process recycled onto the same pid.
  bool _processExited = false;

  // Set while handOffTo awaits the other window's answer. The pty must not be
  // closed then: the native send is still reading it.
  bool _handingOff = false;

  Future<int> get exitCode => _exited.future;

  /// The pty's own child process id, or null before [start]/[adoptPty] has
  /// run — needed by a caller handing this session off to another window,
  /// which must read it *before* [handOffTo] releases the pty, for the
  /// [PaneOffer] the receiving side's `Pty.accept` requires it in.
  int? get pid => _pty?.pid;

  /// Spawns this session's process. A no-op if it already has a pty, or was
  /// disposed first: a pane can close before the frame that would start it.
  void start() {
    if (_pty != null || _disposed) return;
    final pty = _spawn();
    _pty = pty;
    _wire(pty);
  }

  Pty _spawn() {
    // Without an explicit workingDirectory, Pty.start() defaults to wherever
    // this process's own cwd happens to be — unpredictable for a real
    // double-clicked .app, not just this dev session. Default to the user's
    // home, which is not the same variable on every platform: see
    // homeDirectory().
    final home = homeDirectory(
      isWindows: Platform.isWindows,
      environment: Platform.environment,
    );
    final hook = shellPromptHook(
      isWindows: Platform.isWindows,
      executable: executable,
      environment: Platform.environment,
    );
    final env = ptyEnvironment(
      isWindows: Platform.isWindows,
      environment: Platform.environment,
    );
    return Pty.start(
      executable,
      arguments: hook.arguments,
      columns: terminal.viewWidth,
      rows: terminal.viewHeight,
      environment: {
        ...env,
        ...hook.environment,
        reportedFolderVariable: reportedFolder.file.path,
        statusDirectoryVariable: statusDirectory().path,
      },
      workingDirectory: home,
    );
  }

  /// Wires an already-live pty handed over from another window — the
  /// counterpart to [start] for a pane that arrives rather than spawns.
  /// [replay] (if any — the sender's scrollback, already made
  /// replay-safe) is written to the terminal *before* the pty is wired,
  /// so its own live output can never interleave with it. Resizes to the
  /// terminal's current geometry once wired — delivering `SIGWINCH`,
  /// which is what makes a full-screen program redraw over the replayed
  /// history — then resumes the pty: the first live byte arrives only
  /// after this call returns. A no-op if this session already has a pty. A
  /// session disposed before this releases [pty] instead of running it.
  void adoptPty(Pty pty, {String? replay}) {
    if (_pty != null) return;
    if (_disposed) {
      _pty = pty;
      _releaseProcess();
      return;
    }
    if (replay != null && replay.isNotEmpty) terminal.write(replay);
    _pty = pty;
    _wire(pty);
    pty.resize(terminal.viewHeight, terminal.viewWidth);
    pty.resume();
  }

  void _wireTitle() {
    terminal.onTitleChange = (value) {
      if (value.isNotEmpty) activity.value = value;
    };

    // `name` holds only a real directory (from the shell's own idle hook —
    // see shell_prompt_hook.dart). A program's own OSC 1 — Claude Code's
    // OSC 0 sets both notifiers together, per pane_title.dart's doc comment —
    // must never fill it with a non-path message: it would overwrite the
    // directory `paneTitle()` combines against `activity`, or, arriving
    // before any directory is known, stand in for it and hide it.
    terminal.onIconChange = (value) {
      if (value.isEmpty || !looksLikePath(value)) return;
      name.value = value;
    };
  }

  void _wire(Pty pty) {
    pty.output.cast<List<int>>().transform(const Utf8Decoder()).listen((data) {
      if (_disposed) return;
      terminal.write(data);
    });

    pty.exitCode.then(_handleExit);

    terminal.onOutput = (data) {
      pty.write(const Utf8Encoder().convert(data));
    };

    terminal.onResize = (w, h, pw, ph) {
      pty.resize(h, w);
    };
  }

  // Complete the exit future before touching anything disposal-sensitive, so
  // a caller awaiting exitCode is never left hanging by a late guard.
  void _handleExit(int code) {
    _processExited = true;
    if (!_exited.isCompleted) _exited.complete(code);
    if (_disposed) return;
    _work.stop();
    programStatus.value = null;
    terminal.write('the process exited with exit code $code');
  }

  /// Hands back this session's pty without touching it — the process keeps
  /// running under whoever holds the return value now, e.g. a pane handed
  /// off to another window rather than closed. [dispose] is safe to call
  /// afterward: it has no pty left to release once `_pty` is null here,
  /// so every other teardown (the notifiers, the focus node) still runs
  /// normally — no separate flag on [dispose] is needed for this.
  Pty? releasePty() {
    final pty = _pty;
    _pty = null;
    return pty;
  }

  /// Attempts to hand this session's pty to another running instance,
  /// reachable at [endpoint]. Detaches first, so nothing is ever read
  /// from two processes at once; on acceptance, discards this process's
  /// copy — the receiver now holds the only live reference — and returns
  /// true, meaning the caller must remove this session from the tree and
  /// its registry, since the process it was running now lives elsewhere.
  /// On rejection, or any failure to reach [endpoint], resumes exactly as
  /// before and returns false: nothing about this session changed. If the
  /// send itself throws, the pty is resumed first and the error rethrown.
  /// Returns false, with no attempt made, if this session was never started.
  /// A [dispose] that arrives before the answer leaves the pty to this method,
  /// which releases it once the answer is in.
  Future<bool> handOffTo(
    String endpoint, {
    required Uint8List metadata,
    int targetPid = 0,
  }) async {
    final pty = _pty;
    if (pty == null) return false;

    _handingOff = true;
    try {
      return await transferPty(
        detach: pty.detach,
        send: () => pty.send(endpoint, metadata, targetPid: targetPid),
        resume: pty.resume,
        discard: () {
          pty.discard();
          _pty = null;
        },
      );
    } finally {
      _handingOff = false;
      if (_disposed) _releaseProcess();
    }
  }

  /// Ends what this session's pty holds. Closing it hangs up the terminal,
  /// which ends the shell and what runs in it, and frees the handle even when
  /// the shell has already exited. Windows has no native close yet, so there
  /// the shell is only killed.
  void _releaseProcess() {
    final pty = _pty;
    if (pty == null) return;
    reportedFolder.clear();
    if (!_isWindows) {
      pty.close();
    } else if (!_processExited) {
      pty.kill();
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (!_handingOff) _releaseProcess();
    _quietTimer?.cancel();
    activity.removeListener(_onActivityChanged);
    focusNode.removeListener(_onFocusChanged);
    focusNode.dispose();
    activity.dispose();
    name.dispose();
    manualName.dispose();
    needsAttention.dispose();
    programStatus.dispose();
    answers.dispose();
    terminalController.dispose();
  }
}

/// The sequence behind [Session.handOffTo], with the pty's operations passed
/// in so it can run without a native pty: [detach] first, so nothing is read
/// from two processes at once, then [send]. An accepted offer is [discard]ed;
/// a refused one, or a [send] that throws, is [resume]d — the throw is then
/// rethrown. Safe because send only throws before the native handoff begins,
/// so no fd has crossed. A throwing [detach] leaves the pty untouched, so
/// nothing is resumed for it.
Future<bool> transferPty({
  required Future<void> Function() detach,
  required Future<bool> Function() send,
  required void Function() resume,
  required void Function() discard,
}) async {
  await detach();
  final bool accepted;
  try {
    accepted = await send();
  } catch (_) {
    resume();
    rethrow;
  }
  if (accepted) {
    discard();
  } else {
    resume();
  }
  return accepted;
}
