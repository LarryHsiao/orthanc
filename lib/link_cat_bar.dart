import 'dart:math';

import 'package:flutter/painting.dart';

import 'link_cat_room.dart';
import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// The bar along the top of the cat's room: each session's name, and under
/// it a line whose shape and colour tell its state.
class CatBar {
  static const _fontSize = 11.0;
  static const _nameMiddle = 10.0;
  static const _nameGap = 6.0;
  static const _tipInset = 8.0;

  static const _lineTop = 20.0;
  static const _lineTall = 3.0;
  static const _longestLine = 72.0;
  static const _shortestLine = 4.0;
  static const _lineGap = 8.0;

  /// How far a working line's light reaches, and how fast it runs to and
  /// fro, in radians a second.
  static const _lightShare = .34;
  static const _lightSpeed = 2.4;
  static const _unlitAlpha = .28;

  static const _blockedTall = 5.0;
  static const _pulse = .28;
  static const _pulseSpeed = 3.2;

  /// The gap in a failed session's line: this wide, or this share of a line
  /// too short for that.
  static const _breakWide = 8.0;
  static const _breakShare = 1 / 3;

  /// The board between the bar and the floor.
  static const _skirting = Color(0xFF7A5C3A);
  static const _skirtingTall = 3.0;

  var _members = <LinkMember>[];
  final _labels = <String, LinkLabel>{};
  final _tip = LinkLabel();

  /// The session whose name is shown in full.
  String? hovered;

  int get count => _members.length;

  int indexOf(String id) => _members.indexWhere((member) => member.id == id);

  void sync(List<LinkMember> members) {
    _members = members;
    final ids = {for (final member in members) member.id};
    _labels.removeWhere((id, label) {
      if (ids.contains(id)) return false;
      label.dispose();
      return true;
    });
  }

  double _slot(double width) =>
      max(width - 2 * CatRoom.barInset, 0) / max(count, 1);

  /// The middle of the line of the session at [index].
  double middleOf(int index, double width) =>
      along((index + .5) / count, width);

  /// The place [share] of the way along the bar, in a pane [width] wide.
  double along(double share, double width) =>
      CatRoom.barInset + share * max(width - 2 * CatRoom.barInset, 0);

  /// The session whose name or line is under [point], or null off the bar.
  String? memberAt(Offset point, double width) {
    final slot = _slot(width);
    if (point.dy < 0 || point.dy >= CatRoom.barHeight || slot == 0) return null;
    final index = ((point.dx - CatRoom.barInset) / slot).floor();
    return index < 0 || index >= count ? null : _members[index].id;
  }

  void paint(Canvas canvas, double width, LinkPalette palette, double clock) {
    canvas
      ..drawRect(
        Rect.fromLTWH(0, 0, width, CatRoom.barHeight),
        Paint()..color = palette.background,
      )
      ..drawRect(
        Rect.fromLTWH(
          0,
          CatRoom.barHeight - _skirtingTall,
          width,
          _skirtingTall,
        ),
        Paint()..color = _skirting,
      );
    for (final (index, member) in _members.indexed) {
      final middle = middleOf(index, width);
      _paintLine(canvas, member.state, middle, width, palette, clock);
      _paintName(canvas, member, middle, width, palette);
    }
    _paintTip(canvas, width, palette);
  }

  void _paintName(
    Canvas canvas,
    LinkMember member,
    double middle,
    double width,
    LinkPalette palette,
  ) {
    final label = _labels
        .putIfAbsent(member.id, LinkLabel.new)
        .of(
          member.name,
          linkNameStyle(member.state, palette, fontSize: _fontSize),
          max(_slot(width) - _nameGap, 0),
        );
    label.paint(
      canvas,
      Offset(middle - label.width / 2, _nameMiddle - label.height / 2),
    );
  }

  /// The hovered session's whole name, over its shortened one.
  void _paintTip(Canvas canvas, double width, LinkPalette palette) {
    final index = hovered == null ? -1 : indexOf(hovered!);
    if (index < 0) return;
    final member = _members[index];
    final label = _tip.of(
      member.name,
      linkNameStyle(member.state, palette, fontSize: _fontSize),
      max(width - 2 * _tipInset, 0),
    );
    final left = middleOf(index, width) - label.width / 2;
    final at = Offset(
      left.clamp(_tipInset, max(width - _tipInset - label.width, _tipInset)),
      _nameMiddle - label.height / 2,
    );
    canvas.drawRect(
      linkNamePlate(at, label.size),
      Paint()..color = palette.background,
    );
    label.paint(canvas, at);
  }

  void _paintLine(
    Canvas canvas,
    ProgramState state,
    double middle,
    double width,
    LinkPalette palette,
    double clock,
  ) {
    final wide = (_slot(width) - _lineGap).clamp(_shortestLine, _longestLine);
    final corner = Offset(middle - wide / 2, _lineTop);
    for (final (piece, alpha) in _pieces(state, wide, clock)) {
      canvas.drawRect(
        piece.shift(corner),
        Paint()..color = palette.color(state).withValues(alpha: alpha),
      );
    }
  }

  /// The pieces of a line [wide] across that stands for [state], each with
  /// how solid it is.
  static List<(Rect, double)> _pieces(
    ProgramState state,
    double wide,
    double clock,
  ) {
    switch (state) {
      case ProgramState.working:
        final light = wide * _lightShare;
        final along = .5 - .5 * cos(clock * _lightSpeed);
        final at = (wide - light) * along;
        return [
          (Rect.fromLTWH(0, 0, wide, _lineTall), _unlitAlpha),
          (Rect.fromLTWH(at, 0, light, _lineTall), 1),
        ];
      case ProgramState.blocked:
        final lit = 1 - _pulse + _pulse * sin(clock * _pulseSpeed);
        return [(Rect.fromLTWH(0, -1, wide, _blockedTall), lit)];
      case ProgramState.error:
        final half = (wide - min(_breakWide, wide * _breakShare)) / 2;
        return [
          (Rect.fromLTWH(0, -1, half, _lineTall), 1),
          (Rect.fromLTWH(wide - half, 1, half, _lineTall), 1),
        ];
      case ProgramState.idle:
        return [(Rect.fromLTWH(0, 1, wide, 1), 1)];
      case ProgramState.done:
        return [(Rect.fromLTWH(0, 0, wide, _lineTall), 1)];
    }
  }

  void dispose() {
    for (final label in _labels.values) {
      label.dispose();
    }
    _labels.clear();
    _tip.dispose();
  }
}
