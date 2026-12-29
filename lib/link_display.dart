import 'dart:ui';

import 'package:xterm/xterm.dart';

import 'program_status.dart';

/// One linked session, as a [LinkDisplay] sees it.
class LinkMember {
  const LinkMember({required this.id, required this.name, required this.state});

  final String id;

  /// What its pane bar calls it.
  final String name;

  final ProgramState state;
}

/// The colours a [LinkDisplay] paints with, drawn from the terminal palette
/// like every other colour in a pane.
class LinkPalette {
  const LinkPalette({
    required this.background,
    required this.foreground,
    required this.working,
    required this.blocked,
    required this.done,
    required this.error,
    required this.idle,
  });

  factory LinkPalette.of(TerminalTheme theme) => LinkPalette(
    background: theme.background,
    foreground: theme.foreground,
    working: theme.cyan,
    blocked: theme.yellow,
    done: theme.green,
    error: theme.red,
    idle: theme.brightBlack,
  );

  final Color background;
  final Color foreground;
  final Color working;
  final Color blocked;
  final Color done;
  final Color error;
  final Color idle;

  /// The colour that stands for [state].
  Color color(ProgramState state) => switch (state) {
    ProgramState.working => working,
    ProgramState.blocked => blocked,
    ProgramState.done => done,
    ProgramState.error => error,
    ProgramState.idle => idle,
  };
}

/// One way of picturing the linked sessions — a heartbeat monitor, a city
/// at night. The Link pane drives it: [sync] when the roster changes,
/// [answer] once per finished answer, [advance] every frame, then [paint].
abstract interface class LinkDisplay {
  /// The linked sessions, in order. A display keeps whatever it drew for a
  /// session that stays, and lets go of one that left.
  void sync(List<LinkMember> members);

  /// Session [id] has just finished an answer it worked on for [took]. Most
  /// displays show every answer alike.
  void answer(String id, {Duration took = Duration.zero});

  /// Moves the picture on by [elapsed].
  void advance(Duration elapsed);

  void paint(Canvas canvas, Size size, LinkPalette palette);

  /// The session drawn under [point] in a picture of [size], for a click
  /// to focus — null over empty ground.
  String? memberAt(Offset point, Size size);

  /// The pointer rests over session [id]'s picture, or over none when
  /// null. A display may name or mark it; most need do nothing.
  void hover(String? id);

  /// Lets go of whatever the display holds; it is not used again.
  void dispose();
}
