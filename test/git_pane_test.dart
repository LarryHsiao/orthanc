import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/gh_command.dart';
import 'package:orthanc/git_command.dart';
import 'package:orthanc/git_pane.dart';
import 'package:orthanc/git_watch.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/pr_watch.dart';
import 'package:orthanc/session.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';
import 'package:orthanc/tool_pane.dart';

const _paneWidth = 360.0;

/// Two repositories as git would describe them: `/one` with three
/// worktrees, `/two` with one.
class _Git {
  final statuses = <String, List<String>>{
    '/one': ['# branch.ab +1 -0', '1 .M N... 1 1 1 a b lib/a.dart', '? b.txt'],
  };
  var commits =
      'aaaaaaaaa\x1fbbbbbbbbb ccccccccc\x1fHEAD -> main\x1fMerge the side\x00'
      'ccccccccc\x1fbbbbbbbbb\x1f\x1fOn the side\x00'
      'bbbbbbbbb\x1f\x1f\x1fFirst\x00';
  var isMissing = false;

  /// Where the remote's branches stand, as last fetched or pushed.
  var remoteRefs = 'aaaaaaaaa refs/remotes/origin/main\n';

  /// Whether git refuses to say where they stand.
  var hidesRemoteRefs = false;

  /// Thrown in place of any answer.
  Object? fault;
  final asked = <String>[];

  /// When set, every answer waits for it.
  Future<void>? gate;

  Future<String> run(String folder, List<String> arguments) async {
    asked.add(folder);
    await gate;
    if (isMissing) throw const GitMissing();
    if (fault case final fault?) throw fault;
    final top = RegExp('^/(one|one-side|one-idle|two)').stringMatch(folder);
    if (top == null) throw const GitRefused('fatal: not a git repository');
    return switch (arguments.first) {
      'rev-parse' => '${_treeOf(folder)}\n',
      'worktree' =>
        folder.startsWith('/two')
            ? _worktree('/two', 'trunk')
            : _worktree('/one', 'main') +
                  _worktree('/one-side', 'side') +
                  _worktree('/one-idle', 'idle'),
      'status' => (statuses[folder] ?? []).map((e) => '$e\x00').join(),
      'for-each-ref' =>
        arguments.last == 'refs/remotes'
            ? _remoteRefs()
            : 'refs/heads/main\x00\n',
      'log' => commits,
      'diff' => '1204\t7\tlib/a.dart\x00',
      _ => '',
    };
  }

  String _remoteRefs() => hidesRemoteRefs
      ? throw const GitRefused('fatal: bad object')
      : remoteRefs;

  static String _treeOf(String folder) => '/${folder.split('/')[1]}';

  static String _worktree(String path, String branch) =>
      'worktree $path\nHEAD aaaaaaaaa\nbranch refs/heads/$branch\n\n';
}

Session _session(String id, {String? folder, String? state}) {
  final session = Session(id: id, executable: '/bin/zsh', isWindows: false);
  if (folder != null) session.name.value = folder;
  session.manualName.value = 'agent $id';
  if (state != null) _report(session, state);
  return session;
}

void _report(Session session, String state) =>
    session.terminal.write('\x1b]7501;state=$state\x1b\\');

/// The pane over a stand-in for each session's terminal, which can hold the
/// focus as the real one does.
class _Window {
  _Window(
    this.tester,
    List<Session> sessions, {
    _Git? git,
    this.width = _paneWidth,
    this.prs,
  }) : git = git ?? _Git(),
       sessions = ValueNotifier(sessions);

  final WidgetTester tester;
  final double width;
  final _Git git;
  final PrWatch? prs;
  final opened = <Uri>[];
  final ValueNotifier<List<Session>> sessions;
  final selected = <String>[];
  final moves = <DockEdge>[];
  var focusRequests = 0;
  late final watch = GitWatch(sessions: sessions, run: git.run, prs: prs);

  Future<void> open() async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(watch.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              for (final session in sessions.value)
                Focus(
                  focusNode: session.focusNode,
                  child: const SizedBox(width: 10, height: 10),
                ),
              SizedBox(width: width, child: _pane()),
            ],
          ),
        ),
      ),
    );
    // Off the tree again before the test ends, so no reading stays due.
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await settle();
  }

  Widget _pane() => GitPaneView(
    sessions: sessions,
    controls: GitPaneControls(
      focusNode: FocusNode(),
      watch: watch,
      edge: DockEdge.right,
      onMove: moves.add,
      onClose: () {},
    ),
    slot: ToolPaneSlot(
      paneId: gitPaneId,
      focusNode: FocusNode(),
      focused: false,
      theme: terminalThemeFor(TerminalColorScheme.dracula),
      onFocus: () => focusRequests++,
      onKeyEvent: (_, _) => KeyEventResult.ignored,
      canCollapse: false,
      collapsed: false,
      onToggleCollapse: () {},
      onExpand: () {},
      canDrag: false,
      onDragStart: (_) {},
      onDragUpdate: (_, _) {},
      onDragEnd: (_) {},
      isBeingDragged: false,
      isDropTarget: false,
    ),
    onSelect: selected.add,
    onOpen: opened.add,
  );

  /// A working ring never settles, so frames are counted instead.
  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
  }

  Future<void> focus(Session session) async {
    session.focusNode.requestFocus();
    await settle();
  }
}

/// What `gh pr list` prints for one request from [branch].
String _pullRequests(
  String branch, {
  int number = 482,
  bool isDraft = false,
  String? url,
  String review = '',
  List<Map<String, Object?>> checks = const [
    {'__typename': 'CheckRun', 'status': 'IN_PROGRESS'},
  ],
}) => jsonEncode([
  {
    'number': number,
    'headRefName': branch,
    'url': url ?? 'https://github.com/o/r/pull/$number',
    'isDraft': isDraft,
    'reviewDecision': review,
    'statusCheckRollup': checks,
  },
]);

void main() {
  group('the pull request line', () {
    const line = 'PR #482 · 0/1 checks';

    testWidgets('names the request of the worktree shown, over its changes', (
      tester,
    ) async {
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => _pullRequests('main'));
      final window = _Window(tester, [a], prs: prs);
      await window.open();

      await window.focus(a);

      expect(find.text(line), findsOneWidget);
    });

    testWidgets('a click opens the request in the browser', (tester) async {
      final expected = [Uri.parse('https://github.com/o/r/pull/482')];
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => _pullRequests('main'));
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text(line));
      await window.settle();

      expect(window.opened, expected);
    });

    testWidgets('an address that is not http or https is never opened', (
      tester,
    ) async {
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch(
        (folder, arguments) async =>
            _pullRequests('main', url: 'file:///etc/passwd'),
      );
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text(line));
      await window.settle();

      expect(window.opened, isEmpty);
    });

    testWidgets('is cut to one line with an ellipsis, not wrapped', (
      tester,
    ) async {
      const expected = (1, TextOverflow.ellipsis);
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => _pullRequests('main'));
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      final text = tester.widget<Text>(find.text(line));

      expect((text.maxLines, text.overflow), expected);
    });

    testWidgets('a branch with no request has no line', (tester) async {
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => '[]');
      final window = _Window(tester, [a], prs: prs);
      await window.open();

      await window.focus(a);

      expect(find.textContaining('PR #'), findsNothing);
    });

    testWidgets('with gh unavailable, one dim line says why', (tester) async {
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => throw const GhMissing());
      final window = _Window(tester, [a], prs: prs);
      await window.open();

      await window.focus(a);

      expect(find.text(prGhMissingMessage), findsOneWidget);
    });

    testWidgets('with no gh asked at all, there is no line', (tester) async {
      final a = _session('a', folder: '/one', state: 'done');
      final window = _Window(tester, [a]);
      await window.open();

      await window.focus(a);

      expect(find.textContaining('PR #'), findsNothing);
    });
  });

  group('the pull request chip', () {
    testWidgets('a click on the number opens the request, and pins nothing', (
      tester,
    ) async {
      final expected = [Uri.parse('https://github.com/o/r/pull/482')];
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => _pullRequests('main'));
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text('#482 …'));
      await window.settle();

      expect(window.opened, expected);
      expect(window.watch.isPinned, isFalse);
    });

    testWidgets('a number whose address is not a web one opens nothing', (
      tester,
    ) async {
      const expected = <Uri>[];
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch(
        (folder, arguments) async =>
            _pullRequests('main', url: 'file:///etc/passwd'),
      );
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text('#482 …'));
      await window.settle();

      expect(window.opened, expected);
    });

    testWidgets('a click beside the number still pins the worktree', (
      tester,
    ) async {
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => _pullRequests('main'));
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text('⎇ main'));
      await window.settle();

      expect(window.watch.isPinned, isTrue);
      expect(window.opened, isEmpty);
    });

    testWidgets('marks approval and a request for changes, and no other', (
      tester,
    ) async {
      const expected = ['#482 … ★', '#482 … ✎', '#482 …'];
      final seen = <String>[];
      for (final review in [
        'APPROVED',
        'CHANGES_REQUESTED',
        'REVIEW_REQUIRED',
      ]) {
        final a = _session('a', folder: '/one', state: 'done');
        final prs = PrWatch(
          (folder, arguments) async => _pullRequests('main', review: review),
        );
        final window = _Window(tester, [a], prs: prs);
        await window.open();
        await window.focus(a);
        final chip = tester.widget<Text>(find.textContaining('#482 …').first);
        seen.add(chip.textSpan!.toPlainText());
        await tester.pumpWidget(const SizedBox());
      }

      expect(seen, expected);
    });

    testWidgets('gh is asked again only once the remote branches move', (
      tester,
    ) async {
      const expected = [1, 1, 2];
      var questions = 0;
      final seen = <int>[];
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async {
        questions++;
        return '[]';
      });
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);
      seen.add(questions);

      await window.watch.refresh();
      await window.settle();
      seen.add(questions);
      window.git.remoteRefs = 'ddddddddd refs/remotes/origin/main\n';
      await window.watch.refresh();
      await window.settle();
      seen.add(questions);

      expect(seen, expected);
    });

    testWidgets('requests still show when git will not name the remote refs', (
      tester,
    ) async {
      const expected = '#482 …';
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => _pullRequests('main'));
      final git = _Git()..hidesRemoteRefs = true;
      final window = _Window(tester, [a], git: git, prs: prs);
      await window.open();

      await window.focus(a);

      expect(find.text(expected), findsOneWidget);
    });

    testWidgets('a draft request has its number dimmed', (tester) async {
      final theme = terminalThemeFor(TerminalColorScheme.dracula);
      final expected = [theme.brightBlack, theme.foreground];
      final colors = <Color?>[];
      for (final isDraft in [true, false]) {
        final a = _session('a', folder: '/one', state: 'done');
        final prs = PrWatch(
          (folder, arguments) async => _pullRequests('main', isDraft: isDraft),
        );
        final window = _Window(tester, [a], prs: prs);
        await window.open();
        await window.focus(a);
        final chip = tester.widget<Text>(find.text('#482 …'));
        colors.add((chip.textSpan! as TextSpan).children!.first.style?.color);
        await tester.pumpWidget(const SizedBox());
      }

      expect(colors, expected);
    });

    testWidgets('gh is not asked once the pane has gone, though a reading '
        'was on its way', (tester) async {
      final asked = <String>[];
      final gate = Completer<void>();
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async {
        asked.add(folder);
        return '[]';
      });
      final git = _Git()..gate = gate.future;
      final window = _Window(tester, [a], git: git, prs: prs);
      await window.open();

      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await window.settle();

      expect(asked, isEmpty);
    });

    testWidgets('shows on the worktree shown, with where its checks stand', (
      tester,
    ) async {
      const expected = '#482 …';
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => _pullRequests('main'));
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      expect(find.text(expected), findsOneWidget);
    });

    testWidgets('reads passing as a tick, failing as a cross', (tester) async {
      const expected = ['#482 ✓', '#482 ✕'];
      final seen = <String>[];
      for (final conclusion in ['SUCCESS', 'FAILURE']) {
        final a = _session('a', folder: '/one', state: 'done');
        final prs = PrWatch(
          (folder, arguments) async => _pullRequests(
            'main',
            checks: [
              {
                '__typename': 'CheckRun',
                'status': 'COMPLETED',
                'conclusion': conclusion,
              },
            ],
          ),
        );
        final window = _Window(tester, [a], prs: prs);
        await window.open();
        await window.focus(a);
        seen.add(
          [
            for (final glyph in ['✓', '✕'])
              if (find.text('#482 $glyph').evaluate().isNotEmpty) '#482 $glyph',
          ].single,
        );
        await tester.pumpWidget(const SizedBox());
      }

      expect(seen, expected);
    });

    testWidgets('a request with no checks shows its number alone', (
      tester,
    ) async {
      const expected = '#482';
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch(
        (folder, arguments) async => _pullRequests('main', checks: const []),
      );
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      expect(find.text(expected), findsOneWidget);
    });

    testWidgets('asks gh in the repository, not in a worktree', (tester) async {
      const expected = ['/one'];
      final asked = <String>[];
      final a = _session('a', folder: '/one-side', state: 'done');
      final prs = PrWatch((folder, arguments) async {
        asked.add(folder);
        return '[]';
      });
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      expect(asked.toSet().toList(), expected);
    });

    testWidgets('shows on a worktree that is not the one shown, too', (
      tester,
    ) async {
      const expected = '#9';
      final a = _session('a', folder: '/one', state: 'done');
      final b = _session('b', folder: '/one-side', state: 'done');
      final prs = PrWatch(
        (folder, arguments) async => _pullRequests('side', number: 9),
      );
      final window = _Window(tester, [a, b], prs: prs);
      await window.open();

      await window.focus(a);

      expect(find.textContaining(expected), findsOneWidget);
    });

    testWidgets('shows on each repository, each asked about on its own', (
      tester,
    ) async {
      const expectedFolders = ['/one', '/two'];
      const expectedChips = ['#1 …', '#2 …'];
      final asked = <String>[];
      final a = _session('a', folder: '/one', state: 'done');
      final b = _session('b', folder: '/two', state: 'done');
      final prs = PrWatch((folder, arguments) async {
        asked.add(folder);
        return folder == '/one'
            ? _pullRequests('main', number: 1)
            : _pullRequests('trunk', number: 2);
      });
      final window = _Window(tester, [a, b], prs: prs);
      await window.open();

      await window.focus(a);

      expect(asked.toSet().toList()..sort(), expectedFolders);
      expect([
        for (final number in expectedChips)
          if (find.text(number).evaluate().length == 1) number,
      ], expectedChips);
    });

    testWidgets('a folded worktree with a request shows its chip once opened', (
      tester,
    ) async {
      const expected = '#3';
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch(
        (folder, arguments) async => _pullRequests('idle', number: 3),
      );
      final window = _Window(tester, [a], prs: prs);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text('▸ 2 more worktrees'));
      await window.settle();

      expect(find.textContaining(expected), findsOneWidget);
    });

    testWidgets('a branch with no request shows no chip', (tester) async {
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => '[]');
      final window = _Window(tester, [a], prs: prs);
      await window.open();

      await window.focus(a);

      expect(find.textContaining('#'), findsNothing);
    });

    testWidgets('with gh unavailable the row reads as it did, no chip', (
      tester,
    ) async {
      final a = _session('a', folder: '/one', state: 'done');
      final prs = PrWatch((folder, arguments) async => throw const GhMissing());
      final window = _Window(tester, [a], prs: prs);
      await window.open();

      await window.focus(a);

      expect(find.textContaining('#'), findsNothing);
      expect(find.text('⎇ main'), findsOneWidget);
    });
  });

  group('which worktree is shown', () {
    testWidgets('follows the focused terminal', (tester) async {
      const expected = ['/one', '/two'];
      final a = _session('a', folder: '/one/lib', state: 'done');
      final b = _session('b', folder: '/two', state: 'done');
      final window = _Window(tester, [a, b]);
      await window.open();

      await window.focus(a);
      final first = window.watch.treePath;
      await window.focus(b);

      expect([first, window.watch.treePath], expected);
    });

    testWidgets('Working shows the agent at work, not the focused one', (
      tester,
    ) async {
      const expected = '/two';
      final a = _session('a', folder: '/one', state: 'done');
      final b = _session('b', folder: '/two', state: 'working');
      final window = _Window(tester, [a, b]);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text('◎ Following'));
      await window.settle();

      expect(window.watch.treePath, expected);
      expect(find.text('▶ Working'), findsOneWidget);
    });

    testWidgets('Working moves on when that agent stops', (tester) async {
      const expected = '/one';
      final a = _session('a', folder: '/one', state: 'working');
      final b = _session('b', folder: '/two');
      final window = _Window(tester, [a, b]);
      await window.open();
      window.watch.toggleFollow();
      _report(b, 'working');
      _report(a, 'done');
      _report(a, 'working');
      _report(b, 'done');
      await window.settle();

      expect(window.watch.treePath, expected);
    });

    testWidgets('Working moves on when that agent leaves the window', (
      tester,
    ) async {
      const expected = '/two';
      final a = _session('a', folder: '/one', state: 'working');
      final b = _session('b', folder: '/two');
      final window = _Window(tester, [a, b]);
      await window.open();
      window.watch.toggleFollow();
      _report(b, 'working');

      window.sessions.value = [b];
      await window.settle();

      expect(window.watch.treePath, expected);
    });

    testWidgets('a clicked worktree stays through a change of focus', (
      tester,
    ) async {
      const expected = '/one-side';
      final a = _session('a', folder: '/one', state: 'done');
      final b = _session('b', folder: '/one-side', state: 'done');
      final window = _Window(tester, [a, b]);
      await window.open();
      await window.focus(b);

      await tester.tap(find.text('⎇ side'));
      await window.focus(a);

      expect(window.watch.treePath, expected);
      expect(find.text('◆ Pinned'), findsOneWidget);
    });

    testWidgets('clicking Pinned goes back to the mode before it', (
      tester,
    ) async {
      const expected = 'Working';
      final a = _session('a', folder: '/one', state: 'done');
      final window = _Window(tester, [a]);
      await window.open();
      window.watch
        ..toggleFollow()
        ..pin('/one');
      await window.settle();

      await tester.tap(find.text('◆ Pinned'));
      await window.settle();

      expect(find.text('▶ $expected'), findsOneWidget);
    });
  });

  testWidgets('an agent that moves to another worktree takes the pane along', (
    tester,
  ) async {
    const expected = ['/one', '/one-side'];
    final a = _session('a', folder: '/one', state: 'working');
    addTearDown(a.reportedFolder.clear);
    final window = _Window(tester, [a]);
    await window.open();
    await window.focus(a);
    final before = window.watch.treePath;

    a.reportedFolder.file.writeAsStringSync('/one-side/lib');
    await tester.pump(gitBusyInterval);
    await window.settle();

    expect([before, window.watch.treePath], expected);
  });

  group('the list', () {
    testWidgets('counts idle worktrees on one line until clicked', (
      tester,
    ) async {
      const expected = (before: 0, after: 1);
      final a = _session('a', folder: '/one', state: 'done');
      final window = _Window(tester, [a]);
      await window.open();
      await window.focus(a);

      final before = find.text('⎇ idle').evaluate().length;
      await tester.tap(find.text('▸ 2 more worktrees'));
      await window.settle();

      expect((
        before: before,
        after: find.text('⎇ idle').evaluate().length,
      ), expected);
    });

    testWidgets('shows agents sharing a worktree under one entry', (
      tester,
    ) async {
      const expected = (trees: 1, agents: 2);
      final a = _session('a', folder: '/one', state: 'done');
      final b = _session('b', folder: '/one/lib', state: 'done');
      final window = _Window(tester, [a, b]);
      await window.open();

      expect((
        trees: find.text('⎇ main').evaluate().length,
        agents: find.textContaining('agent ').evaluate().length,
      ), expected);
    });

    testWidgets('a double click on an agent asks for its pane', (tester) async {
      const expected = ['b'];
      final a = _session('a', folder: '/one', state: 'done');
      final b = _session('b', folder: '/one', state: 'done');
      final window = _Window(tester, [a, b]);
      await window.open();

      await tester.tap(find.text('agent b'));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(find.text('agent b'));
      await tester.pump(kDoubleTapMinTime);

      expect(window.selected, expected);
      expect(window.watch.isPinned, false);
    });

    testWidgets('a click leaves the keyboard focus where it was', (
      tester,
    ) async {
      const expected = (terminal: true, requests: 0);
      final a = _session('a', folder: '/one', state: 'done');
      final window = _Window(tester, [a]);
      await window.open();
      await window.focus(a);

      await tester.tap(find.text('⎇ main'));
      await window.settle();

      expect((
        terminal: a.focusNode.hasFocus,
        requests: window.focusRequests,
      ), expected);
    });
  });

  group('the changes', () {
    testWidgets('are listed with their lines, an untracked one as new', (
      tester,
    ) async {
      const expected = ['2 files ', '+1,204 −7', 'new'];
      final a = _session('a', folder: '/one', state: 'done');
      final window = _Window(tester, [a]);
      await window.open();
      await window.focus(a);

      for (final text in expected) {
        expect(find.text(text), findsWidgets, reason: text);
      }
    });

    testWidgets('past ten fold into one line, until it is clicked', (
      tester,
    ) async {
      const expected = (before: 0, after: 1);
      final a = _session('a', folder: '/one', state: 'done');
      final git = _Git()
        ..statuses['/one'] = [for (var i = 0; i < 12; i++) '? file$i.txt'];
      final window = _Window(tester, [a], git: git);
      await window.open();
      await window.focus(a);

      final before = find.text('file11.txt').evaluate().length;
      await tester.tap(find.text('▸ 2 more files'));
      await window.settle();

      expect((
        before: before,
        after: find.text('file11.txt').evaluate().length,
      ), expected);
      expect(find.text('▾ Show fewer'), findsOneWidget);
    });

    testWidgets('a clean worktree says so', (tester) async {
      const expected = 'Working tree clean';
      final b = _session('b', folder: '/two', state: 'done');
      final window = _Window(tester, [b]);
      await window.open();
      await window.focus(b);

      expect(find.text(expected), findsOneWidget);
    });
  });

  group('the commits', () {
    testWidgets('are listed newest first, the one checked out marked', (
      tester,
    ) async {
      const expected = ['Merge the side', 'On the side', 'First'];
      final a = _session('a', folder: '/one', state: 'done');
      final window = _Window(tester, [a]);
      await window.open();
      await window.focus(a);

      final heights = [
        for (final subject in expected)
          tester.getTopLeft(find.textContaining(subject)).dy,
      ];
      expect(heights, [...heights]..sort());
      expect(find.text('HEAD'), findsOneWidget);
    });

    testWidgets('a repository with none says so', (tester) async {
      const expected = 'No commits yet';
      final a = _session('a', folder: '/one', state: 'done');
      final window = _Window(tester, [a], git: _Git()..commits = '');
      await window.open();
      await window.focus(a);

      expect(find.text(expected), findsOneWidget);
    });
  });

  group('with nothing to show, it says why', () {
    Future<void> expectMessage(
      WidgetTester tester,
      String expected, {
      String? folder,
      bool isFocused = true,
      bool isMissing = false,
    }) async {
      final session = _session('a', folder: folder);
      final window = _Window(tester, [
        session,
      ], git: _Git()..isMissing = isMissing);
      await window.open();
      if (isFocused) await window.focus(session);

      expect(find.textContaining(expected), findsOneWidget);
    }

    testWidgets('no session', (tester) async {
      await expectMessage(tester, 'No session linked yet.', isFocused: false);
    });

    testWidgets('a folder outside any repository', (tester) async {
      await expectMessage(tester, 'No git history here.', folder: '/else');
    });

    testWidgets('a shell that announces no folder', (tester) async {
      await expectMessage(tester, 'Folder unknown.');
    });

    testWidgets('git refusing for a reason of its own', (tester) async {
      const expected = 'fatal: detected dubious ownership';
      final a = _session('a', folder: '/one');
      final window = _Window(tester, [
        a,
      ], git: _Git()..fault = const GitRefused(expected));
      await window.open();
      await window.focus(a);

      expect(find.textContaining(expected), findsOneWidget);
    });

    testWidgets('no git installed', (tester) async {
      await expectMessage(
        tester,
        'Git not found.',
        folder: '/one',
        isMissing: true,
      );
    });
  });

  testWidgets('the longest names fit a narrow pane', (tester) async {
    const expected = null;
    final long = 'Positionszuordnungskonflikt-' * 4;
    final a = _session('a', folder: '/one', state: 'blocked')
      ..manualName.value = long;
    final git = _Git()
      ..statuses['/one'] = [
        '# branch.ab +120400 -337700',
        '1 .M N... 1 1 1 a b $long/$long/$long.dart',
      ]
      ..commits =
          'aaaaaaaaa\x1f\x1fHEAD -> $long, tag: $long, origin/$long'
          '\x1f$long\x00';
    final window = _Window(tester, [a], git: git);

    await window.open();
    await window.focus(a);

    expect(tester.takeException(), expected);
  });

  testWidgets('a sliver of a pane still draws', (tester) async {
    const expected = null;
    final a = _session('a', folder: '/one', state: 'blocked');
    final window = _Window(tester, [a], width: 60);

    await window.open();
    await window.focus(a);

    expect(tester.takeException(), expected);
  });

  testWidgets('a fault in one reading does not end the readings', (
    tester,
  ) async {
    const expected = true;
    final a = _session('a', folder: '/one', state: 'working');
    final window = _Window(tester, [a]);
    await window.open();
    window.git.fault = const FormatException('odd');
    await expectLater(window.watch.refresh(), throwsFormatException);
    window.git
      ..fault = null
      ..asked.clear();

    await tester.pump(gitBusyInterval);
    await window.settle();

    expect(window.git.asked.isNotEmpty, expected);
  });

  testWidgets('git is left alone while the app is hidden', (tester) async {
    const expected = (hidden: 0, isReadAgain: true);
    final a = _session('a', folder: '/one', state: 'working');
    final window = _Window(tester, [a]);
    await window.open();
    void become(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);

    become(AppLifecycleState.inactive);
    become(AppLifecycleState.hidden);
    await window.settle();
    window.git.asked.clear();
    await tester.pump(gitIdleInterval * 2);
    final hidden = window.git.asked.length;
    become(AppLifecycleState.inactive);
    become(AppLifecycleState.resumed);
    await window.settle();

    expect((
      hidden: hidden,
      isReadAgain: window.git.asked.isNotEmpty,
    ), expected);
  });

  testWidgets('git is left alone once the pane is closed', (tester) async {
    const expected = 0;
    final a = _session('a', folder: '/one', state: 'working');
    final window = _Window(tester, [a]);
    await window.open();

    await tester.pumpWidget(const SizedBox());
    await window.settle();
    window.git.asked.clear();
    await tester.pump(gitIdleInterval * 2);

    expect(window.git.asked.length, expected);
  });

  testWidgets('while an agent works, git is asked again', (tester) async {
    const expected = true;
    final a = _session('a', folder: '/one', state: 'working');
    final window = _Window(tester, [a]);
    await window.open();
    window.git.asked.clear();

    await tester.pump(gitBusyInterval);
    await window.settle();

    expect(window.git.asked.isNotEmpty, expected);
  });

  testWidgets('its menu offers every edge but the one it is on', (
    tester,
  ) async {
    const expected = [DockEdge.left];
    final window = _Window(tester, []);
    await window.open();

    await tester.tap(find.text(GitPaneView.title));
    await tester.pumpAndSettle();
    final right = find.text('Move to Right').evaluate().length;
    await tester.tap(find.text('Move to Left'));
    await tester.pumpAndSettle();

    expect(window.moves, expected);
    expect(right, 0);
  });
}
