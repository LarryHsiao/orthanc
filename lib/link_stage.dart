import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'link_display.dart';
import 'pane_title.dart';
import 'session.dart';

/// Where a [LinkDisplay] plays: it feeds the display the linked sessions,
/// their answers and the passing frames, and turns a click into the session
/// drawn under it.
///
/// It ticks and listens only while it is on screen — with no Link pane
/// open, or the pane collapsed, nothing runs.
class LinkStage extends StatefulWidget {
  const LinkStage({
    super.key,
    required this.sessions,
    required this.palette,
    required this.createDisplay,
    required this.onSelect,
  });

  /// The sessions to show — those reporting a status, in pane order.
  final List<Session> sessions;

  final LinkPalette palette;

  /// Builds the display once, when the stage first appears.
  final LinkDisplay Function() createDisplay;

  /// Asked for when a session is clicked: focus that session's pane.
  final void Function(String sessionId) onSelect;

  @override
  State<LinkStage> createState() => _LinkStageState();
}

class _LinkStageState extends State<LinkStage>
    with SingleTickerProviderStateMixin {
  late final LinkDisplay _display = widget.createDisplay();
  late final Ticker _ticker = createTicker(_onTick);
  final _frames = ValueNotifier(0);
  final _answerListeners = <Session, VoidCallback>{};
  var _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _follow(widget.sessions);
    _ticker.start();
  }

  @override
  void didUpdateWidget(LinkStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow(widget.sessions);
  }

  /// Hands the display the roster, and listens for the answers of exactly
  /// these sessions.
  void _follow(List<Session> sessions) {
    _display.sync([for (final session in sessions) _member(session)]);
    final gone = _answerListeners.keys.toSet().difference(sessions.toSet());
    for (final session in gone) {
      session.answers.removeListener(_answerListeners.remove(session)!);
    }
    for (final session in sessions) {
      _answerListeners.putIfAbsent(session, () => _listenTo(session));
    }
  }

  static LinkMember _member(Session session) => LinkMember(
    id: session.id,
    name: linkName(
      name: session.name.value,
      manualName: session.manualName.value,
      executable: session.executable,
    ),
    state: session.programStatus.value!.state,
  );

  VoidCallback _listenTo(Session session) {
    void listener() => _display.answer(session.id, took: session.answerTime);
    session.answers.addListener(listener);
    return listener;
  }

  void _onTick(Duration elapsed) {
    _display.advance(elapsed - _lastTick);
    _lastTick = elapsed;
    _frames.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _answerListeners.forEach(
      (session, listener) => session.answers.removeListener(listener),
    );
    _frames.dispose();
    _display.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => MouseRegion(
        onHover: (event) => _display.hover(
          _display.memberAt(event.localPosition, constraints.biggest),
        ),
        onExit: (_) => _display.hover(null),
        child: GestureDetector(
          onTapUp: (details) {
            final id = _display.memberAt(
              details.localPosition,
              constraints.biggest,
            );
            if (id != null) widget.onSelect(id);
          },
          child: CustomPaint(
            size: constraints.biggest,
            painter: _StagePainter(_display, widget.palette, _frames),
          ),
        ),
      ),
    );
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.display, this.palette, Listenable frames)
    : super(repaint: frames);

  final LinkDisplay display;
  final LinkPalette palette;

  @override
  void paint(Canvas canvas, Size size) => display.paint(canvas, size, palette);

  @override
  bool shouldRepaint(_StagePainter oldDelegate) =>
      oldDelegate.display != display || oldDelegate.palette != palette;
}
