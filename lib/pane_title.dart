/// Whether [value] looks like a filesystem path — a POSIX path starting
/// with `/`, or a Windows path starting with a drive letter (`C:\` or
/// `C:/`). Used to tell the shell's own idle-prompt directory announcement
/// (see shell_prompt_hook.dart) apart from a running program's own OSC
/// title, which never looks like a path — [Session.terminal]'s
/// `onIconChange` leans on this to keep the last real directory in [name]
/// once a program like Claude Code starts overwriting [activity] with its
/// own message.
///
/// A slash command's title (`/minuial morning-start ritual`) starts with `/`
/// too, but its first word is followed by a space before any second `/`, so
/// it is not taken for a path. A top-level folder whose own name holds a
/// space (`/My Drive/x`) is the one path this turns away.
bool looksLikePath(String value) {
  if (_slashCommand.hasMatch(value)) return false;
  return value.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(value);
}

final _slashCommand = RegExp(r'^/[^\s/]+\s');

/// [path]'s last path segment — `orthanc` for `/Users/larry/orthanc` — for
/// display, falling back to [path] itself when there is no segment (the
/// filesystem root, `/`).
String _lastPathSegment(String path) {
  final segments = path
      .split(RegExp(r'[\\/]'))
      .where((segment) => segment.isNotEmpty);
  return segments.isEmpty ? path : segments.last;
}

/// Combines a session's manual name, program-set name, and current
/// activity into one line for [PaneBar]. [manualName] — set by the user via
/// [PaneBar]'s rename control, never by the running program — prefixes
/// whatever [name] and [activity] already combine to, when set. See
/// docs/superpowers/specs/2026-07-23-orthanc-pane-rename-design.md and
/// docs/superpowers/specs/2026-07-22-orthanc-pane-title-design.md.
///
/// Claude Code sets its title via OSC 0, which sets [name] and [activity]
/// to the identical string in one call (confirmed empirically — see the
/// pane-title spec's "Verified 2026-07-22" note) — so a [name] equal to
/// [activity] is treated the same as an empty one, or the pane bar would
/// show the value twice. Once they differ because [name] still holds the
/// last real directory while [activity] has moved on to Claude's own
/// message, only [name]'s last path segment is shown — the combined line
/// reads `orthanc — Compacting…`, not the whole absolute path glued to a
/// program's message.
String paneTitle({
  required String name,
  required String activity,
  String manualName = '',
}) {
  final displayName = looksLikePath(name) ? _lastPathSegment(name) : name;
  final base = (name.isEmpty || name == activity)
      ? activity
      : '$displayName — $activity';
  if (manualName.isEmpty) return base;
  return '$manualName — $base';
}

/// What the Link pane calls a session: the name the user gave its pane, else
/// its project — the last part of the folder its shell last announced in
/// [name] — else the program by its file name. Never the running program's
/// own title, which changes as it works and says what it is doing, not
/// where.
String linkName({
  required String name,
  required String manualName,
  required String executable,
}) {
  if (manualName.isNotEmpty) return manualName;
  if (looksLikePath(name)) return _lastPathSegment(name);
  return _lastPathSegment(executable).replaceFirst(_executableSuffix, '');
}

/// What the Git pane calls a session: the name the user gave its pane, else
/// what its program says it is on, without the mark Claude Code puts ahead
/// of that. A bare shell, whose title is only its folder, goes by its
/// [executable]'s name.
String agentName({
  required String manualName,
  required String activity,
  required String executable,
}) {
  if (manualName.isNotEmpty) return manualName;
  final task = activity.replaceFirst(_leadingMark, '');
  if (task.isNotEmpty && !looksLikePath(activity)) return task;
  return _lastPathSegment(executable).replaceFirst(_executableSuffix, '');
}

/// Anything ahead of the first letter or digit.
final _leadingMark = RegExp(r'^[^\p{L}\p{N}]+', unicode: true);

/// A Windows program's file extension, left off its name.
final _executableSuffix = RegExp(r'\.exe$', caseSensitive: false);
