import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'git_graph.dart';
import 'git_report.dart';
import 'git_text.dart';

/// The commits of the worktree shown, one to a row, with the lines that join
/// each to its parents drawn down the left.
class GitCommitList extends StatelessWidget {
  const GitCommitList({super.key, required this.rows, required this.theme});

  static const _rowHeight = 20.0;
  static const _laneWidth = 12.0;

  /// Past this many lanes the lines run out of sight, so that the messages
  /// keep their room.
  static const _mostLanes = 8;

  /// How many names a commit shows beside `HEAD` before counting the rest.
  static const _mostNames = 1;
  static const _nameWidth = 70.0;

  final List<GitGraphRow> rows;
  final TerminalTheme theme;

  GitText get _text => GitText(theme);

  @override
  Widget build(BuildContext context) {
    final lanes = math.min(gitGraphWidth(rows), _mostLanes);
    return SliverFixedExtentList.builder(
      itemExtent: _rowHeight,
      itemCount: rows.length,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(left: 4, right: 8),
        child: Row(
          children: [
            ClipRect(
              child: CustomPaint(
                size: Size(lanes * _laneWidth, _rowHeight),
                painter: _GraphPainter(
                  row: rows[index],
                  above: index == 0 ? const [] : rows[index - 1].links,
                  theme: theme,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(child: _commit(rows[index].commit)),
          ],
        ),
      ),
    );
  }

  Widget _commit(GitCommit commit) => Tooltip(
    message: [commit.subject, ...commit.names].join('\n'),
    child: Row(
      children: [
        Text(shortSha(commit.sha), style: _text.code(theme.brightBlack)),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                ..._badges(commit),
                TextSpan(text: commit.subject),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text.plain,
          ),
        ),
      ],
    ),
  );

  /// Ahead of the message and in the same line of text, so the message has
  /// all the room they leave.
  Iterable<InlineSpan> _badges(GitCommit commit) sync* {
    if (commit.isHead) yield _badge('HEAD', isHead: true);
    yield* commit.names.take(_mostNames).map(_badge);
    final rest = commit.names.length - _mostNames;
    if (rest > 0) yield _badge('+$rest');
  }

  InlineSpan _badge(String name, {bool isHead = false}) => WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Container(
      constraints: const BoxConstraints(maxWidth: _nameWidth),
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isHead ? theme.blue : null,
        border: Border.all(color: theme.blue),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _text.plain.copyWith(
          fontSize: 9,
          color: isHead ? theme.background : null,
        ),
      ),
    ),
  );
}

/// One row's share of the graph: its dot, the lower half of the lines that
/// leave it, and the upper half of those that reach it.
class _GraphPainter extends CustomPainter {
  const _GraphPainter({
    required this.row,
    required this.above,
    required this.theme,
  });

  static const _dotRadius = 3.2;
  static const _lineWidth = 1.5;

  final GitGraphRow row;

  /// The lines that left the row above.
  final List<GitLink> above;
  final TerminalTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final middle = size.height / 2;
    for (final link in above) {
      _line(canvas, link, middle - size.height, size.height);
    }
    for (final link in row.links) {
      _line(canvas, link, middle, size.height);
    }
    canvas.drawCircle(
      Offset(_x(row.lane), middle),
      _dotRadius,
      Paint()..color = _colorOf(row.lane),
    );
  }

  /// Draws [link] from the middle of the row at [top] to that of the next.
  void _line(Canvas canvas, GitLink link, double top, double height) {
    final (from, to) = (_x(link.from), _x(link.to));
    final bend = top + height / 2;
    final path = Path()
      ..moveTo(from, top)
      ..cubicTo(from, bend, to, bend, to, top + height);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _lineWidth
        ..color = _colorOf(math.max(link.from, link.to)),
    );
  }

  static double _x(int lane) => (lane + 0.5) * GitCommitList._laneWidth;

  Color _colorOf(int lane) {
    final colors = [
      theme.blue,
      theme.magenta,
      theme.cyan,
      theme.yellow,
      theme.green,
      theme.red,
    ];
    return colors[lane % colors.length];
  }

  @override
  bool shouldRepaint(_GraphPainter old) =>
      old.row != row || old.above != above || old.theme != theme;
}
