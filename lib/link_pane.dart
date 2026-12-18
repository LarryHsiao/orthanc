import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xterm/xterm.dart';

import 'layout_node.dart';
import 'link_display.dart';
import 'link_heartbeat.dart';
import 'link_neural.dart';
import 'link_night_city.dart';
import 'link_night_road.dart';
import 'link_night_sky.dart';
import 'link_night_train.dart';
import 'link_power_grid.dart';
import 'link_step_sequence.dart';
import 'link_stage.dart';
import 'link_theme.dart';
import 'link_village.dart';
import 'link_warp_drive.dart';
import 'pane_bar.dart';
import 'pane_view.dart';
import 'program_status.dart';
import 'session.dart';
import 'settings.dart';
import 'workspace.dart';

/// The Link pane's place in the layout tree. The tree holds ids, not
/// sessions, so the pane needs no node type of its own; session ids are a
/// counter (see [Sessions]), so this one can never collide with them.
const linkPaneId = 'link';

/// How much of the window's height a newly docked Link pane takes.
const linkPaneShare = 0.28;

/// Whether the Link pane is all [workspace] still holds — an empty window
/// for every purpose that matters, since there is nothing left to watch.
bool holdsOnlyLinkPane(Workspace workspace) =>
    workspace.sessionIds.every((id) => id == linkPaneId);

/// [workspace] as a fresh window should open: with the Link pane docked
/// along [edge] when it was last left [open], the terminal still focused.
Workspace restoreLinkPane(
  Workspace workspace, {
  required bool open,
  required DockEdge edge,
}) {
  if (!open) return workspace;
  return workspace
      .dock(paneId: linkPaneId, edge: edge, share: linkPaneShare)
      .focus(workspace.focusedId);
}

/// The settings to keep once the Link pane is [open] or closed, or null
/// when nothing needs writing — the state is already noted, or the window
/// does not [remember] it (the quake window).
Settings? linkOpenChange(
  Settings settings, {
  required bool open,
  required bool remember,
}) {
  if (!remember || settings.linkOpen == open) return null;
  return settings.withLink(open: open);
}

/// [workspace] with its Link pane taken up and docked again along [to] —
/// from the other edge, or from wherever it was moved in among the panes.
Workspace moveLinkPane(Workspace workspace, {required DockEdge to}) {
  final rest = workspace.close(linkPaneId);
  if (rest == null) return workspace;
  return rest.dock(paneId: linkPaneId, edge: to, share: linkPaneShare);
}

/// Seeds are drawn from below this.
const seedRange = 1 << 31;

/// The seed this run of the app rolls its village and its convoy from: a
/// new one at every launch, and the same however often the pane is closed
/// and opened.
final seedOfThisRun = Random().nextInt(seedRange);

/// How the Link pane makes the picture for [theme]; the Village and the
/// Night Road's vehicles are rolled from [seed].
LinkDisplay Function() linkDisplayFor(LinkTheme theme, {required int seed}) =>
    switch (theme) {
      LinkTheme.heartbeat => Heartbeat.new,
      LinkTheme.sequencer => StepSequence.new,
      LinkTheme.neuralLink => NeuralLink.new,
      LinkTheme.city => NightCity.new,
      LinkTheme.nightSky => NightSky.new,
      LinkTheme.village => () => Village(seed: seed),
      LinkTheme.warpDrive => WarpDrive.new,
      LinkTheme.powerGrid => PowerGrid.new,
      LinkTheme.nightTrain => NightTrain.new,
      LinkTheme.nightRoad => () => NightRoad(seed: seed),
    };

/// What the window hands its Link pane: its focus, what it shows, where it
/// lies, and how to change each.
class LinkPaneControls {
  const LinkPaneControls({
    required this.focusNode,
    required this.theme,
    required this.edge,
    required this.onTheme,
    required this.onMove,
    required this.onClose,
    required this.seed,
  });

  /// The pane's keyboard focus, held by the window rather than by any
  /// session — see [linkPaneId].
  final FocusNode focusNode;

  final LinkTheme theme;

  /// The window edge the pane lies docked along, or null where it was moved
  /// in among the other panes.
  final DockEdge? edge;

  final void Function(LinkTheme theme) onTheme;
  final void Function(DockEdge edge) onMove;
  final VoidCallback onClose;

  /// The seed the Village theme's village and the Night Road's vehicles
  /// are rolled from.
  final int seed;
}

/// A standalone pane showing every session in the window that reports its
/// status (OSC 7501), so a glance tells which are working, blocked or done.
///
/// It holds no session of its own and takes no typing: keys reach the
/// window's pane shortcuts through [onKeyEvent] and nothing else. A session
/// that never reports is not listed, and one whose pane closes leaves.
class LinkPaneView extends StatelessWidget {
  const LinkPaneView({
    super.key,
    required this.sessions,
    required this.controls,
    required this.focused,
    required this.theme,
    required this.onFocus,
    required this.onKeyEvent,
    required this.onSelect,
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
    required this.dropSide,
  });

  /// The bar's title: the theme shown, and a mark that it opens a menu.
  static String titleFor(LinkTheme theme) => '◉ ${theme.label} ▾';

  static const moveToTop = 'Move to Top';
  static const moveToBottom = 'Move to Bottom';
  static const close = 'Close Link Pane';

  /// The type size of a pane bar, used throughout so the pane reads as one
  /// with the terminals around it.
  static const _fontSize = 11.0;

  /// The same marks [PaneBar] shows for a collapsible pane.
  static const _collapsedGlyph = '⤡';
  static const _expandedGlyph = '⤢';

  static const emptyMessage =
      'No session linked yet. A pane links in once its program reports '
      'a status — Claude Code does on start.';

  /// The states the bar counts, in the order it names them.
  static const _countedStates = [
    ProgramState.working,
    ProgramState.blocked,
    ProgramState.error,
    ProgramState.done,
  ];

  final ValueListenable<List<Session>> sessions;
  final LinkPaneControls controls;
  final bool focused;
  final TerminalTheme theme;
  final VoidCallback onFocus;
  final FocusOnKeyEventCallback onKeyEvent;

  /// Asked for when a listed session is clicked: focus that session's pane.
  final void Function(String sessionId) onSelect;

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
  final Direction? dropSide;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => onFocus(),
      child: Focus(
        focusNode: controls.focusNode,
        onKeyEvent: _onKey,
        child: Opacity(
          opacity: isBeingDragged ? 0.5 : 1.0,
          child: ValueListenableBuilder(
            valueListenable: sessions,
            builder: (context, all, _) => ListenableBuilder(
              listenable: Listenable.merge([
                for (final session in all) ...[
                  session.programStatus,
                  session.name,
                  session.manualName,
                ],
              ]),
              builder: (context, _) => _pane(context, _linked(all)),
            ),
          ),
        ),
      ),
    );
  }

  /// `[` and `]` step through the themes; every other key goes where a
  /// terminal pane's would.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.bracketLeft => controls.theme.previous,
      LogicalKeyboardKey.bracketRight => controls.theme.next,
      _ => null,
    };
    if (step == null || _modified) {
      return onKeyEvent(node, event);
    }
    if (event is KeyDownEvent) controls.onTheme(step);
    return KeyEventResult.handled;
  }

  /// A held modifier makes a bracket some other chord, not a theme step.
  static bool get _modified {
    final keys = HardwareKeyboard.instance;
    return keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        keys.isShiftPressed;
  }

  static List<Session> _linked(List<Session> all) =>
      all.where((session) => session.programStatus.value != null).toList();

  Widget _pane(BuildContext context, List<Session> linked) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: theme.background,
          child: Column(
            children: [
              GestureDetector(
                onTap: canCollapse ? onToggleCollapse : null,
                onDoubleTap: canCollapse ? onExpand : null,
                onSecondaryTapUp: (details) =>
                    _openMenu(context, details.globalPosition),
                child: _bar(context, linked),
              ),
              if (!collapsed) Expanded(child: _body(linked)),
            ],
          ),
        ),
        if (focused) _overlay(_accent, PaneView.focusBorderWidth),
        if (isDropTarget) _overlay(Colors.amber, 2),
      ],
    );
  }

  Widget _bar(BuildContext context, List<Session> linked) {
    final fill = _barFill(context);
    final style = TextStyle(fontSize: _fontSize, color: _barInk(context, fill));
    return Container(
      height: PaneBar.height,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      color: fill,
      child: Row(
        children: [
          Expanded(
            child: _draggable(
              GestureDetector(
                onTapUp: (details) =>
                    _openMenu(context, details.globalPosition),
                child: Text(titleFor(controls.theme), style: style),
              ),
            ),
          ),
          Flexible(
            child: Text.rich(
              _summary(_counts(linked)),
              semanticsLabel: _summaryWords(_counts(linked)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (canCollapse)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                collapsed ? _collapsedGlyph : _expandedGlyph,
                style: style,
              ),
            ),
        ],
      ),
    );
  }

  /// The themes to choose among, then where the pane may move, then
  /// closing it. Each item carries what choosing it does.
  Future<void> _openMenu(BuildContext context, Offset at) async {
    onFocus();
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final chosen = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(
        at & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: _menuItems(),
    );
    chosen?.call();
  }

  List<PopupMenuEntry<VoidCallback>> _menuItems() => [
    for (final theme in LinkTheme.values)
      CheckedPopupMenuItem(
        value: () => controls.onTheme(theme),
        checked: theme == controls.theme,
        child: Text(theme.label),
      ),
    const PopupMenuDivider(),
    if (controls.edge != DockEdge.top)
      _item(moveToTop, () => controls.onMove(DockEdge.top)),
    if (controls.edge != DockEdge.bottom)
      _item(moveToBottom, () => controls.onMove(DockEdge.bottom)),
    _item(close, controls.onClose),
  ];

  static PopupMenuItem<VoidCallback> _item(String label, VoidCallback act) =>
      PopupMenuItem(value: act, child: Text(label));

  /// The focus accent when focused, as a terminal pane's bar fills.
  Color _barFill(BuildContext context) =>
      focused ? _accent : Theme.of(context).colorScheme.surfaceContainer;

  /// Black or white on the accent, whichever reads; the theme's own ink
  /// otherwise — the same choice [PaneBar] makes.
  Color _barInk(BuildContext context, Color fill) {
    if (!focused) return Theme.of(context).colorScheme.onSurface;
    return ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : Colors.black;
  }

  /// The title is the drag handle, as it is on a terminal pane's bar.
  Widget _draggable(Widget child) {
    final aligned = Align(alignment: Alignment.centerLeft, child: child);
    if (!canDrag) return aligned;
    return GestureDetector(
      onPanStart: (_) => onDragStart(linkPaneId),
      onPanUpdate: (details) =>
          onDragUpdate(linkPaneId, details.globalPosition),
      onPanEnd: (_) => onDragEnd(linkPaneId),
      child: aligned,
    );
  }

  /// Each state present among [linked] with how many hold it, in a fixed
  /// order.
  static List<(ProgramState, int)> _counts(List<Session> linked) {
    final counts = <ProgramState, int>{};
    for (final session in linked) {
      final state = session.programStatus.value!.state;
      counts[state] = (counts[state] ?? 0) + 1;
    }
    return [
      for (final state in _countedStates)
        if (counts[state] case final count?) (state, count),
    ];
  }

  /// `⏳ 2 · ❓ 1` — each state by its mark and count.
  static TextSpan _summary(List<(ProgramState, int)> counts) => TextSpan(
    children: [
      for (final (i, (state, count)) in counts.indexed) ...[
        if (i > 0) const TextSpan(text: ' · '),
        TextSpan(text: statusMark(state), style: PaneBar.emojiStyle),
        TextSpan(text: ' $count'),
      ],
    ],
  );

  /// `2 working · 1 blocked` — the same counts in words, for a screen reader.
  static String _summaryWords(List<(ProgramState, int)> counts) =>
      [for (final (state, count) in counts) '$count ${state.name}'].join(' · ');

  Widget _body(List<Session> linked) {
    if (linked.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            emptyMessage,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _fontSize, color: theme.brightBlack),
          ),
        ),
      );
    }
    return LinkStage(
      sessions: linked,
      palette: LinkPalette.of(theme),
      // A new theme or seed is a new stage: the old picture is let go
      // whole.
      key: ValueKey((controls.theme, controls.seed)),
      createDisplay: linkDisplayFor(controls.theme, seed: controls.seed),
      onSelect: onSelect,
    );
  }

  /// The same blend [PaneView] marks focus with, so the two kinds of pane
  /// read as one family.
  Color get _accent =>
      Color.lerp(theme.background, theme.blue, PaneView.focusAccentStrength)!;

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
