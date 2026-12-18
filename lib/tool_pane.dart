import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'layout_node.dart';
import 'pane_bar.dart';
import 'pane_view.dart';
import 'workspace.dart';

/// The Link pane's place in the layout tree. The tree holds ids, not
/// sessions, so a tool pane needs no node type of its own; session ids are a
/// counter (see [Sessions]), so these can never collide with them.
const linkPaneId = 'link';

/// The Git pane's place in the layout tree, as [linkPaneId] is the Link
/// pane's.
const gitPaneId = 'git';

/// The panes that hold no session.
const toolPaneIds = {linkPaneId, gitPaneId};

/// Whether [workspace] holds no terminal any more — an empty window for
/// every purpose that matters, since there is nothing left to watch.
bool holdsOnlyToolPanes(Workspace workspace) =>
    workspace.sessionIds.every(toolPaneIds.contains);

/// [workspace] with the tool pane [paneId] docked along [edge] when it was
/// last left [open], and the focus where it was.
Workspace restoreToolPane(
  Workspace workspace, {
  required String paneId,
  required bool open,
  required DockEdge edge,
  required double share,
}) {
  if (!open) return workspace;
  return workspace
      .dock(paneId: paneId, edge: edge, share: share)
      .focus(workspace.focusedId);
}

/// [workspace] with the tool pane [paneId] taken up and docked again along
/// [to] — from another edge, or from wherever it was moved in among the
/// panes.
Workspace moveToolPane(
  Workspace workspace, {
  required String paneId,
  required DockEdge to,
  required double share,
}) {
  final rest = workspace.close(paneId);
  if (rest == null) return workspace;
  return rest.dock(paneId: paneId, edge: to, share: share);
}

/// The menu line that docks a tool pane along [edge].
String moveLabel(DockEdge edge) => switch (edge) {
  DockEdge.top => 'Move to Top',
  DockEdge.bottom => 'Move to Bottom',
  DockEdge.left => 'Move to Left',
  DockEdge.right => 'Move to Right',
};

/// One line of a tool pane's menu, carrying what choosing it does.
PopupMenuItem<VoidCallback> toolMenuItem(String label, VoidCallback act) =>
    PopupMenuItem(value: act, child: Text(label));

/// How the layout holds one tool pane: whether it is focused, collapsed or
/// being dragged, and whom to tell when that should change.
class ToolPaneSlot {
  const ToolPaneSlot({
    required this.paneId,
    required this.focusNode,
    required this.focused,
    required this.theme,
    required this.onFocus,
    required this.onKeyEvent,
    required this.canCollapse,
    required this.collapsed,
    required this.onToggleCollapse,
    required this.onExpand,
    required this.canDrag,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.isBeingDragged,
    required this.isDropTarget,
  });

  final String paneId;
  final FocusNode focusNode;
  final bool focused;
  final TerminalTheme theme;
  final VoidCallback onFocus;
  final FocusOnKeyEventCallback onKeyEvent;
  final bool canCollapse;
  final bool collapsed;
  final VoidCallback onToggleCollapse;
  final VoidCallback onExpand;
  final bool canDrag;
  final void Function(String id) onDragStart;
  final void Function(String id, Offset globalPosition) onDragUpdate;
  final void Function(String id) onDragEnd;
  final bool isBeingDragged;
  final bool isDropTarget;
}

/// The frame every tool pane shares: a bar that names it, opens its menu,
/// collapses and drags it, over a [body] of its own.
class ToolPane extends StatelessWidget {
  const ToolPane({
    super.key,
    required this.slot,
    required this.title,
    required this.menuItems,
    required this.body,
    this.onKeyEvent,
    this.focusesFromBody = true,
    this.trailing,
  });

  /// The type size of a pane bar, used throughout so the pane reads as one
  /// with the terminals around it.
  static const fontSize = 11.0;

  /// The same marks [PaneBar] shows for a collapsible pane.
  static const _collapsedGlyph = '⤡';
  static const _expandedGlyph = '⤢';

  final ToolPaneSlot slot;
  final String title;
  final List<PopupMenuEntry<VoidCallback>> Function() menuItems;

  /// Drawn beneath the bar, and not at all while collapsed.
  final WidgetBuilder body;

  /// Sees each key ahead of the window's own shortcuts, and passes on what
  /// it does not want to [ToolPaneSlot.onKeyEvent].
  final FocusOnKeyEventCallback? onKeyEvent;

  /// Whether a press on the body takes the focus, or only one on the bar:
  /// a pane clicked to look something up should leave the typing where it
  /// was.
  final bool focusesFromBody;

  /// Drawn at the right of the bar, in the ink given.
  final Widget Function(TextStyle style)? trailing;

  @override
  Widget build(BuildContext context) {
    return _focusing(
      when: focusesFromBody,
      child: Focus(
        focusNode: slot.focusNode,
        onKeyEvent: onKeyEvent ?? slot.onKeyEvent,
        child: Opacity(
          opacity: slot.isBeingDragged ? 0.5 : 1.0,
          child: _framed(context),
        ),
      ),
    );
  }

  Widget _focusing({required bool when, required Widget child}) => when
      ? Listener(onPointerDown: (_) => slot.onFocus(), child: child)
      : child;

  Widget _framed(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: slot.theme.background,
          child: Column(
            children: [
              _focusing(when: !focusesFromBody, child: _handle(context)),
              if (!slot.collapsed) Expanded(child: body(context)),
            ],
          ),
        ),
        if (slot.focused) _overlay(_accent, PaneView.focusBorderWidth),
        if (slot.isDropTarget) _overlay(Colors.amber, 2),
      ],
    );
  }

  Widget _handle(BuildContext context) => GestureDetector(
    onTap: slot.canCollapse ? slot.onToggleCollapse : null,
    onDoubleTap: slot.canCollapse ? slot.onExpand : null,
    onSecondaryTapUp: (details) => _openMenu(context, details.globalPosition),
    child: _draggable(_bar(context)),
  );

  /// The whole bar is the drag handle, not the title alone: the title is
  /// short, and its own click opens the menu.
  Widget _draggable(Widget bar) {
    if (!slot.canDrag) return bar;
    return GestureDetector(
      onPanStart: (_) => slot.onDragStart(slot.paneId),
      onPanUpdate: (details) =>
          slot.onDragUpdate(slot.paneId, details.globalPosition),
      onPanEnd: (_) => slot.onDragEnd(slot.paneId),
      child: bar,
    );
  }

  Widget _bar(BuildContext context) {
    final fill = _barFill(context);
    final style = TextStyle(fontSize: fontSize, color: _barInk(context, fill));
    return Container(
      height: PaneBar.height,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      color: fill,
      child: Row(
        children: [
          Expanded(child: _title(context, style)),
          if (trailing case final trailing?) Flexible(child: trailing(style)),
          if (slot.canCollapse)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                slot.collapsed ? _collapsedGlyph : _expandedGlyph,
                style: style,
              ),
            ),
        ],
      ),
    );
  }

  Widget _title(BuildContext context, TextStyle style) => Align(
    alignment: Alignment.centerLeft,
    child: GestureDetector(
      onTapUp: (details) => _openMenu(context, details.globalPosition),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    ),
  );

  Future<void> _openMenu(BuildContext context, Offset at) async {
    slot.onFocus();
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final chosen = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(
        at & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: menuItems(),
    );
    chosen?.call();
  }

  /// The focus accent when focused, as a terminal pane's bar fills.
  Color _barFill(BuildContext context) =>
      slot.focused ? _accent : Theme.of(context).colorScheme.surfaceContainer;

  /// Black or white on the accent, whichever reads; the theme's own ink
  /// otherwise — the same choice [PaneBar] makes.
  Color _barInk(BuildContext context, Color fill) {
    if (!slot.focused) return Theme.of(context).colorScheme.onSurface;
    return ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : Colors.black;
  }

  /// The same blend [PaneView] marks focus with, so the two kinds of pane
  /// read as one family.
  Color get _accent => Color.lerp(
    slot.theme.background,
    slot.theme.blue,
    PaneView.focusAccentStrength,
  )!;

  Widget _overlay(Color color, double width) => Positioned.fill(
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: color, width: width),
        ),
      ),
    ),
  );
}
