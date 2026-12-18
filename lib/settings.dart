import 'layout_node.dart';
import 'link_theme.dart';

/// The named terminal color schemes a user may pick in Settings. The actual
/// xterm TerminalTheme each maps to lives in terminal_color_schemes.dart —
/// this file only needs the closed set of identifiers a preference can hold.
enum TerminalColorScheme {
  defaultScheme,
  whiteOnBlack,
  dracula,
  solarizedDark,
  solarizedLight,
  monokai,
  oneDark,
  nord,
  gruvboxDark,
}

/// The named terminal font families a user may pick in Settings. The actual
/// font-family string each maps to lives in terminal_font_families.dart —
/// this file only needs the closed set of identifiers a preference can hold.
enum TerminalFontFamily {
  defaultFamily,
  hackNerdFontMono,
  menlo,
  monaco,
  consolas,
  jetBrainsMono,
  firaCode,
  cascadiaCode,
  courierNew,
}

/// The default scrollback cap for a session's terminal, in lines — both
/// [Settings.historyLines]'s default and the value the dialog's hint text
/// shows.
const defaultHistoryLines = 10000;

/// The seed for [Settings.linkPreviewNever]: loopback and private-range
/// addresses (RFC 1918, link-local such as a cloud metadata service,
/// IPv6 loopback, and `user@` before the host), so hovering a link to a local
/// service never sends it a request. A bare decimal or hex IPv4 form is not
/// covered. Plain data — the user may edit or clear it in Settings.
const defaultLinkPreviewNever = [
  r'^https?://([^/?#]*@)?(localhost|127\.|10\.|192\.168\.|'
      r'172\.(1[6-9]|2\d|3[01])\.|169\.254\.|0\.0\.0\.0|\[::1\])',
];

/// The user's persisted preferences.
class Settings {
  const Settings({
    this.executablePath,
    this.colorScheme = TerminalColorScheme.defaultScheme,
    this.fontFamily = TerminalFontFamily.defaultFamily,
    this.fontSize,
    this.startQuakeAtLogin = false,
    this.historyLines = defaultHistoryLines,
    this.linkPreviewEnabled = false,
    this.linkPreviewNever = defaultLinkPreviewNever,
    this.linkPreviewOnly = const [],
    this.jiraSite,
    this.jiraEmail,
    this.linkEdge = DockEdge.top,
    this.linkTheme = LinkTheme.heartbeat,
    this.linkOpen = false,
    this.gitEdge = DockEdge.right,
    this.gitOpen = false,
  });

  final String? executablePath;
  final TerminalColorScheme colorScheme;
  final TerminalFontFamily fontFamily;
  final double? fontSize;
  final bool startQuakeAtLogin;

  /// How many lines of scrollback each new pane's terminal keeps. Only
  /// newly-spawned sessions pick up a change — see [Session.historyLines].
  final int historyLines;

  /// Whether hovering a link may fetch its page for a preview card. Off by
  /// default: the fetch reveals the user's IP to the linked site.
  final bool linkPreviewEnabled;

  /// Regex patterns, matched against the full URL; a match means "never
  /// preview". Wins over [linkPreviewOnly].
  final List<String> linkPreviewNever;

  /// Regex patterns, matched against the full URL. When non-empty, only a
  /// URL matching at least one is previewed; empty means "any".
  final List<String> linkPreviewOnly;

  /// The Jira Cloud site whose ticket links preview as tickets, as an https
  /// origin, or null when none is set up.
  final String? jiraSite;

  /// The account asked as. Its API token is not a setting: the operating
  /// system keeps it — see [JiraTokens].
  final String? jiraEmail;

  /// The edge a new Link pane docks along — the last one chosen.
  final DockEdge linkEdge;

  /// The picture a new Link pane opens on — the last one chosen, in any
  /// window.
  final LinkTheme linkTheme;

  /// Whether the Link pane was last left open, so a new window opens with
  /// it.
  final bool linkOpen;

  /// The edge a new Git pane docks along — the last one chosen.
  final DockEdge gitEdge;

  /// Whether the Git pane was last left open, so a new window opens with it.
  final bool gitOpen;

  /// These settings with the Link pane's [edge], [theme] or [open] state
  /// changed, and everything else kept.
  Settings withLink({DockEdge? edge, LinkTheme? theme, bool? open}) =>
      _with(linkEdge: edge, linkTheme: theme, linkOpen: open);

  /// These settings with the Git pane's [edge] or [open] state changed, and
  /// everything else kept.
  Settings withGit({DockEdge? edge, bool? open}) =>
      _with(gitEdge: edge, gitOpen: open);

  Settings _with({
    DockEdge? linkEdge,
    LinkTheme? linkTheme,
    bool? linkOpen,
    DockEdge? gitEdge,
    bool? gitOpen,
  }) => Settings(
    executablePath: executablePath,
    colorScheme: colorScheme,
    fontFamily: fontFamily,
    fontSize: fontSize,
    startQuakeAtLogin: startQuakeAtLogin,
    historyLines: historyLines,
    linkPreviewEnabled: linkPreviewEnabled,
    linkPreviewNever: linkPreviewNever,
    linkPreviewOnly: linkPreviewOnly,
    jiraSite: jiraSite,
    jiraEmail: jiraEmail,
    linkEdge: linkEdge ?? this.linkEdge,
    linkTheme: linkTheme ?? this.linkTheme,
    linkOpen: linkOpen ?? this.linkOpen,
    gitEdge: gitEdge ?? this.gitEdge,
    gitOpen: gitOpen ?? this.gitOpen,
  );
}

/// A blank path means "use the default" — normalized to null wherever a
/// path is read from disk or from user input.
String? normalizeExecutablePath(String? path) {
  final trimmed = path?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

Map<String, dynamic> settingsToJson(Settings settings) {
  return {
    'executablePath': settings.executablePath,
    'colorScheme': settings.colorScheme.name,
    'fontFamily': settings.fontFamily.name,
    'fontSize': settings.fontSize,
    'startQuakeAtLogin': settings.startQuakeAtLogin,
    'historyLines': settings.historyLines,
    'linkPreviewEnabled': settings.linkPreviewEnabled,
    'linkPreviewNever': settings.linkPreviewNever,
    'linkPreviewOnly': settings.linkPreviewOnly,
    'jiraSite': settings.jiraSite,
    'jiraEmail': settings.jiraEmail,
    'linkEdge': settings.linkEdge.name,
    'linkTheme': settings.linkTheme.name,
    'linkOpen': settings.linkOpen,
    'gitEdge': settings.gitEdge.name,
    'gitOpen': settings.gitOpen,
  };
}

Settings settingsFromJson(Map<String, dynamic> json) {
  return Settings(
    executablePath: normalizeExecutablePath(json['executablePath'] as String?),
    colorScheme: _colorSchemeFromName(json['colorScheme'] as String?),
    fontFamily: _fontFamilyFromName(json['fontFamily'] as String?),
    fontSize: (json['fontSize'] as num?)?.toDouble(),
    startQuakeAtLogin: json['startQuakeAtLogin'] as bool? ?? false,
    historyLines: json['historyLines'] as int? ?? defaultHistoryLines,
    linkPreviewEnabled: json['linkPreviewEnabled'] as bool? ?? false,
    linkPreviewNever: _patternList(
      json['linkPreviewNever'],
      fallback: defaultLinkPreviewNever,
    ),
    linkPreviewOnly: _patternList(json['linkPreviewOnly'], fallback: const []),
    jiraSite: json['jiraSite'] as String?,
    jiraEmail: json['jiraEmail'] as String?,
    linkEdge: DockEdge.values.asNameMap()[json['linkEdge']] ?? DockEdge.top,
    linkTheme:
        LinkTheme.values.asNameMap()[json['linkTheme']] ?? LinkTheme.heartbeat,
    linkOpen: json['linkOpen'] as bool? ?? false,
    gitEdge: DockEdge.values.asNameMap()[json['gitEdge']] ?? DockEdge.right,
    gitOpen: json['gitOpen'] as bool? ?? false,
  );
}

/// Decodes a persisted pattern list. A missing or non-list value takes
/// [fallback]; a real list keeps only its string entries, so an explicit
/// empty list stays empty — the user clearing the seeded list is a choice,
/// not a missing field.
List<String> _patternList(Object? raw, {required List<String> fallback}) {
  if (raw is! List) return fallback;
  return raw.whereType<String>().toList(growable: false);
}

TerminalColorScheme _colorSchemeFromName(String? name) {
  return TerminalColorScheme.values.firstWhere(
    (scheme) => scheme.name == name,
    orElse: () => TerminalColorScheme.defaultScheme,
  );
}

TerminalFontFamily _fontFamilyFromName(String? name) {
  return TerminalFontFamily.values.firstWhere(
    (family) => family.name == name,
    orElse: () => TerminalFontFamily.defaultFamily,
  );
}
