import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A music sequencer: each session is a track in a looping 32-step
/// pattern, and each answer writes a note where the playhead stands.
///
/// A note's colour follows its track's place in the roster, so the colours
/// shift when a session joins or leaves — accepted, since the order is the
/// panes' own.
class StepSequence implements LinkDisplay {
  /// The length of the loop, in steps.
  static const steps = 32;
  static const stepsPerSecond = 4;

  static const _ledX = 8.0;
  static const _ledRadius = 3.0;
  static const _labelX = 16.0;
  static const _labelWidth = 104.0;
  static const _labelStyleSize = 10.0;
  static const _labelAlpha = .8;

  /// The grid begins where the name column ends.
  static const _gridStart = _labelX + _labelWidth;
  static const _gridEndInset = 8.0;

  static const _playheadColumnAlpha = .09;
  static const _barColumnAlpha = .035;
  static const _stepsPerBar = 4;
  static const _playheadAlpha = .6;
  static const _playheadWidth = 1.0;

  /// The space left between one track's band and the next.
  static const _trackGap = 2.0;
  static const _workingTint = .06;
  static const _workingPulse = .04;
  static const _workingPulseSpeed = 4.0;
  static const _errorTint = .1;

  /// How far a blocked track's bar sits inside its row, top and bottom.
  static const _heldInset = 4.0;
  static const _heldBottomInset = 6.0;
  static const _heldAlpha = .35;
  static const _heldPulse = .2;
  static const _heldPulseSpeed = 5.0;

  /// The share of each second a blocked track's light shows.
  static const _blinkOn = .6;

  /// How far a note sits inside its cell.
  static const _noteInset = 1.0;
  static const _noteTop = 3.0;
  static const _noteBottom = 5.0;

  /// How fast a new note grows to full size, in sizes per second.
  static const _noteGrowth = 3.0;
  static const _noteDrop = 4.0;
  static const _noteRestAlpha = .45;

  /// The hue of the first track; the rest are spread around the wheel.
  static const _firstHue = 190.0;
  static const _noteSaturation = .7;
  static const _noteLightness = .62;

  final _tracks = <String, _Track>{};
  final _brush = Paint();
  double _clock = 0;

  /// Steps since the sequence began, counting every lap.
  int get _stepsPlayed => (_clock * stepsPerSecond).floor();

  /// The step the playhead stands on.
  int get step => _stepsPlayed % steps;

  /// The members in the order they were last synced.
  List<LinkMember> get members => [for (final t in _tracks.values) t.member];

  /// The steps holding a note on session [id]'s track.
  @visibleForTesting
  Set<int> notes(String id) => _tracks[id]!.notes.keys.toSet();

  /// How far the note at [noteStep] on session [id]'s track has grown in.
  @visibleForTesting
  double growth(String id, int noteStep) => _tracks[id]!.notes[noteStep]!;

  /// The step session [id]'s track has been held from, while blocked.
  @visibleForTesting
  int? heldFrom(String id) => _tracks[id]!.heldSince?.remainder(steps);

  /// How many steps session [id]'s blocked bar covers: from the step it
  /// stopped at up to the playhead, never more than the whole loop.
  @visibleForTesting
  int heldLength(String id) =>
      min(_stepsPlayed - _tracks[id]!.heldSince! + 1, steps);

  /// The stretches a bar of [length] steps from [from] covers — two once it
  /// runs past the loop's end and carries on from its start.
  static List<({int start, int length})> heldSpans({
    required int from,
    required int length,
  }) {
    final beforeEnd = min(length, steps - from);
    return [
      (start: from, length: beforeEnd),
      if (length > beforeEnd) (start: 0, length: length - beforeEnd),
    ];
  }

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_tracks);
    _tracks.clear();
    for (final member in members) {
      final track = kept.remove(member.id) ?? _Track();
      final blocked = member.state == ProgramState.blocked;
      track
        ..member = member
        ..heldSince = blocked ? (track.heldSince ?? _stepsPlayed) : null;
      _tracks[member.id] = track;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
  }

  /// Writes a note at the playhead — or strikes the one there again.
  @override
  void hover(String? id) {}

  @override
  void answer(String id) => _tracks[id]?.notes[step] = 0;

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    for (final track in _tracks.values) {
      if (track.notes.values.every((grown) => grown >= 1)) continue;
      track.notes.updateAll(
        (_, grown) => min(1, grown + seconds * _noteGrowth),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    canvas.drawRect(Offset.zero & size, _paint(palette.background));
    final cell = max(size.width - _gridStart - _gridEndInset, 0) / steps;
    _paintColumns(canvas, size, cell, palette);
    final rows = LinkRows(size.height, _tracks.length);
    var index = 0;
    for (final track in _tracks.values) {
      final at = _TrackPlace(index, rows.topOf(index), rows.height, cell);
      _paintTrackState(canvas, size, track, at, palette);
      _paintNotes(canvas, track, at, palette);
      _paintName(canvas, track, at, palette);
      index++;
    }
    canvas.drawRect(
      Rect.fromLTWH(_gridStart + step * cell, 0, _playheadWidth, size.height),
      _paint(palette.foreground.withValues(alpha: _playheadAlpha)),
    );
  }

  /// The one brush every shape is drawn with, dipped in [color].
  Paint _paint(Color color) => _brush..color = color;

  /// The playhead's column lit, and every bar's first step marked.
  void _paintColumns(
    Canvas canvas,
    Size size,
    double cell,
    LinkPalette palette,
  ) {
    for (var k = 0; k < steps; k++) {
      final alpha = k == step
          ? _playheadColumnAlpha
          : k % _stepsPerBar == 0
          ? _barColumnAlpha
          : 0.0;
      if (alpha == 0) continue;
      canvas.drawRect(
        Rect.fromLTWH(_gridStart + k * cell, 0, cell, size.height),
        _paint(palette.foreground.withValues(alpha: alpha)),
      );
    }
  }

  /// A working track pulses, a failed one is tinted, a blocked one holds a
  /// growing bar from the step it stopped at.
  void _paintTrackState(
    Canvas canvas,
    Size size,
    _Track track,
    _TrackPlace at,
    LinkPalette palette,
  ) {
    final band = Rect.fromLTWH(
      _gridStart,
      at.top,
      size.width - _gridStart,
      at.height - _trackGap,
    );
    switch (track.member.state) {
      case ProgramState.working:
        final pulse = sin(_clock * _workingPulseSpeed + at.index);
        final alpha = _workingTint + _workingPulse * pulse;
        canvas.drawRect(band, _paint(palette.working.withValues(alpha: alpha)));
      case ProgramState.error:
        canvas.drawRect(
          band,
          _paint(palette.error.withValues(alpha: _errorTint)),
        );
      case ProgramState.blocked:
        _paintHeld(canvas, track, at, palette);
      case ProgramState.idle || ProgramState.done:
        break;
    }
  }

  void _paintHeld(
    Canvas canvas,
    _Track track,
    _TrackPlace at,
    LinkPalette palette,
  ) {
    final length = min(_stepsPlayed - track.heldSince! + 1, steps);
    final alpha = _heldAlpha + _heldPulse * sin(_clock * _heldPulseSpeed);
    final brush = _paint(palette.blocked.withValues(alpha: alpha));
    for (final span in heldSpans(
      from: track.heldSince! % steps,
      length: length,
    )) {
      canvas.drawRect(
        Rect.fromLTWH(
          _gridStart + span.start * at.cell,
          at.top + _heldInset,
          span.length * at.cell,
          max(at.height - _heldInset - _heldBottomInset, 0),
        ),
        brush,
      );
    }
  }

  void _paintNotes(
    Canvas canvas,
    _Track track,
    _TrackPlace at,
    LinkPalette palette,
  ) {
    final hue = (at.index * 360 / _tracks.length + _firstHue) % 360;
    final color = HSLColor.fromAHSL(
      1,
      hue,
      _noteSaturation,
      _noteLightness,
    ).toColor();
    track.notes.forEach((noteStep, grown) {
      final playing = noteStep == step;
      canvas.drawRect(
        _noteRect(noteStep, grown, at),
        _paint(
          (playing ? palette.foreground : color).withValues(
            alpha: _noteRestAlpha + (1 - _noteRestAlpha) * grown,
          ),
        ),
      );
    });
  }

  /// A note's cell, dropping into place as it grows in.
  static Rect _noteRect(int noteStep, double grown, _TrackPlace at) =>
      Rect.fromLTWH(
        _gridStart + noteStep * at.cell + _noteInset,
        at.top + _noteTop + (1 - grown) * _noteDrop,
        max(at.cell - 2 * _noteInset, 0),
        max(at.height - _noteTop - _noteBottom, 0),
      );

  /// The track's status light — blinking while blocked — and its name.
  void _paintName(
    Canvas canvas,
    _Track track,
    _TrackPlace at,
    LinkPalette palette,
  ) {
    final state = track.member.state;
    final lit = state != ProgramState.blocked || _clock % 1 < _blinkOn;
    final centerY = at.top + at.height / 2;
    canvas.drawCircle(
      Offset(_ledX, centerY),
      _ledRadius,
      _paint(lit ? palette.color(state) : palette.idle),
    );
    final label = track.label.of(
      track.member.name,
      TextStyle(
        fontSize: _labelStyleSize,
        color: palette.foreground.withValues(alpha: _labelAlpha),
      ),
      _labelWidth,
    );
    label.paint(canvas, Offset(_labelX, centerY - label.height / 2));
  }

  @override
  String? memberAt(Offset point, Size size) {
    final index = LinkRows(size.height, _tracks.length).indexAt(point.dy);
    return index == null ? null : _tracks.keys.elementAt(index);
  }

  @override
  void dispose() {
    for (final track in _tracks.values) {
      track.label.dispose();
    }
    _tracks.clear();
  }
}

/// One session's track. A buffer: its state is what it is for.
class _Track {
  late LinkMember member;

  /// Each note's step, and how far it has grown in (0 to 1).
  final notes = <int, double>{};

  /// The step count — laps included — at which the track stopped, while it
  /// is blocked.
  int? heldSince;

  final label = LinkLabel();
}

/// Where one track is drawn: its row and the width of one step.
class _TrackPlace {
  const _TrackPlace(this.index, this.top, this.height, this.cell);

  final int index;
  final double top;
  final double height;
  final double cell;
}
