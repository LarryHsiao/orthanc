import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/git_report.dart';

String _entries(List<String> entries) => entries.map((e) => '$e\x00').join();

void main() {
  group('parseGitStatus', () {
    test('reads how far the branch is from its upstream', () {
      const expected = (ahead: 2, behind: 5);

      final status = parseGitStatus(
        _entries([
          '# branch.oid abc',
          '# branch.head main',
          '# branch.ab +2 -5',
        ]),
      );

      expect((ahead: status.ahead, behind: status.behind), expected);
    });

    test('a branch with no upstream is neither ahead nor behind', () {
      const expected = (ahead: 0, behind: 0);

      final status = parseGitStatus(_entries(['# branch.head main']));

      expect((ahead: status.ahead, behind: status.behind), expected);
    });

    test('reads each kind of change, spaces in its path and all', () {
      const expected = [
        (GitChangeKind.modified, 'lib/a b.dart'),
        (GitChangeKind.added, 'new.dart'),
        (GitChangeKind.deleted, 'gone.dart'),
        (GitChangeKind.renamed, 'after.dart'),
        (GitChangeKind.conflicted, 'both.dart'),
        (GitChangeKind.untracked, 'loose notes.txt'),
      ];

      final status = parseGitStatus(
        _entries([
          '1 .M N... 100644 100644 100644 aa bb lib/a b.dart',
          '1 A. N... 000000 100644 100644 00 bb new.dart',
          '1 D. N... 100644 000000 000000 aa 00 gone.dart',
          '2 R. N... 100644 100644 100644 aa bb R100 after.dart',
          'before.dart',
          'u UU N... 100644 100644 100644 100644 aa bb cc both.dart',
          '? loose notes.txt',
        ]),
      );

      expect([for (final c in status.changes) (c.kind, c.path)], expected);
    });
  });

  group('parseLineCounts', () {
    test('counts by path, a rename under its new name', () {
      const expected = {
        'a.dart': (added: 3, removed: 1),
        'after.dart': (added: 2, removed: 0),
      };

      final counts = parseLineCounts(
        _entries(['3\t1\ta.dart', '2\t0\t', 'before.dart', 'after.dart']),
      );

      expect(counts, expected);
    });

    test('leaves out a binary file, which has no lines', () {
      const expected = <String, GitLineCount>{};

      expect(parseLineCounts(_entries(['-\t-\tlogo.png'])), expected);
    });
  });

  group('parseWorktrees', () {
    test('lists them in order, main first', () {
      const expected = (
        main: '/r',
        trees: [('/r', 'master'), ('/r/w t', 'detached at 6d0c921')],
      );

      final found = parseWorktrees(
        'worktree /r\nHEAD aaa\nbranch refs/heads/master\n\n'
        'worktree /r/w t\nHEAD 6d0c921abcdef\ndetached\n\n',
      );

      expect(
        (
          main: found.mainPath,
          trees: [for (final t in found.trees) (t.path, t.label)],
        ).toString(),
        expected.toString(),
      );
    });

    test('leaves out a bare entry and one whose folder is gone', () {
      const expected = ['/w'];

      final found = parseWorktrees(
        'worktree /r.git\nbare\n\n'
        'worktree /gone\nHEAD bbb\nbranch refs/heads/b\nprunable gitdir\n\n'
        'worktree /w\nHEAD aaa\nbranch refs/heads/a\n\n',
      );

      expect([for (final t in found.trees) t.path], expected);
    });
  });

  group('parseGitLog', () {
    test('reads the commit, its parents, its names and its message', () {
      const expected = (
        sha: 'aaa',
        parents: ['bbb', 'ccc'],
        isHead: true,
        names: ['feat/x', 'v1.2', 'origin/feat/x'],
        subject: "Merge branch 'y'",
      );

      final commit = parseGitLog(
        'aaa\x1fbbb ccc\x1fHEAD -> feat/x, tag: v1.2, origin/feat/x, '
        "origin/HEAD\x1fMerge branch 'y'\x00",
      ).single;

      expect(
        (
          sha: commit.sha,
          parents: commit.parents,
          isHead: commit.isHead,
          names: commit.names,
          subject: commit.subject,
        ).toString(),
        expected.toString(),
      );
    });

    test('a first commit has no parents, and may have no names', () {
      const expected = (parents: 0, names: 0, isHead: false);

      final commit = parseGitLog('aaa\x1f\x1f\x1ffirst\x00').single;

      expect((
        parents: commit.parents.length,
        names: commit.names.length,
        isHead: commit.isHead,
      ), expected);
    });
  });

  group('parseMainRef', () {
    for (final (name, output, expected) in [
      (
        'the local copy of the branch origin points to',
        'refs/heads/develop\x00\nrefs/heads/main\x00\n'
            'refs/remotes/origin/HEAD\x00refs/remotes/origin/develop\n',
        'refs/heads/develop',
      ),
      (
        "origin's own when there is no local copy",
        'refs/heads/x\x00\n'
            'refs/remotes/origin/HEAD\x00refs/remotes/origin/main\n',
        'refs/remotes/origin/main',
      ),
      (
        'main ahead of master with no origin',
        'refs/heads/main\x00\nrefs/heads/master\x00\n',
        'refs/heads/main',
      ),
      (
        'master when that is all there is',
        'refs/heads/master\x00\n',
        'refs/heads/master',
      ),
      ('none when nothing tells', 'refs/heads/x\x00\n', null),
    ]) {
      test('is $name', () {
        expect(parseMainRef(output), expected);
      });
    }
  });
}
