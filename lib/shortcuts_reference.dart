/// One row of the Keyboard Shortcuts reference: what an action does, and the
/// key combination that triggers it on the current platform.
class ShortcutEntry {
  const ShortcutEntry(this.label, this.keys);

  final String label;
  final String keys;
}

/// Every pane shortcut bound in `paneAction` (split_shortcuts.dart) and the
/// app menu's New Window, Link Pane and Git Pane items, labelled for display,
/// plus Copy/Paste — bound in `paneAction` on Windows, but left to xterm's own
/// keytab on macOS, where it is listed here only for discoverability. Branches by platform the same
/// way `paneAction` itself does — mac symbols vs Windows chord text.
List<ShortcutEntry> paneShortcuts({required bool isWindows}) {
  if (isWindows) {
    const quakeToggle = ShortcutEntry('Toggle quake window', 'Ctrl+`');
    return const [
      ShortcutEntry('New window', 'Ctrl+N'),
      quakeToggle,
      ShortcutEntry('Split right', 'Shift+Alt+='),
      ShortcutEntry('Split down', 'Shift+Alt+-'),
      ShortcutEntry('Close pane', 'Ctrl+Shift+W'),
      ShortcutEntry('Move focus left', 'Alt+Left'),
      ShortcutEntry('Move focus right', 'Alt+Right'),
      ShortcutEntry('Move focus up', 'Alt+Up'),
      ShortcutEntry('Move focus down', 'Alt+Down'),
      ShortcutEntry('Collapse/expand pane', 'Shift+Alt+Z'),
      ShortcutEntry('Open link pane', 'Ctrl+Shift+L'),
      ShortcutEntry('Open git pane', 'Ctrl+Shift+G'),
      ShortcutEntry('Copy', 'Ctrl+Shift+C'),
      ShortcutEntry('Paste', 'Ctrl+V'),
      ShortcutEntry('Enlarge text', 'Ctrl+='),
      ShortcutEntry('Shrink text', 'Ctrl+-'),
      ShortcutEntry('Reset text size', 'Ctrl+0'),
    ];
  }
  const quakeToggle = ShortcutEntry('Toggle quake window', '⌘`');
  return const [
    ShortcutEntry('New window', '⌘N'),
    quakeToggle,
    ShortcutEntry('Split right', '⌘D'),
    ShortcutEntry('Split down', '⌘⇧D'),
    ShortcutEntry('Close pane', '⌘W'),
    ShortcutEntry('Move focus left', '⌘⌥←'),
    ShortcutEntry('Move focus right', '⌘⌥→'),
    ShortcutEntry('Move focus up', '⌘⌥↑'),
    ShortcutEntry('Move focus down', '⌘⌥↓'),
    ShortcutEntry('Collapse/expand pane', '⌘⇧⏎'),
    ShortcutEntry('Open link pane', '⌘⇧L'),
    ShortcutEntry('Open git pane', '⌘⇧G'),
    ShortcutEntry('Copy', '⌘C'),
    ShortcutEntry('Paste', '⌘V'),
    ShortcutEntry('Enlarge text', '⌘+'),
    ShortcutEntry('Shrink text', '⌘-'),
    ShortcutEntry('Reset text size', '⌘0'),
  ];
}
