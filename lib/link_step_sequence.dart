import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A music sequencer: each session is a track in a looping 32-step
/// pattern, and each answer writes a note where the playhead stands.
///
/// A note takes its track's state colour and fades as it ages, gone after
/// [noteLife], so the brightest notes are the latest answers. A note flares
/// white as the playhead plays it, and its track's light flashes with it.
/// A working track shows a record cursor riding the playhead; a blocked one
/// holds a long note from the step it stopped at; a failed one is tinted.
class StepSequence implements LinkDisplay {
  /// The length of the loop, in steps.
  static const steps = 32;
  static const stepsPerSecond = 4;

  static const _ledX = 8.0;
  static const _ledRadius = 3.0;
  static const _idleLedAlpha = .6;
  static const _unlitLedAlpha = .4;
  static const _beatLedRadius = 3.4;
  static const _beatGlowBlur = 3.0;
  static const _labelX = 16.0;
  static const _labelWidth = 104.0;

  /// A name is set to this share of its row's height, within these sizes.
  static const _labelShare = .55;
  static const _minLabelFontSize = 9.0;
  static const _maxLabelFontSize = 11.0;

  /// How long a note lasts, in seconds, fading as it goes.
  static const noteLife = 600.0;

  /// How much of its light a note has lost by the end of its life.
  static const _noteFading = .8;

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
  static const _workingTint = .05;
  static const _errorTint = .1;
  static const _separatorAlpha = .06;
  static const _hoverAlpha = .06;

  static const _cursorAlpha = .85;
  static const _cursorWidth = 1.2;

  static const _heldAlpha = .45;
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
  static const _noteRestAlpha = .35;
  static const _playingAlpha = .95;
  static const _playingBlur = 4.0;

  /// How far an idle track's grey notes are lightened, so they still show.
  static const _idleNoteLift = .2;

  static const _white = Color(0xFFFFFFFF);

  final _tracks = <String, _Track>{};
  final _brush = Paint();
  String? _hovered;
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
  double growth(String id, int noteStep) => _tracks[id]!.notes[noteStep]!.grown;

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

  @override
  void hover(String? id) => _hovered = id;

  /// Writes a note at the playhead — or strikes the one there again, new.
  @override
  void answer(String id, {Duration took = Duration.zero}) =>
      _tracks[id]?.notes[step] = _Note();

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    for (final track in _tracks.values) {
      for (final note in track.notes.values) {
        note
          ..grown = min(1, note.grown + seconds * _noteGrowth)
          ..age += seconds;
      }
      track.notes.removeWhere((_, note) => note.age >= noteLife);
    }
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    canvas.drawRect(Offset.zero & size, _paint(palette.background));
    final cell = max(size.width - _gridStart - _gridEndInset, 0) / steps;
    _paintColumns(canvas, size, cell, palette);
    final rows = LinkRows(size.height, _tracks.length);
    for (final (index, MapEntry(key: id, value: track))
        in _tracks.entries.indexed) {
      final at = _TrackPlace(index, rows.topOf(index), rows.height, cell);
      _paintRow(canvas, size, at, palette, hovered: id == _hovered);
      _paintTrackState(canvas, size, track, at, palette);
      _paintNotes(canvas, track, at, palette);
      if (track.member.state == ProgramState.working) {
        _paintCursor(canvas, at, palette);
      }
      _paintName(canvas, track, at, palette);
    }
    canvas.drawRect(
      Rect.fromLTWH(_gridStart + step * cell, 0, _playheadWidth, size.height),
      _paint(palette.foreground.withValues(alpha: _playheadAlpha)),
    );
  }

  /// The one brush every shape is drawn with, dipped in [color].
  Paint _paint(Color color) => _brush
    ..color = color
    ..style = PaintingStyle.fill
    ..maskFilter = null;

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

  /// A faint line between the row and the one above, and the pointer's
  /// mark.
  void _paintRow(
    Canvas canvas,
    Size size,
    _TrackPlace at,
    LinkPalette palette, {
    required bool hovered,
  }) {
    if (at.index > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, at.top, size.width, 1),
        _paint(palette.foreground.withValues(alpha: _separatorAlpha)),
      );
    }
    if (hovered) {
      canvas.drawRect(
        Rect.fromLTWH(0, at.top, size.width, at.height),
        _paint(palette.foreground.withValues(alpha: _hoverAlpha)),
      );
    }
  }

  /// A working track is faintly tinted, a failed one tinted red, a blocked
  /// one holds a growing long note from the step it stopped at.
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
        canvas.drawRect(
          band,
          _paint(palette.working.withValues(alpha: _workingTint)),
        );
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
          _gridStart + span.start * at.cell + _noteInset,
          at.top + _noteTop,
          max(span.length * at.cell - 2 * _noteInset, 0),
          max(at.height - _noteTop - _noteBottom, 0),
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
    final state = track.member.state;
    final color = state == ProgramState.idle
        ? Color.lerp(palette.idle, palette.foreground, _idleNoteLift)!
        : palette.color(state);
    track.notes.forEach((noteStep, note) {
      final rect = _noteRect(noteStep, note.grown, at);
      if (noteStep == step) {
        final light = palette.foreground.withValues(alpha: _playingAlpha);
        canvas
          ..drawRect(
            rect,
            _paint(light)
              ..maskFilter = const MaskFilter.blur(
                BlurStyle.normal,
                _playingBlur,
              ),
          )
          ..drawRect(rect, _paint(light));
        return;
      }
      final fade = 1 - _noteFading * min(1, note.age / noteLife);
      canvas.drawRect(
        rect,
        _paint(
          color.withValues(
            alpha: (_noteRestAlpha + (1 - _noteRestAlpha) * note.grown) * fade,
          ),
        ),
      );
    });
  }

  /// The record cursor on a working track: the playhead's cell outlined.
  void _paintCursor(Canvas canvas, _TrackPlace at, LinkPalette palette) {
    final cell = Rect.fromLTWH(
      _gridStart + step * at.cell + _noteInset,
      at.top + _noteTop,
      max(at.cell - 2 * _noteInset, 0),
      max(at.height - _noteTop - _noteBottom, 0),
    ).deflate(_cursorWidth / 2);
    canvas.drawRect(
      cell,
      _paint(palette.working.withValues(alpha: _cursorAlpha))
        ..style = PaintingStyle.stroke
        ..strokeWidth = _cursorWidth,
    );
  }

  /// A note's cell, dropping into place as it grows in.
  static Rect _noteRect(int noteStep, double grown, _TrackPlace at) =>
      Rect.fromLTWH(
        _gridStart + noteStep * at.cell + _noteInset,
        at.top + _noteTop + (1 - grown) * _noteDrop,
        max(at.cell - 2 * _noteInset, 0),
        max(at.height - _noteTop - _noteBottom, 0),
      );

  /// The track's status light — flashing white as one of its notes plays,
  /// blinking while blocked — and its name.
  void _paintName(
    Canvas canvas,
    _Track track,
    _TrackPlace at,
    LinkPalette palette,
  ) {
    final state = track.member.state;
    final centerY = at.top + at.height / 2;
    final led = Offset(_ledX, centerY);
    if (track.notes.containsKey(step)) {
      canvas
        ..drawCircle(
          led,
          _beatLedRadius,
          _paint(_white)
            ..maskFilter = const MaskFilter.blur(
              BlurStyle.normal,
              _beatGlowBlur,
            ),
        )
        ..drawCircle(led, _beatLedRadius, _paint(palette.foreground));
    } else {
      final lit = state != ProgramState.blocked || _clock % 1 < _blinkOn;
      canvas.drawCircle(
        led,
        _ledRadius,
        _paint(
          lit
              ? palette
                    .color(state)
                    .withValues(
                      alpha: state == ProgramState.idle ? _idleLedAlpha : 1,
                    )
              : palette.idle.withValues(alpha: _unlitLedAlpha),
        ),
      );
    }
    final label = track.label.of(
      track.member.name,
      linkNameStyle(
        state,
        palette,
        fontSize: (at.height * _labelShare).clamp(
          _minLabelFontSize,
          _maxLabelFontSize,
        ),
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

  /// Each note, by its step.
  final notes = <int, _Note>{};

  /// The step count — laps included — at which the track stopped, while it
  /// is blocked.
  int? heldSince;

  final label = LinkLabel();
}

/// One note on a track.
class _Note {
  /// How far it has grown in, from 0 to 1.
  double grown = 0;

  /// Seconds since it was written.
  double age = 0;
}

/// Where one track is drawn: its row and the width of one step.
class _TrackPlace {
  const _TrackPlace(this.index, this.top, this.height, this.cell);

  final int index;
  final double top;
  final double height;
  final double cell;
}
