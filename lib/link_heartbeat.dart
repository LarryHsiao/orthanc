import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A heartbeat monitor: one ECG trace per session, its rhythm set by the
/// session's state, a tall spike for each answer it finishes, and at the
/// right of its row how many answers it has finished since the pane
/// opened.
///
/// A working session beats quickly; a finished one slowly and smaller; an
/// idle one is a dim flat line. A blocked session flatlines under an alarm
/// — its row blinking the blocked colour — and a failed one fibrillates on
/// a faint red row.
class Heartbeat implements LinkDisplay {
  Heartbeat({Random? random}) : _random = random ?? Random();

  /// How many points a trace gains each second — its sweep speed, one
  /// pixel a point.
  static const samplesPerSecond = 70;

  /// The longest trace kept: wider than any pane will be drawn.
  static const traceCapacity = 1024;

  static const _labelInset = 6.0;
  static const _labelWidth = 112.0;

  /// A name is set to this share of its row's height, within these sizes.
  static const _labelShare = .55;
  static const _minLabelFontSize = 9.0;
  static const _maxLabelFontSize = 11.0;

  /// The gap between the name column and the traces.
  static const _labelGap = 10.0;
  static const _traceStart = _labelInset + _labelWidth + _labelGap;

  /// Room at the right of each row for its count of answers.
  static const _readoutWidth = 44.0;
  static const _readoutInset = 8.0;
  static const _traceEndInset = _readoutWidth + 6;

  /// A count is set to this share of its row's height, within these sizes,
  /// and swells by [_readoutSwell] as it ticks up.
  static const _readoutShare = .8;
  static const _minReadoutSize = 10.0;
  static const _maxReadoutSize = 18.0;
  static const _readoutSwell = .25;
  static const _idleReadoutAlpha = .6;

  /// How far a count that just ticked up, or a head that just spiked, is
  /// whitened, and how fast that fades.
  static const _popWhitening = .7;
  static const _popFade = 1.5;
  static const _headFade = 2.0;

  static const _gridSpacing = 20.0;
  static const _gridTint = .1;
  static const _separatorAlpha = .06;
  static const _hoverAlpha = .06;

  /// A blocked row's alarm swings between these strengths once a second.
  static const _alarmAlpha = .08;
  static const _alarmSwing = .12;
  static const _failedRowAlpha = .08;

  static const _strokeWidth = 1.2;
  static const _workingStrokeWidth = 1.4;
  static const _strokeAlpha = .95;

  /// An idle session's line is drawn dim: it has nothing to say.
  static const _idleStrokeAlpha = .5;
  static const _headRadius = 1.8;
  static const _headSwell = 1.5;
  static const _glowRadius = 4.8;
  static const _glowAlpha = .35;
  static const _glowBlur = 3.0;

  /// The share of each second a blocked session's head shows.
  static const _blinkOn = .55;

  // The rhythms, in seconds and in shares of a row's swing. A trace is
  // drawn downward from its row's middle, so a negative point is up.
  static const _workingPeriod = .75;
  static const _workingNoise = .05;
  static const _restingPeriod = 1.3;
  static const _restingSize = .55;
  static const _joltChance = .18;
  static const _joltSize = 1.2;
  static const _tremorSize = .14;

  /// One beat, a point a sample: a small P wave, the Q dip, the tall R
  /// spike, the S dip, then the T wave.
  static const _beat = [
    -.08, -.12, -.08, 0.0, 0.0, 0.0, .1, -.7, -.25, .3, .1, 0.0, 0.0, 0.0, //
    -.08, -.14, -.16, -.14, -.08,
  ];

  /// The answer's spike.
  static const _spike = [
    .1,
    .1,
    .2,
    .2,
    -1.0,
    -1.0,
    -1.0,
    1.0,
    1.0,
    .4,
    .4,
    -.15,
    -.15,
    -.15,
  ];

  /// How far a trace swings, as a share of its row's height.
  static const _amplitude = .46;

  final Random _random;
  final _traces = <String, _Trace>{};
  String? _hovered;
  double _clock = 0;
  double _due = 0;

  /// The members in the order they were last synced.
  List<LinkMember> get members => [for (final t in _traces.values) t.member];

  /// The points of session [id]'s trace, oldest first.
  @visibleForTesting
  List<double> trace(String id) => List.unmodifiable(_traces[id]!.samples);

  /// How many answers session [id] has finished since the pane opened.
  @visibleForTesting
  int answers(String id) => _traces[id]!.answers;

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
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    final trace = _traces[id];
    if (trace == null) return;
    trace
      ..pending.addAll(_spike)
      ..answers += 1
      ..pop = 1
      ..spiked = 1;
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    _due += seconds * samplesPerSecond;
    final count = min(_due.floor(), traceCapacity);
    _due -= _due.floor();
    for (final trace in _traces.values) {
      trace
        ..pop = max(0, trace.pop - seconds * _popFade)
        ..spiked = max(0, trace.spiked - seconds * _headFade);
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
      ProgramState.working =>
        _beatAt(trace.beat, _workingPeriod) +
            (_random.nextDouble() - .5) * _workingNoise,
      ProgramState.done => _beatAt(trace.beat, _restingPeriod) * _restingSize,
      ProgramState.error => _fibrillation(),
      ProgramState.idle || ProgramState.blocked => 0,
    };
  }

  /// Where a beat every [period] seconds stands [seconds] into its rhythm.
  static double _beatAt(double seconds, double period) {
    final sample = (seconds % period * samplesPerSecond).floor();
    return sample < _beat.length ? _beat[sample] : 0;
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
    for (final (index, MapEntry(key: id, value: trace))
        in _traces.entries.indexed) {
      final row = Rect.fromLTWH(0, rows.topOf(index), size.width, rows.height);
      _paintRow(
        canvas,
        trace,
        row,
        palette,
        first: index == 0,
        hovered: id == _hovered,
      );
      if (shown >= 2) {
        _paintTrace(canvas, trace, shown, row.center.dy, rows.height, palette);
      }
      final name = trace.label.of(
        trace.member.name,
        linkNameStyle(
          trace.member.state,
          palette,
          fontSize: (rows.height * _labelShare).clamp(
            _minLabelFontSize,
            _maxLabelFontSize,
          ),
        ),
        _labelWidth,
      );
      name.paint(canvas, Offset(_labelInset, row.center.dy - name.height / 2));
      _paintReadout(canvas, trace, row, palette);
    }
  }

  /// The row's ground: the blocked alarm, the failed tint, the pointer's
  /// mark, and a faint line between it and the row above.
  void _paintRow(
    Canvas canvas,
    _Trace trace,
    Rect row,
    LinkPalette palette, {
    required bool first,
    required bool hovered,
  }) {
    final tint = switch (trace.member.state) {
      ProgramState.blocked => palette.blocked.withValues(
        alpha: _alarmAlpha + _alarmSwing * (.5 + .5 * sin(_clock * 2 * pi)),
      ),
      ProgramState.error => palette.error.withValues(alpha: _failedRowAlpha),
      _ => null,
    };
    if (tint != null) canvas.drawRect(row, Paint()..color = tint);
    if (hovered) {
      canvas.drawRect(
        row,
        Paint()..color = palette.foreground.withValues(alpha: _hoverAlpha),
      );
    }
    if (!first) {
      canvas.drawLine(
        row.topLeft + const Offset(0, .5),
        row.topRight + const Offset(0, .5),
        Paint()..color = palette.foreground.withValues(alpha: _separatorAlpha),
      );
    }
  }

  /// The row's count of answers at its right, swelling and whitened for a
  /// moment as it ticks up.
  void _paintReadout(
    Canvas canvas,
    _Trace trace,
    Rect row,
    LinkPalette palette,
  ) {
    final state = trace.member.state;
    final color = palette.color(state);
    final size =
        (row.height * _readoutShare).clamp(_minReadoutSize, _maxReadoutSize) *
        (1 + _readoutSwell * trace.pop);
    final readout = trace.readout.of(
      '${trace.answers}',
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: trace.pop > 0
            ? Color.lerp(color, _white, trace.pop * _popWhitening)
            : color.withValues(
                alpha: state == ProgramState.idle ? _idleReadoutAlpha : 1,
              ),
      ),
      _readoutWidth,
    );
    readout.paint(
      canvas,
      Offset(
        row.right - _readoutInset - readout.width,
        row.center.dy - readout.height / 2,
      ),
    );
  }

  static const _white = Color(0xFFFFFFFF);

  void _paintGrid(Canvas canvas, Size size, LinkPalette palette) {
    final grid = Paint()
      ..color = Color.lerp(palette.background, palette.done, _gridTint)!;
    final end = size.width - _traceEndInset;
    for (var x = _traceStart; x < end; x += _gridSpacing) {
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
    if (!blinkedOff && state != ProgramState.idle) {
      _paintHead(canvas, point(shown - 1), color, trace.spiked);
    }
  }

  static Paint _stroke(Color color, ProgramState state) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = state == ProgramState.working
        ? _workingStrokeWidth
        : _strokeWidth
    ..color = color.withValues(
      alpha: state == ProgramState.idle ? _idleStrokeAlpha : _strokeAlpha,
    );

  /// The bright point the trace is drawn from — blinking while the session
  /// waits on its reader, and flaring white as an answer's spike leaves it.
  static void _paintHead(Canvas canvas, Offset at, Color color, double spiked) {
    final light = Color.lerp(color, _white, spiked)!;
    canvas
      ..drawCircle(
        at,
        _glowRadius * (1 + spiked),
        Paint()
          ..color = light.withValues(alpha: _glowAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _glowBlur),
      )
      ..drawCircle(
        at,
        _headRadius + _headSwell * spiked,
        Paint()..color = light,
      );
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

  /// How many answers it has finished since the pane opened.
  int answers = 0;

  /// How freshly its count ticked up, and its head spiked, from 1 to 0.
  double pop = 0;
  double spiked = 0;

  final label = LinkLabel();
  final readout = LinkLabel();

  void dispose() {
    label.dispose();
    readout.dispose();
  }
}
