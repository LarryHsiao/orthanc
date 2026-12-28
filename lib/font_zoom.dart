import 'settings.dart';
import 'settings_validation.dart';
import 'terminal_font_families.dart';

/// Which way a font size chord moves the terminal text.
enum FontZoom { larger, smaller, reset }

/// [settings] with the terminal font size moved one step, or returned to the
/// unset default; null when nothing would change, so there is nothing to save.
Settings? zoomedSettings(Settings settings, FontZoom zoom) {
  final current = clampFontSize(
    settings.fontSize ?? defaultTerminalFontSize,
  ).roundToDouble();
  final size = switch (zoom) {
    FontZoom.larger => clampFontSize(current + 1),
    FontZoom.smaller => clampFontSize(current - 1),
    FontZoom.reset => null,
  };
  final unchanged = size == null ? settings.fontSize == null : size == current;
  return unchanged ? null : settings.withFontSize(size);
}
