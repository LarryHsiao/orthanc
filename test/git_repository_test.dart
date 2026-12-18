import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/git_command.dart';
import 'package:orthanc/git_report.dart';
import 'package:orthanc/git_repository.dart';
import 'package:orthanc/git_view.dart';
import 'package:path/path.dart' as p;

/// A real repository, so what is parsed is what git really prints.
void main() {
  late Directory root;
  late String repo;

  Future<void> git(List<String> arguments) async {
    final result = await Process.run('git', [
      '-c',
      'user.name=t',
      '-c',
      'user.email=t@example.com',
      '-c',
      'commit.gpgsign=false',
      '-C',
      repo,
      ...arguments,
    ]);
    if (result.exitCode != 0) fail('git $arguments: ${result.stderr}');
  }

  void write(String name, String text) =>
      File(p.join(repo, name)).writeAsStringSync(text);

  setUp(() async {
    root = Directory.systemTemp.createTempSync('orthanc-git-test-');
    repo = p.join(root.resolveSymbolicLinksSync(), 'kept');
    Directory(p.join(repo, 'sub')).createSync(recursive: true);
    await git(['init', '-q', '-b', 'main']);
    write('kept.txt', 'one\ntwo\n');
    write('moved.txt', 'the same five\nlines of\ntext as\nbefore it\nmoved\n');
    await git(['add', '.']);
    await git(['commit', '-q', '-m', 'first']);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('a folder inside a worktree is placed in that worktree', () async {
    const expected = (name: 'kept', tree: 'kept', branches: ['main', 'side']);
    await git(['worktree', 'add', '-q', '-b', 'side', p.join('..', 'side')]);

    final place = await gitPlaceOf(p.join(repo, 'sub'), runGit);

    expect(
      (
        name: place.repository.name,
        tree: p.basename(place.treePath),
        branches: [for (final tree in place.repository.trees) tree.branch!],
      ).toString(),
      expected.toString(),
    );
  });

  test(
    'a worktree path is listed exactly as the folder in it reports',
    () async {
      const expected = true;
      await git(['worktree', 'add', '-q', '-b', 'side', p.join('..', 'side')]);

      final place = await gitPlaceOf(p.join(repo, '..', 'side'), runGit);

      expect(
        place.repository.trees.any((tree) => tree.path == place.treePath),
        expected,
      );
    },
  );

  test('reads what is changed, staged or not, with its lines', () async {
    const expected = {
      'kept.txt': (GitChangeKind.modified, (added: 1, removed: 1)),
      'renamed.txt': (GitChangeKind.renamed, (added: 0, removed: 0)),
      '新檔案.txt': (GitChangeKind.untracked, null),
    };
    write('kept.txt', 'one\n2\n');
    await git(['mv', 'moved.txt', 'renamed.txt']);
    write('新檔案.txt', 'new\n');

    final status = await gitStatusOf(repo, runGit);
    final counts = await gitLineCountsOf(repo, runGit);

    expect({
      for (final change in status.changes)
        change.path: (change.kind, counts[change.path]),
    }, expected);
  });

  test('a repository with no commit yet lists files without counts', () async {
    const expected = (changes: ['a.txt'], counts: 0, commits: 0);
    final fresh = Directory(p.join(root.path, 'fresh'))..createSync();
    await Process.run('git', ['-C', fresh.path, 'init', '-q']);
    File(p.join(fresh.path, 'a.txt')).writeAsStringSync('a\n');

    final status = await gitStatusOf(fresh.path, runGit);
    final counts = await gitLineCountsOf(fresh.path, runGit);
    final commits = await gitCommitsOf(fresh.path, runGit);

    expect(
      (
        changes: [for (final change in status.changes) change.path],
        counts: counts.length,
        commits: commits?.length,
      ).toString(),
      expected.toString(),
    );
  });

  test('commits are the branch\'s own and the main branch\'s', () async {
    const expected = {'on main', 'on side', 'first'};
    await git(['switch', '-q', '-c', 'side']);
    await git(['commit', '-q', '--allow-empty', '-m', 'on side']);
    await git(['switch', '-q', 'main']);
    await git(['commit', '-q', '--allow-empty', '-m', 'on main']);
    await git(['switch', '-q', 'side']);
    await git(['branch', 'other', 'main']);

    final commits = await gitCommitsOf(repo, runGit);

    expect({for (final commit in commits!) commit.subject}, expected);
    expect(commits.where((commit) => commit.isHead).length, 1);
  });

  test('a main branch far ahead does not crowd out the one shown', () async {
    const expected = ['only mine'];
    Future<String> farAhead(String folder, List<String> arguments) async {
      if (arguments.first == 'for-each-ref') return 'refs/heads/main\x00\n';
      if (arguments.contains('refs/heads/main')) {
        return 'bbb\x1f\x1fmain\x1ffar ahead\x00';
      }
      return 'aaa\x1f\x1fHEAD -> side\x1fonly mine\x00';
    }

    final commits = await gitCommitsOf(repo, farAhead);

    expect([for (final commit in commits!) commit.subject], expected);
  });

  test('a folder outside any repository says so', () async {
    const expected = true;
    final outside = Directory(p.join(root.path, 'outside'))..createSync();

    Object? failure;
    try {
      await gitPlaceOf(outside.path, runGit);
    } on GitFailure catch (caught) {
      failure = caught;
    }

    expect(failure is GitRefused && failure.isOutsideRepository, expected);
  });

  test('a pinned worktree git is too slow to read is not lost', () async {
    const expected = false;

    final view = await readGitView(
      folders: const {},
      subject: null,
      pinned: repo,
      run: (_, _) async => throw const GitRefused('git took too long'),
    );

    expect(view.isPinLost, expected);
  });

  test('commits git would not read are not passed off as none', () async {
    const List<GitCommit>? expected = null;

    final commits = await gitCommitsOf(
      repo,
      (_, _) async => throw const GitRefused('git took too long'),
    );

    expect(commits, expected);
  });

  test('a pinned worktree that has been removed is reported lost', () async {
    const expected = true;

    final view = await readGitView(
      folders: {'1': repo},
      subject: '1',
      pinned: p.join(root.path, 'removed'),
      run: runGit,
    );

    expect(view.isPinLost, expected);
  });
}
