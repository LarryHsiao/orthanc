import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/git_graph.dart';
import 'package:orthanc/git_report.dart';

GitCommit _commit(String sha, [List<String> parents = const []]) => GitCommit(
  sha: sha,
  parents: parents,
  isHead: false,
  names: const [],
  subject: sha,
);

/// Each row as `lane: from>to from>to`.
List<String> _drawn(List<GitCommit> commits) => [
  for (final row in gitGraph(commits))
    '${row.lane}: ${[for (final l in row.links) '${l.from}>${l.to}'].join(' ')}'
        .trimRight(),
];

void main() {
  test('a straight history keeps to one lane and ends at its root', () {
    const expected = ['0: 0>0', '0: 0>0', '0:'];

    final drawn = _drawn([
      _commit('c', ['b']),
      _commit('b', ['a']),
      _commit('a'),
    ]);

    expect(drawn, expected);
  });

  test('a merge opens a lane for its branch, which comes back in', () {
    const expected = ['0: 0>0 0>1', '1: 0>0 1>0', '0:'];

    final drawn = _drawn([
      _commit('merge', ['base', 'side']),
      _commit('side', ['base']),
      _commit('base'),
    ]);

    expect(drawn, expected);
  });

  test('two branch tips stand side by side until they meet', () {
    const expected = ['0: 0>0', '1: 0>0 1>0', '0:'];

    final drawn = _drawn([
      _commit('mine', ['base']),
      _commit('main', ['base']),
      _commit('base'),
    ]);

    expect(drawn, expected);
  });

  test('a lane whose branch has ended is used again', () {
    const expected = 2;

    final rows = gitGraph([
      _commit('m2', ['m1', 's2']),
      _commit('s2', ['m1']),
      _commit('m1', ['root', 's1']),
      _commit('s1', ['root']),
      _commit('root'),
    ]);

    expect(gitGraphWidth(rows), expected);
  });

  test('a merge of three branches opens a lane for each', () {
    const expected = '0: 0>0 0>1 0>2';

    final drawn = _drawn([
      _commit('merge', ['base', 'x', 'y']),
      _commit('x', ['base']),
      _commit('y', ['base']),
      _commit('base'),
    ]);

    expect(drawn.first, expected);
  });

  test('a history cut short runs on off the bottom', () {
    const expected = ['0: 0>0'];

    expect(
      _drawn([
        _commit('b', ['older']),
      ]),
      expected,
    );
  });

  test('no commits take no lanes', () {
    const expected = 0;

    expect(gitGraphWidth(gitGraph(const [])), expected);
  });
}
