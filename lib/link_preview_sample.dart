import 'package:flutter/widgets.dart';

import 'link_preview.dart';
import 'link_preview_card.dart';
import 'link_preview_hover.dart';
import 'pane_view.dart';
import 'settings.dart';
import 'terminal_color_schemes.dart';
import 'terminal_font_families.dart';

/// A fixed example of the hover card, shown in Settings under the link
/// preview checkbox so the feature can be judged before it is switched on.
///
/// Built in, never fetched: loading a real page to decorate Settings would
/// tell that site the user's address while the setting is still off — the
/// very thing the checkbox guards. It draws the same [LinkPreviewCard] the
/// hover does, in the pending [scheme] and font, so it cannot drift from the
/// real look. While [enabled] is false it stays in place, greyed out.
class LinkPreviewSample extends StatelessWidget {
  const LinkPreviewSample({
    super.key,
    required this.enabled,
    required this.scheme,
    required this.fontFamily,
    required this.fontSize,
  });

  static const siteName = 'GitHub';
  static const title = 'LarryHsiao/orthanc';
  static const description =
      'A Flutter desktop terminal that holds several shells in one window, '
      'split by hotkey.';
  static const address = 'https://github.com/LarryHsiao/orthanc';

  /// How far the card fades while link preview is off.
  static const disabledOpacity = 0.4;

  final bool enabled;
  final TerminalColorScheme scheme;
  final String fontFamily;
  final double fontSize;

  /// The card draws only the preview and the link; the cell is where the
  /// hover places a card, which a fixed sample has no use for.
  HoveredPreview _hovered() => HoveredPreview(
    url: Uri.parse(address),
    preview: const LinkPreview(
      siteName: siteName,
      title: title,
      description: description,
    ),
    cell: Rect.zero,
  );

  @override
  Widget build(BuildContext context) {
    final theme = terminalThemeFor(scheme);
    return Opacity(
      opacity: enabled ? 1 : disabledOpacity,
      child: LinkPreviewCard(
        hovered: _hovered(),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: fontSize,
          fontFamilyFallback: terminalFontFamilyFallback,
        ),
        background: Color.lerp(
          theme.background,
          theme.foreground,
          PaneView.linkCardTint,
        )!,
        foreground: theme.foreground,
        border: Color.lerp(
          theme.background,
          theme.foreground,
          PaneView.linkCardBorderTint,
        )!,
      ),
    );
  }
}
