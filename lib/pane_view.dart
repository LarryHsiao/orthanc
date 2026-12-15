import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xterm/xterm.dart';

import 'copy_marker.dart';
import 'copy_marker_chips.dart';
import 'hyperlink.dart';
import 'layout_node.dart';
import 'link_preview_card.dart';
import 'link_preview_hover.dart';
import 'link_preview_source.dart';
import 'pane_bar.dart';
import 'session.dart';
import 'session_clipboard.dart';
import 'session_path.dart';
import 'terminal_clipboard_shortcuts.dart';
import 'terminal_font_families.dart';

/// One pane: its bar, and the terminal beneath — unless [collapsed], in
/// which case only the bar renders, at its own fixed height, and the
/// terminal is skipped entirely. A pane's [Session] outlives this widget
/// either way.
///
/// When [focused], an accent border is painted over the pane's bounds — see
/// [focusBorderKey] for why it is an overlay rather than a decoration. An
/// unfocused, uncollapsed pane that needs attention (see
/// [Session.needsAttention]) carries the same overlay in
/// [attentionBorderKey], framing its body while [PaneBar] fills its bar.
class PaneView extends StatefulWidget {
  const PaneView({
    super.key,
    required this.session,
    required this.focused,
    required this.onFocus,
    required this.onKeyEvent,
    required this.canCollapse,
    required this.collapsed,
    required this.theme,
    required this.fontFamily,
    required this.fontSize,
    required this.onToggleCollapse,
    required this.onExpand,
    required this.canDrag,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.isDropTarget,
    required this.isBeingDragged,
    required this.dropSide,
    required this.isFileDropTarget,
    this.linkPreview,
  });

  /// The focus border is painted *over* the pane, never around it. xterm
  /// sizes its cell grid to the box it is handed, so a border that consumed
  /// layout would reflow the pty — and resize every running program — each
  /// time focus moved between panes.
  static const focusBorderKey = Key('pane-focus-border');

  static const focusBorderWidth = 2.0;

  /// Same reasoning as [focusBorderKey] — painted over the pane, never
  /// around it, so the pty never reflows when the flag flips.
  static const attentionBorderKey = Key('pane-attention-border');

  static const attentionBorderWidth = 3.0;

  /// How far the focus accent travels from the terminal's background toward
  /// the palette's blue. The raw blue out-shouts the text it frames; below
  /// about a half the mark sinks back toward the eye's floor, and a dark
  /// palette's blue reaches its own background first.
  static const focusAccentStrength = 0.6;

  /// How far the attention accent travels from the terminal's background
  /// toward the palette's yellow. Run hotter than [focusAccentStrength]:
  /// focus frames text it must not out-shout, while attention exists to be
  /// seen from the corner of the eye and is meant to out-shout.
  static const attentionAccentStrength = 0.85;

  /// How far a copy-marker chip travels from the terminal's background
  /// toward the palette's yellow, and how far its hover state goes on toward
  /// white. Warm, so it is told apart from the blue of an ordinary link.
  static const copyChipStrength = 0.85;
  static const copyChipHoverLift = 0.3;

  /// How far a link preview card's fill and its border travel from the
  /// terminal's background toward its foreground: enough to lift the card off
  /// the text beneath it without leaving the scheme's palette.
  static const linkCardTint = 0.12;
  static const linkCardBorderTint = 0.35;

  /// How long a chip reads "Copied" after its block lands on the clipboard.
  static const copiedFlash = Duration(milliseconds: 1500);

  final Session session;
  final bool focused;
  final VoidCallback onFocus;
  final FocusOnKeyEventCallback onKeyEvent;
  final bool canCollapse;
  final bool collapsed;
  final TerminalTheme theme;
  final String fontFamily;
  final double fontSize;
  final VoidCallback onToggleCollapse;

  /// Fired by a double-click on the bar — expands this pane to fill its
  /// column, collapsing its siblings there (or restores even shares, on
  /// the already-sole-expanded pane).
  final VoidCallback onExpand;

  final bool canDrag;
  final void Function(String id) onDragStart;
  final void Function(String id, Offset globalPosition) onDragUpdate;
  final void Function(String id) onDragEnd;

  /// Whether a dragged pane is currently hovering over this one — paints
  /// the same style of overlay [focusBorderKey] does, in the drag
  /// accent.
  final bool isDropTarget;

  /// Whether this pane is the one currently being dragged — dims via a
  /// bare [Opacity] wrap rather than any layout change, so xterm never
  /// reflows mid-drag.
  final bool isBeingDragged;

  /// Same reasoning as [focusBorderKey] — painted over the pane, never
  /// around it, so the pty never reflows when a drag starts hovering.
  static const dropHighlightKey = Key('pane-drop-highlight');

  /// Which edge of this pane the drag is currently hovering, when
  /// [isDropTarget] is true — null means the centre dead-zone (the
  /// full-pane swap highlight applies instead).
  final Direction? dropSide;

  static const dropEdgeKey = Key('pane-drop-edge');

  /// Whether a file dragged in from outside the window is currently
  /// hovering over this pane — a separate flag from [isDropTarget], which
  /// answers the same question for a pane being dragged in *from* this
  /// window. Its own colour, deliberately distinct from the amber
  /// [dropHighlightKey] uses: amber already means "a pane will be swapped
  /// or moved here," and a file drop changes no layout at all — wearing
  /// the layout-drag colour would say something untrue.
  final bool isFileDropTarget;

  /// Where a hovered link's preview card comes from, or null — the default —
  /// for no preview at all: the pane then starts no timer and makes no
  /// request.
  final LinkPreviewSource? linkPreview;

  /// Same reasoning as [focusBorderKey] — painted over the pane, never
  /// around it, so the pty never reflows when a file starts hovering.
  static const fileDropHighlightKey = Key('pane-file-drop-highlight');

  @override
  State<PaneView> createState() => _PaneViewState();
}

class _PaneViewState extends State<PaneView> {
  final _terminalKey = GlobalKey<TerminalViewState>();
  MouseCursor _cursor = SystemMouseCursors.text;
  final _scroll = ScrollController();
  final _hoveredBlock = ValueNotifier<String?>(null);
  final _copiedBlock = ValueNotifier<String?>(null);
  Timer? _copiedTimer;

  // Reads widget.linkPreview when it fires, not when built, so a change of
  // settings reaches a pane that is already open.
  late final _linkHover = LinkPreviewHover(
    load: (url) => widget.linkPreview?.preview(url) ?? Future.value(),
  );

  @override
  void initState() {
    super.initState();
    // A scroll moves the link out from under the card.
    _scroll.addListener(_linkHover.clear);
  }

  @override
  void didUpdateWidget(PaneView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.linkPreview == null || widget.collapsed) _linkHover.clear();
  }

  @override
  void dispose() {
    _linkHover.dispose();
    _copiedTimer?.cancel();
    _scroll.dispose();
    _hoveredBlock.dispose();
    _copiedBlock.dispose();
    super.dispose();
  }

  // late final, not rebuilt in build(): TerminalView.didUpdateWidget
  // reassigns its ShortcutManager's shortcuts on every rebuild, and fresh
  // SingleActivator instances on every frame would defeat that setter's
  // own equality-based no-op guard, invalidating the shortcut index for no
  // reason. null on every platform but macOS — see terminalClipboardShortcuts.
  late final _shortcuts = terminalClipboardShortcuts(
    isMacOS: Platform.isMacOS,
    defaults: defaultTerminalShortcuts,
  );

  @override
  Widget build(BuildContext context) {
    // Listener sees every pointer down regardless of the gesture arena; a
    // GestureDetector here would compete with xterm's own tap recognizer and
    // routinely lose it on a brisk click.
    return Listener(
      onPointerDown: (_) {
        _linkHover.clear();
        widget.onFocus();
      },
      // The body took whatever constraints its parent gave before the Stack
      // stood between them; expand passes those through unchanged, rather
      // than loosening them and leaving the Column to shrink-wrap.
      child: Opacity(
        opacity: widget.isBeingDragged ? 0.5 : 1.0,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _paneBody(),
            if (widget.focused) _focusBorder(),
            // A collapsed pane has no body for the halo to frame — it
            // carries the bar's attention fill (PaneBar) alone. Focus
            // already wins by construction (gaining focus clears the
            // flag), but this gate does not lean on that ordering either.
            if (!widget.focused && !widget.collapsed) _attentionBorder(),
            if (widget.isDropTarget)
              widget.dropSide == null ? _dropHighlight() : _dropEdge(),
            if (widget.isFileDropTarget) _fileDropHighlight(),
          ],
        ),
      ),
    );
  }

  Widget _paneBody() {
    return Column(
      children: [
        GestureDetector(
          onTap: widget.canCollapse ? widget.onToggleCollapse : null,
          onDoubleTap: widget.canCollapse ? widget.onExpand : null,
          child: PaneBar(
            session: widget.session,
            focused: widget.focused,
            accent: _accent,
            attentionAccent: _attentionAccent,
            canCollapse: widget.canCollapse,
            collapsed: widget.collapsed,
            canDrag: widget.canDrag,
            onDragStart: widget.onDragStart,
            onDragUpdate: widget.onDragUpdate,
            onDragEnd: widget.onDragEnd,
          ),
        ),
        if (!widget.collapsed)
          Expanded(
            // xterm's RenderTerminal never clips its own paint, so a scroll
            // can draw rows past its box and into PaneBar above it. Clip
            // explicitly rather than rely on that render object doing it.
            child: ClipRect(
              // Not a gesture handler — Actions/Shortcuts register no
              // GestureRecognizer and hit-test nothing, so this does not
              // reintroduce the tap-arena hazard the Listener above this
              // whole subtree exists to avoid. Its only job: catch
              // PanePasteIntent and PaneCopyIntent, which _shortcuts routes
              // Cmd+V and Cmd+C to on macOS, before they can fall through
              // anywhere else — xterm's own TerminalActions, nested inside
              // TerminalView below, has no handler for these Intent types
              // and is walked straight past.
              child: Actions(
                actions: {
                  PaneCopyIntent: CallbackAction<PaneCopyIntent>(
                    onInvoke: (_) => copySelection(widget.session),
                  ),
                  PanePasteIntent: CallbackAction<PanePasteIntent>(
                    onInvoke: (_) => pasteIntoSession(
                      widget.session,
                      isWindows: Platform.isWindows,
                    ),
                  ),
                },
                child: MouseRegion(
                  onHover: _onHover,
                  onExit: (_) {
                    _hoveredBlock.value = null;
                    _linkHover.clear();
                    _setCursor(SystemMouseCursors.text);
                  },
                  child: Stack(
                    children: [
                      Positioned.fill(child: _terminalView()),
                      Positioned.fill(child: _copyChips()),
                      _linkPreviewCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _terminalView() => TerminalView(
    key: _terminalKey,
    widget.session.terminal,
    scrollController: _scroll,
    controller: widget.session.terminalController,
    focusNode: widget.session.focusNode,
    onKeyEvent: (node, event) {
      _linkHover.clear();
      return widget.onKeyEvent(node, event);
    },
    onTapUp: _onTapUp,
    onSecondaryTapUp: _onSecondaryTapUp,
    mouseCursor: _cursor,
    theme: widget.theme,
    shortcuts: _shortcuts,
    // See terminalFontFamilyFallback's doc comment for why
    // this list is shaped and ordered the way it is.
    textStyle: TerminalStyle(
      fontFamily: widget.fontFamily,
      fontSize: widget.fontSize,
      fontFamilyFallback: terminalFontFamilyFallback,
    ),
  );

  /// The hovered link's card, in the terminal's own face and palette.
  Widget _linkPreviewCard() {
    return LinkPreviewOverlay(
      hover: _linkHover,
      // Read when the card is built, like the hover's load.
      ticketKey: (url) => widget.linkPreview?.ticketKey?.call(url),
      textStyle: TextStyle(
        fontFamily: widget.fontFamily,
        fontSize: widget.fontSize,
        fontFamilyFallback: terminalFontFamilyFallback,
      ),
      background: Color.lerp(
        widget.theme.background,
        widget.theme.foreground,
        PaneView.linkCardTint,
      )!,
      foreground: widget.theme.foreground,
      border: Color.lerp(
        widget.theme.background,
        widget.theme.foreground,
        PaneView.linkCardBorderTint,
      )!,
    );
  }

  /// The chips painted over `⧉ copy:<name>` markers. Click-through, so the
  /// tap handler beneath still does the copying.
  Widget _copyChips() {
    final background = _chipTint(widget.theme.yellow);
    return CopyMarkerChips(
      terminal: widget.session.terminal,
      scrollController: _scroll,
      geometry: () => terminalGeometry(_terminalKey),
      textStyle: TextStyle(
        fontFamily: widget.fontFamily,
        fontSize: widget.fontSize,
        fontFamilyFallback: terminalFontFamilyFallback,
      ),
      background: background,
      hoverBackground: Color.lerp(
        background,
        Colors.white,
        PaneView.copyChipHoverLift,
      )!,
      copiedBackground: _chipTint(widget.theme.green),
      foreground: widget.theme.background,
      hovered: _hoveredBlock,
      copied: _copiedBlock,
    );
  }

  /// The terminal background carried [PaneView.copyChipStrength] of the way
  /// toward [toward] — how every chip state takes its colour from the palette.
  Color _chipTint(Color toward) =>
      Color.lerp(widget.theme.background, toward, PaneView.copyChipStrength)!;

  Widget _focusBorder() => _overlayBorder(
    key: PaneView.focusBorderKey,
    color: _accent,
    width: PaneView.focusBorderWidth,
  );

  Widget _attentionBorder() {
    return ValueListenableBuilder(
      valueListenable: widget.session.needsAttention,
      builder: (context, needsAttention, child) => needsAttention
          ? _overlayBorder(
              key: PaneView.attentionBorderKey,
              color: _attentionAccent,
              width: PaneView.attentionBorderWidth,
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _dropHighlight() =>
      _dropFill(key: PaneView.dropHighlightKey, color: Colors.amber);

  Widget _fileDropHighlight() => _dropFill(
    key: PaneView.fileDropHighlightKey,
    color: Colors.lightGreenAccent,
  );

  /// The shared shape behind [_dropHighlight] and [_fileDropHighlight] — a
  /// full-pane tinted fill with a matching border, in whichever [color]
  /// tells the two kinds of hover apart. [Positioned.fill] and
  /// [IgnorePointer] are load-bearing, not decoration: this paints over the
  /// pane rather than consuming layout, the same constraint [focusBorderKey]
  /// documents, so xterm never reflows while a drag or drop hovers.
  Widget _dropFill({required Key key, required Color color}) => Positioned.fill(
    child: IgnorePointer(
      child: DecoratedBox(
        key: key,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          border: Border.all(color: color, width: 2),
        ),
      ),
    ),
  );

  Widget _dropEdge() {
    final side = widget.dropSide!;
    final horizontal = side == Direction.left || side == Direction.right;
    return Positioned.fill(
      child: Align(
        alignment: switch (side) {
          Direction.left => Alignment.centerLeft,
          Direction.right => Alignment.centerRight,
          Direction.up => Alignment.topCenter,
          Direction.down => Alignment.bottomCenter,
        },
        child: FractionallySizedBox(
          widthFactor: horizontal ? dropEdgeBand : 1,
          heightFactor: horizontal ? 1 : dropEdgeBand,
          child: IgnorePointer(
            child: DecoratedBox(
              key: PaneView.dropEdgeKey,
              decoration: BoxDecoration(
                color: Colors.lightBlueAccent.withValues(alpha: 0.2),
                border: Border.all(color: Colors.lightBlueAccent, width: 2),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A border painted *over* the pane, never around it — see
  /// [focusBorderKey]'s doc comment for why an overlay rather than a
  /// decoration is required here.
  Widget _overlayBorder({
    required Key key,
    required Color color,
    required double width,
  }) {
    return Positioned.fill(
      child: IgnorePointer(
        child: DecoratedBox(
          key: key,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: width),
          ),
        ),
      ),
    );
  }

  /// The focus colour. Drawn from the terminal palette rather than the app's
  /// [ColorScheme], which is Flutter's stock light default and bears no
  /// relation to the terminal beneath it. The cursor colour would be the
  /// obvious pick, but every scheme deliberately shares one translucent grey
  /// there (see terminal_color_schemes.dart) — blue is the brightest field
  /// that actually varies with the user's choice.
  ///
  /// Blended back toward the palette's own background at
  /// [PaneView.focusAccentStrength], so the mark sits in the scheme rather
  /// than on top of it. Blended rather than made translucent: the accent
  /// paints over the terminal at the border and over nothing at the bar, so
  /// an alpha would composite differently in the two places.
  Color get _accent => Color.lerp(
    widget.theme.background,
    widget.theme.blue,
    PaneView.focusAccentStrength,
  )!;

  /// The attention colour. Yellow rather than red: every scheme's yellow
  /// field reads as a consistent warm gold that says "wants you", while red
  /// ranges from crimson to Monokai's magenta and already carries "failed" —
  /// the wrong meaning for a turn that finished cleanly. Blended for the
  /// same reason as [_accent]: it paints over the terminal at the halo and
  /// over nothing at the bar, so an alpha would composite differently in
  /// the two places.
  Color get _attentionAccent => Color.lerp(
    widget.theme.background,
    widget.theme.yellow,
    PaneView.attentionAccentStrength,
  )!;

  void _onHover(PointerHoverEvent event) {
    final state = _terminalKey.currentState;
    if (state == null) return;
    final offset = state.renderTerminal.getCellOffset(event.localPosition);
    final launchable =
        _isLinkModifierHeld() && _launchableHyperlinkAt(offset) != null;
    final marker = _copyMarkerAt(offset);
    _hoveredBlock.value = marker;
    _setCursor(
      launchable || marker != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.text,
    );
    _previewLinkAt(offset);
  }

  /// Tells the hover which previewable link, if any, the pointer is on — with
  /// the cell it was met in, which the card is placed beside. Any link, whether or not the
  /// open-link modifier is held: the card is a look, the click is the act.
  void _previewLinkAt(CellOffset offset) {
    final geometry = terminalGeometry(_terminalKey);
    final raw = widget.linkPreview == null
        ? null
        : _launchableHyperlinkAt(offset);
    // Not Uri.tryParse(raw ?? ''): the empty string parses to an empty Uri,
    // which is not null and would make every cell look like a link.
    final link = raw == null ? null : Uri.tryParse(raw);
    if (link == null || geometry == null) {
      _linkHover.pointerOver(null, Rect.zero);
      return;
    }
    final cell = geometry.offsetOf(offset) & geometry.cellSize;
    _linkHover.pointerOver(link, cell);
  }

  void _onTapUp(TapUpDetails details, CellOffset offset) {
    final block = _copyMarkerAt(offset);
    if (block != null) {
      _copyBlock(block);
      return;
    }
    if (!_isLinkModifierHeld()) return;
    final uri = _launchableHyperlinkAt(offset);
    if (uri == null) return;
    launchUrl(Uri.parse(uri));
  }

  /// Copy/Paste independent of the keyboard: a gesture, not a shortcut, so
  /// it needs no shell convention and no cooperation from xterm's own
  /// shortcut manager or IME composing state.
  Future<void> _onSecondaryTapUp(
    TapUpDetails details,
    CellOffset offset,
  ) async {
    widget.onFocus();
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      details.globalPosition & Size.zero,
      Offset.zero & overlay.size,
    );
    final action = await showMenu<_ClipboardMenuAction>(
      context: context,
      position: position,
      items: [
        PopupMenuItem(
          value: _ClipboardMenuAction.copy,
          enabled: widget.session.terminalController.selection != null,
          child: const Text('Copy'),
        ),
        PopupMenuItem(
          value: _ClipboardMenuAction.copyPath,
          enabled: sessionPath(widget.session.name.value) != null,
          child: const Text('Copy Path'),
        ),
        const PopupMenuItem(
          value: _ClipboardMenuAction.paste,
          child: Text('Paste'),
        ),
      ],
    );
    switch (action) {
      case _ClipboardMenuAction.copy:
        copySelection(widget.session);
      case _ClipboardMenuAction.copyPath:
        _copyPath();
      case _ClipboardMenuAction.paste:
        await pasteIntoSession(widget.session, isWindows: Platform.isWindows);
      case null:
        break;
    }
  }

  // Guarded by sessionPath rather than copying session.name.value blind —
  // a running program's own OSC title (not a path) must never reach the
  // clipboard in the directory's place.
  void _copyPath() {
    final path = sessionPath(widget.session.name.value);
    if (path == null) return;
    Clipboard.setData(ClipboardData(text: path));
  }

  void _setCursor(MouseCursor cursor) {
    if (cursor == _cursor) return;
    setState(() => _cursor = cursor);
  }

  bool _isLinkModifierHeld() {
    final keys = HardwareKeyboard.instance;
    return isHyperlinkModifierPressed(
      isWindows: Platform.isWindows,
      isControlPressed: keys.isControlPressed,
      isMetaPressed: keys.isMetaPressed,
    );
  }

  String? _copyMarkerAt(CellOffset offset) =>
      copyMarkerAtCell(widget.session.terminal.buffer, offset);

  /// A bare click on a `⧉ copy:<name>` marker puts that block's file on the
  /// clipboard — the program's own text, free of the gutter and hard wraps a
  /// drag-selection of its drawn output would carry.
  void _copyBlock(String name) {
    final text = readCopyBlock(name);
    if (text == null) return;
    Clipboard.setData(ClipboardData(text: text));
    _flashCopied(name);
  }

  void _flashCopied(String name) {
    _copiedBlock.value = name;
    _copiedTimer?.cancel();
    _copiedTimer = Timer(PaneView.copiedFlash, () => _copiedBlock.value = null);
  }

  String? _launchableHyperlinkAt(CellOffset offset) {
    final uri = widget.session.terminal.hyperlinkAt(offset);
    return isLaunchableHyperlink(uri) ? uri : null;
  }
}

enum _ClipboardMenuAction { copy, copyPath, paste }
