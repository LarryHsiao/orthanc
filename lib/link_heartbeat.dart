import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A heartbeat monitor: one ECG trace per session, its rhythm set by the
/// session's state, and a clean spike for each answer it finishes.
class Heartbeat implements LinkDisplay {
  Heartbeat({Random? random}) : _random = random ?? Random();

  /// How many points a trace gains each second — its sweep speed, one
  /// pixel a point.
  static const samplesPerSecond = 70;

  /// The longest trace kept: wider than any pane will be drawn.
  static const traceCapacity = 1024;

  static const _labelInset = 6.0;
  static const _labelWidth = 112.0;
  static const _labelFontSize = 10.0;
  static const _labelAlpha = .8;

  /// The gap between the name column and the traces.
  static const _labelGap = 10.0;
  static const _traceStart = _labelInset + _labelWidth + _labelGap;
  static const _traceEndInset = 10.0;
  static const _gridSpacing = 20.0;
  static const _gridTint = .1;

  static const _strokeWidth = 1.1;
  static const _strokeAlpha = .9;

  /// A finished session's trace is drawn fainter: it has nothing to say.
  static const _restingStrokeAlpha = .55;
  static const _headRadius = 1.6;
  static const _glowRadius = 4.8;
  static const _glowAlpha = .35;
  static const _glowBlur = 3.0;

  /// The share of each second a blocked session's head shows.
  static const _blinkOn = .55;

  // The rhythms, in seconds and in shares of a row's swing.
  static const _beatWidth = .04;
  static const _workingPeriod = .9;
  static const _workingDip = -.3;
  static const _workingNoise = .12;
  static const _restingPeriod = 1.4;
  static const _restingDip = -.22;
  static const _joltChance = .15;
  static const _joltSize = 1.1;
  static const _tremorSize = .1;

  /// The answer's spike, each point held for two samples.
  static const _spike = [.15, .15, .3, .3, -1.0, -1.0, 1.0, 1.0, -.35, -.35];

  /// How far a trace swings, as a share of its row's height.
  static const _amplitude = .42;

  final Random _random;
  final _traces = <String, _Trace>{};
  double _clock = 0;
  double _due = 0;

  /// The members in the order they were last synced.
  List<LinkMember> get members => [for (final t in _traces.values) t.member];

  /// The points of session [id]'s trace, oldest first.
  @visibleForTesting
  List<double> trace(String id) => List.unmodifiable(_traces[id]!.samples);

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_traces);
    _traces.clear();
    for (final member in members) {
      _traces[member.id] =
          (kept.remove(member.id) ?? _Trace(_random.nextDouble()))
            ..member = member;
    }
    for (final gone in kept.values) {
      gone.dispose();
    }
  }

  @override
  void dispose() {
    for (final trace in _traces.values) {
      trace.dispose();
    }
    _traces.clear();
  }

  @override
  void hover(String? id) {}

  @override
  void answer(String id) => _traces[id]?.pending.addAll(_spike);

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    _due += seconds * samplesPerSecond;
    final count = min(_due.floor(), traceCapacity);
    _due -= _due.floor();
    for (final trace in _traces.values) {
      for (var k = 0; k < count; k++) {
        trace.beat += 1 / samplesPerSecond;
        trace.samples
          ..removeFirst()
          ..addLast(_next(trace));
      }
    }
  }

  double _next(_Trace trace) {
    if (trace.pending.isNotEmpty) return trace.pending.removeFirst();
    return switch (trace.member.state) {
      ProgramState.working => _working(trace.beat),
      ProgramState.done =>
        trace.beat % _restingPeriod < _beatWidth ? _restingDip : 0,
      ProgramState.error => _fibrillation(),
      ProgramState.idle || ProgramState.blocked => 0,
    };
  }

  /// A quick, slightly noisy pulse: the program is busy.
  double _working(double beat) {
    final noise = (_random.nextDouble() - .5) * _workingNoise;
    return beat % _workingPeriod < _beatWidth ? noise + _workingDip : noise;
  }

  /// Ragged, with no rhythm at all: the program failed.
  double _fibrillation() {
    final jolt = _random.nextDouble() < _joltChance;
    return (_random.nextDouble() - .5) * (jolt ? _joltSize : _tremorSize);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);
    _paintGrid(canvas, size, palette);
    final rows = LinkRows(size.height, _traces.length);
    final shown = min(
      max((size.width - _traceStart - _traceEndInset).floor(), 0),
      traceCapacity,
    );
    var index = 0;
    for (final trace in _traces.values) {
      final centerY = rows.centerOf(index++);
      if (shown >= 2) {
        _paintTrace(canvas, trace, shown, centerY, rows.height, palette);
      }
      final label = trace.label.of(
        trace.member.name,
        _labelStyle(palette),
        _labelWidth,
      );
      label.paint(canvas, Offset(_labelInset, centerY - label.height / 2));
    }
  }

  static TextStyle _labelStyle(LinkPalette palette) => TextStyle(
    fontSize: _labelFontSize,
    color: palette.foreground.withValues(alpha: _labelAlpha),
  );

  void _paintGrid(Canvas canvas, Size size, LinkPalette palette) {
    final grid = Paint()
      ..color = Color.lerp(palette.background, palette.done, _gridTint)!;
    for (var x = _traceStart; x < size.width; x += _gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
  }

  /// The newest [shown] points of [trace], one pixel apart, ending in the
  /// head it is drawn from.
  void _paintTrace(
    Canvas canvas,
    _Trace trace,
    int shown,
    double centerY,
    double rowHeight,
    LinkPalette palette,
  ) {
    final state = trace.member.state;
    final color = palette.color(state);
    final swing = rowHeight * _amplitude;
    final first = traceCapacity - shown;
    Offset point(int x) => Offset(
      _traceStart + x,
      centerY + trace.samples.elementAt(first + x) * swing,
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var x = 1; x < shown; x++) {
      path.lineTo(point(x).dx, point(x).dy);
    }
    canvas.drawPath(path, _stroke(color, state));
    final blinkedOff = state == ProgramState.blocked && _clock % 1 >= _blinkOn;
    if (!blinkedOff) _paintHead(canvas, point(shown - 1), color);
  }

  static Paint _stroke(Color color, ProgramState state) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = _strokeWidth
    ..color = color.withValues(
      alpha: state == ProgramState.done ? _restingStrokeAlpha : _strokeAlpha,
    );

  /// The bright point the trace is drawn from — blinking while the session
  /// waits on its reader.
  static void _paintHead(Canvas canvas, Offset at, Color color) {
    canvas
      ..drawCircle(
        at,
        _glowRadius,
        Paint()
          ..color = color.withValues(alpha: _glowAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _glowBlur),
      )
      ..drawCircle(at, _headRadius, Paint()..color = color);
  }

  @override
  String? memberAt(Offset point, Size size) {
    final index = LinkRows(size.height, _traces.length).indexAt(point.dy);
    return index == null ? null : _traces.keys.elementAt(index);
  }
}

/// One session's trace and where its rhythm stands. A buffer: its state is
/// what it is for.
class _Trace {
  _Trace(this.beat);

  late LinkMember member;

  /// Seconds into the session's own rhythm — staggered, so the traces do
  /// not all beat in step.
  double beat;

  final samples = ListQueue<double>.of(
    List.filled(Heartbeat.traceCapacity, 0.0),
  );

  /// Points queued ahead of the rhythm — an answer's spike.
  final pending = Queue<double>();

  final label = LinkLabel();

  void dispose() => label.dispose();
}
