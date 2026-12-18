import 'git_report.dart';

/// One line of the graph, from a commit's row to the row beneath it.
typedef GitLink = ({int from, int to});

/// A commit's place in the graph: the lane its dot is in, and the lines that
/// leave its row for the next.
class GitGraphRow {
  const GitGraphRow({
    required this.commit,
    required this.lane,
    required this.links,
  });

  final GitCommit commit;
  final int lane;
  final List<GitLink> links;
}

/// Lays [commits] out in lanes, newest first, as git lists them: every child
/// ahead of its parents.
///
/// A lane is a line on its way down to one commit. A commit sits in the
/// first lane waiting for it, or opens one when none is — a branch's tip.
/// Its first parent carries on in its lane, and each other parent takes the
/// lane already waiting for that commit, or the first free one. Lines still
/// waiting at the last row run on off the bottom, since history does.
List<GitGraphRow> gitGraph(List<GitCommit> commits) {
  final lanes = <String?>[];
  final rows = <GitGraphRow>[];
  for (final (index, commit) in commits.indexed) {
    final lane = _laneFor(commit.sha, lanes);
    final before = [
      for (final awaited in lanes) awaited == commit.sha ? null : awaited,
    ];
    lanes.setAll(0, before);
    final opened = _awaitParents(commit, lane, lanes);
    final next = index + 1 < commits.length ? commits[index + 1].sha : null;
    final links = [
      for (final (at, awaited) in before.indexed)
        if (awaited != null) (from: at, to: _laneBelow(at, next, lanes)),
      for (final at in opened) (from: lane, to: _laneBelow(at, next, lanes)),
    ];
    rows.add(GitGraphRow(commit: commit, lane: lane, links: links));
  }
  return rows;
}

/// Where the line in lane [at] is one row down. Every lane waiting for the
/// [next] commit comes together in the first of them, where its dot will be.
int _laneBelow(int at, String? next, List<String?> lanes) =>
    next != null && lanes[at] == next ? lanes.indexOf(next) : at;

/// The lane [sha] is awaited in, or else a free one.
int _laneFor(String sha, List<String?> lanes) {
  final awaited = lanes.indexOf(sha);
  return awaited >= 0 ? awaited : _freeLane(lanes);
}

int _freeLane(List<String?> lanes) {
  final free = lanes.indexOf(null);
  if (free >= 0) return free;
  lanes.add(null);
  return lanes.length - 1;
}

/// Sets [lanes] waiting for each of [commit]'s parents, and returns the lanes
/// they wait in.
List<int> _awaitParents(GitCommit commit, int lane, List<String?> lanes) {
  final taken = <int>[];
  for (final (order, parent) in commit.parents.indexed) {
    var at = lanes.indexOf(parent);
    if (at < 0) at = order == 0 ? lane : _freeLane(lanes);
    lanes[at] = parent;
    taken.add(at);
  }
  return taken;
}

/// How many lanes [rows] take up.
int gitGraphWidth(List<GitGraphRow> rows) {
  var widest = 0;
  for (final row in rows) {
    for (final lane in [
      row.lane,
      for (final link in row.links) ...[link.from, link.to],
    ]) {
      if (lane >= widest) widest = lane + 1;
    }
  }
  return widest;
}
