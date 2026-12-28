import 'package:flutter/services.dart';

import 'font_zoom.dart';
import 'layout_node.dart';

/// Something a key press asks of the app, rather than of the terminal — of
/// the layout, mostly, though [NewWindow] asks for a whole second instance
/// and [CopySelection]/[PasteClipboard] ask for the clipboard.
sealed class PaneAction {
  const PaneAction();
}

class SplitPane extends PaneAction {
  const SplitPane(this.axis);

  final SplitAxis axis;
}

class ClosePane extends PaneAction {
  const ClosePane();
}

class MoveFocus extends PaneAction {
  const MoveFocus(this.direction);

  final Direction direction;
}

class ToggleCollapse extends PaneAction {
  const ToggleCollapse();
}

class NewWindow extends PaneAction {
  const NewWindow();
}

/// Changes the text size of every pane, as the Settings stepper does.
class ZoomFont extends PaneAction {
  const ZoomFont(this.zoom);

  final FontZoom zoom;
}

/// Windows only as a chord — macOS reaches the same action through its app
/// menu's "Link Pane" item, as it does for [NewWindow].
class OpenLinkPane extends PaneAction {
  const OpenLinkPane();
}

/// Windows only as a chord — see [OpenLinkPane].
class OpenGitPane extends PaneAction {
  const OpenGitPane();
}

/// Windows only — xterm's own keyboard handling of `Ctrl+Shift+C` is
/// unreliable there, per _windowsAction's doc comment; macOS keeps xterm's
/// own `Cmd+C`, which already works.
class CopySelection extends PaneAction {
  const CopySelection();
}

/// Windows only — see [CopySelection]; macOS keeps xterm's own `Cmd+V`.
class PasteClipboard extends PaneAction {
  const PasteClipboard();
}

/// What a key press means to the app, or null to let the terminal have it.
///
/// Each platform wears the scheme of the terminal already in use there — iTerm2
/// on macOS, Windows Terminal on Windows. Ctrl+D is bound on neither: it is
/// EOF, and would kill a session rather than split it. A pure decision with no
/// I/O, in the same shape as shellCommand() and ptyEnvironment().
PaneAction? paneAction({
  required bool isWindows,
  required LogicalKeyboardKey key,
  required bool isControlPressed,
  required bool isShiftPressed,
  required bool isAltPressed,
  required bool isMetaPressed,
}) {
  if (isWindows) {
    return _windowsAction(
      key,
      isControlPressed,
      isShiftPressed,
      isAltPressed,
      isMetaPressed,
    );
  }
  return _macAction(
    key,
    isControlPressed,
    isShiftPressed,
    isAltPressed,
    isMetaPressed,
  );
}

/// Every binding below demands exactly its own modifiers and no others: once
/// interception happens ahead of the terminal (see WorkspaceView._onKey),
/// loose matching would start stealing real terminal keys — Ctrl+Alt+Left is
/// a shell binding on Windows, not a request to move focus. The one exception
/// is larger text, which accepts Shift — see [_zoom].
PaneAction? _windowsAction(
  LogicalKeyboardKey key,
  bool isControlPressed,
  bool isShiftPressed,
  bool isAltPressed,
  bool isMetaPressed,
) {
  if (isMetaPressed) return null;

  if (isControlPressed && !isAltPressed) {
    final zoom = _zoom(key, isShiftPressed);
    if (zoom != null) return ZoomFont(zoom);
  }

  if (!isControlPressed && isShiftPressed && isAltPressed) {
    if (key == LogicalKeyboardKey.equal) return const SplitPane(SplitAxis.row);
    if (key == LogicalKeyboardKey.minus) {
      return const SplitPane(SplitAxis.column);
    }
    if (key == LogicalKeyboardKey.keyZ) return const ToggleCollapse();
  }
  if (isControlPressed && isShiftPressed && !isAltPressed) {
    if (key == LogicalKeyboardKey.keyW) return const ClosePane();
    // Windows Terminal's own copy/paste chords, bound here rather than left
    // to xterm's keyboard handling — unreliable on Windows (see the
    // right-click Copy/Paste menu's own history). Ctrl+C stays SIGINT, since
    // it does not match without Shift.
    if (key == LogicalKeyboardKey.keyC) return const CopySelection();
    if (key == LogicalKeyboardKey.keyV) return const PasteClipboard();
    // Costs the terminal nothing it binds: Ctrl+L without Shift still
    // clears the screen.
    if (key == LogicalKeyboardKey.keyL) return const OpenLinkPane();
    // Ctrl+G without Shift is still the terminal's own.
    if (key == LogicalKeyboardKey.keyG) return const OpenGitPane();
  }
  // Plain Ctrl+V pastes too, as Windows Terminal binds it by default. It costs
  // the terminal its own Ctrl+V (readline's quoted-insert, Vim's visual block)
  // — bound anyway, by request, so an image pastes with the usual chord.
  if (isControlPressed &&
      !isShiftPressed &&
      !isAltPressed &&
      key == LogicalKeyboardKey.keyV) {
    return const PasteClipboard();
  }
  // Windows has no menu bar to hang "New Window" from, so the chord is the
  // only way to ask for a second instance there. It costs the terminal its
  // own Ctrl+N (readline's next-history) — bound anyway, by request.
  if (isControlPressed &&
      !isShiftPressed &&
      !isAltPressed &&
      key == LogicalKeyboardKey.keyN) {
    return const NewWindow();
  }
  if (!isControlPressed && !isShiftPressed && isAltPressed) {
    final direction = _arrow(key);
    if (direction != null) return MoveFocus(direction);
  }
  return null;
}

/// Same exactness as [_windowsAction], for the mac scheme.
PaneAction? _macAction(
  LogicalKeyboardKey key,
  bool isControlPressed,
  bool isShiftPressed,
  bool isAltPressed,
  bool isMetaPressed,
) {
  if (isControlPressed) return null;

  if (isMetaPressed && !isAltPressed) {
    final zoom = _zoom(key, isShiftPressed);
    if (zoom != null) return ZoomFont(zoom);
  }

  if (isMetaPressed && !isAltPressed && key == LogicalKeyboardKey.keyD) {
    return SplitPane(isShiftPressed ? SplitAxis.column : SplitAxis.row);
  }
  if (isMetaPressed &&
      !isShiftPressed &&
      !isAltPressed &&
      key == LogicalKeyboardKey.keyW) {
    return const ClosePane();
  }
  if (isMetaPressed && isAltPressed && !isShiftPressed) {
    final direction = _arrow(key);
    if (direction != null) return MoveFocus(direction);
  }
  if (isMetaPressed &&
      isShiftPressed &&
      !isAltPressed &&
      key == LogicalKeyboardKey.enter) {
    return const ToggleCollapse();
  }
  return null;
}

/// Shift is allowed only for larger text: `+` is Shift+`=` on many layouts.
FontZoom? _zoom(LogicalKeyboardKey key, bool isShiftPressed) {
  final larger =
      key == LogicalKeyboardKey.equal ||
      key == LogicalKeyboardKey.add ||
      key == LogicalKeyboardKey.numpadAdd;
  if (larger) return FontZoom.larger;
  if (isShiftPressed) return null;
  return switch (key) {
    LogicalKeyboardKey.minus ||
    LogicalKeyboardKey.numpadSubtract => FontZoom.smaller,
    LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0 => FontZoom.reset,
    _ => null,
  };
}

Direction? _arrow(LogicalKeyboardKey key) => switch (key) {
  LogicalKeyboardKey.arrowLeft => Direction.left,
  LogicalKeyboardKey.arrowRight => Direction.right,
  LogicalKeyboardKey.arrowUp => Direction.up,
  LogicalKeyboardKey.arrowDown => Direction.down,
  _ => null,
};
