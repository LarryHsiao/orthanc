import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'layout_node.dart';
import 'link_cat.dart';
import 'link_cat_coat.dart';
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
import 'program_status.dart';
import 'session.dart';
import 'settings.dart';
import 'tool_pane.dart';

/// How much of the window's height a newly docked Link pane takes.
const linkPaneShare = 0.28;

/// The settings to keep once the Link pane is [open] or closed, or null
/// when nothing needs writing — the state is already noted. The quake
/// window keeps its own note, apart from ordinary windows'.
Settings? linkOpenChange(
  Settings settings, {
  required bool open,
  required bool quake,
}) {
  if (settings.linkOpenIn(quake: quake) == open) return null;
  return settings.withLinkOpen(open, quake: quake);
}

/// The settings to keep once [theme] is chosen for the Link pane, or null
/// when it is the one shown. The Cat theme's cat gets its coat, drawn from
/// [random], the first time it is chosen, and keeps it.
Settings? linkThemeChange(
  Settings settings,
  LinkTheme theme, {
  required Random random,
}) {
  if (settings.linkTheme == theme) return null;
  final newCat = theme == LinkTheme.cat && settings.catCoat == null;
  return settings.withLink(
    theme: theme,
    catCoat: newCat ? CatCoat.adopted(random) : null,
  );
}

/// Seeds are drawn from below this.
const seedRange = 1 << 31;

/// The seed this run of the app rolls its village and its convoy from: a
/// new one at every launch, and the same however often the pane is closed
/// and opened.
final seedOfThisRun = Random().nextInt(seedRange);

/// How the Link pane makes the picture for [theme]; the Village and the
/// Night Road's vehicles are rolled from [seed], and the cat wears [coat].
LinkDisplay Function() linkDisplayFor(
  LinkTheme theme, {
  required int seed,
  required CatCoat coat,
}) => switch (theme) {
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
  LinkTheme.cat => () => CatHome(coat: coat),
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
    required this.coat,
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

  /// What the Cat theme's cat wears.
  final CatCoat coat;
}

/// A standalone pane showing every session in the window that reports its
/// status (OSC 7501), so a glance tells which are working, blocked or done.
///
/// It holds no session of its own and takes no typing: keys reach the
/// window's pane shortcuts through [slot] and nothing else. A session
/// that never reports is not listed, and one whose pane closes leaves.
class LinkPaneView extends StatelessWidget {
  const LinkPaneView({
    super.key,
    required this.sessions,
    required this.controls,
    required this.slot,
    required this.onSelect,
  });

  /// The bar's title: the theme shown, and a mark that it opens a menu.
  static String titleFor(LinkTheme theme) => '◉ ${theme.label} ▾';

  static const close = 'Close Link Pane';

  /// The edges its wide, low pictures suit.
  static const _edges = [DockEdge.top, DockEdge.bottom];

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
  final ToolPaneSlot slot;

  /// Asked for when a listed session is clicked: focus that session's pane.
  final void Function(String sessionId) onSelect;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: sessions,
      builder: (context, all, _) => ListenableBuilder(
        listenable: Listenable.merge([
          for (final session in all) ...[
            session.programStatus,
            session.name,
            session.manualName,
          ],
        ]),
        builder: (context, _) => _pane(_linked(all)),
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
      return slot.onKeyEvent(node, event);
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

  Widget _pane(List<Session> linked) {
    final counts = _counts(linked);
    return ToolPane(
      slot: slot,
      onKeyEvent: _onKey,
      title: titleFor(controls.theme),
      trailing: (style) => Text.rich(
        _summary(counts),
        semanticsLabel: _summaryWords(counts),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
      menuItems: _menuItems,
      body: (context) => _body(linked),
    );
  }

  /// The themes to choose among, then where the pane may move, then
  /// closing it. Each item carries what choosing it does.
  List<PopupMenuEntry<VoidCallback>> _menuItems() => [
    for (final theme in LinkTheme.values)
      CheckedPopupMenuItem(
        value: () => controls.onTheme(theme),
        checked: theme == controls.theme,
        child: Text(theme.label),
      ),
    const PopupMenuDivider(),
    for (final edge in _edges)
      if (controls.edge != edge)
        toolMenuItem(moveLabel(edge), () => controls.onMove(edge)),
    toolMenuItem(close, controls.onClose),
  ];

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
            style: TextStyle(
              fontSize: ToolPane.fontSize,
              color: slot.theme.brightBlack,
            ),
          ),
        ),
      );
    }
    return LinkStage(
      sessions: linked,
      palette: LinkPalette.of(slot.theme),
      // A new theme, seed or coat is a new stage: the old picture is let go
      // whole.
      key: ValueKey((controls.theme, controls.seed, controls.coat)),
      createDisplay: linkDisplayFor(
        controls.theme,
        seed: controls.seed,
        coat: controls.coat,
      ),
      onSelect: onSelect,
    );
  }
}
