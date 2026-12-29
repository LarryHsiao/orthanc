import 'dart:io';

import 'package:flutter/material.dart';

import 'jira_draft.dart';
import 'jira_section.dart';
import 'jira_tickets.dart';
import 'jira_tokens.dart';
import 'link_preview_sample.dart';
import 'settings.dart';
import 'settings_store.dart';
import 'settings_validation.dart';
import 'terminal_color_schemes.dart';
import 'terminal_font_families.dart';
import 'terminal_preview.dart';

/// Opens the Settings dialog, letting the user override the executable each
/// new pane spawns.
Future<void> showSettingsDialog(
  BuildContext context, {
  required ValueNotifier<Settings> settings,
  required File file,
  required bool Function(String) exists,
  required String detectedDefault,
  required String version,
  required Future<void> Function(bool enabled) setLaunchAtLogin,
  required JiraTokens jiraTokens,
  required JiraTickets jiraTickets,
}) {
  return showDialog(
    context: context,
    builder: (_) => _SettingsDialog(
      settings: settings,
      file: file,
      exists: exists,
      detectedDefault: detectedDefault,
      version: version,
      setLaunchAtLogin: setLaunchAtLogin,
      jiraTokens: jiraTokens,
      jiraTickets: jiraTickets,
    ),
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({
    required this.settings,
    required this.file,
    required this.exists,
    required this.detectedDefault,
    required this.version,
    required this.setLaunchAtLogin,
    required this.jiraTokens,
    required this.jiraTickets,
  });

  final ValueNotifier<Settings> settings;
  final File file;
  final bool Function(String) exists;
  final String detectedDefault;
  final String version;
  final Future<void> Function(bool enabled) setLaunchAtLogin;
  final JiraTokens jiraTokens;
  final JiraTickets jiraTickets;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  static const _executablePathFieldKey = Key('executablePathField');
  static const _historyLinesFieldKey = Key('historyLinesField');
  static const _neverFieldKey = Key('linkPreviewNeverField');
  static const _onlyFieldKey = Key('linkPreviewOnlyField');

  late final _controller = TextEditingController(
    text: widget.settings.value.executablePath ?? '',
  );
  late final _historyLinesController = TextEditingController(
    text: '${widget.settings.value.historyLines}',
  );
  late final _neverController = TextEditingController(
    text: widget.settings.value.linkPreviewNever.join('\n'),
  );
  late final _onlyController = TextEditingController(
    text: widget.settings.value.linkPreviewOnly.join('\n'),
  );
  late var _linkPreviewEnabled = widget.settings.value.linkPreviewEnabled;
  late var _colorScheme = widget.settings.value.colorScheme;
  late var _fontFamily = widget.settings.value.fontFamily;
  late final _openedFontSize = widget.settings.value.fontSize;
  late var _fontSize = _openedFontSize;
  late var _startQuakeAtLogin = widget.settings.value.startQuakeAtLogin;
  late var _showStatusQuote = widget.settings.value.showStatusQuote;
  late final _jira = JiraDraft(
    site: widget.settings.value.jiraSite,
    email: widget.settings.value.jiraEmail,
    tokens: widget.jiraTokens,
    tickets: widget.jiraTickets,
  );
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    _historyLinesController.addListener(() => setState(() {}));
    _neverController.addListener(() => setState(() {}));
    _onlyController.addListener(() => setState(() {}));
    _jira.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _historyLinesController.dispose();
    _neverController.dispose();
    _onlyController.dispose();
    _jira.dispose();
    super.dispose();
  }

  bool get _valid => executableExists(_controller.text, exists: widget.exists);

  int? get _historyLines => parseHistoryLines(_historyLinesController.text);

  // Patterns are checked only while link preview is on: a hand-edited bad
  // pattern in a switched-off, uneditable field must not lock Save.
  PatternError? get _neverError =>
      _linkPreviewEnabled ? firstPatternError(_neverController.text) : null;

  PatternError? get _onlyError =>
      _linkPreviewEnabled ? firstPatternError(_onlyController.text) : null;

  bool get _canSave =>
      _valid &&
      _historyLines != null &&
      _neverError == null &&
      _onlyError == null &&
      !(_linkPreviewEnabled && _jira.siteInvalid) &&
      !_saving;

  double get _displayedFontSize =>
      clampFontSize(_fontSize ?? defaultTerminalFontSize).roundToDouble();

  bool get _fontIsDefault =>
      _fontFamily == TerminalFontFamily.defaultFamily && _fontSize == null;

  @override
  Widget build(BuildContext context) {
    // Nothing may dismiss the dialog while a save is under way.
    return PopScope(canPop: !_saving, child: _dialog(context));
  }

  Widget _dialog(BuildContext context) {
    return AlertDialog(
      title: const Text('Settings'),
      content: SizedBox(
        width: 380,
        child: _withSaveError(
          context,
          SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Startup executable path'),
                const SizedBox(height: 4),
                TextField(
                  key: _executablePathFieldKey,
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: 'default: ${widget.detectedDefault} (detected)',
                    errorText: _valid
                        ? null
                        : 'No file exists at this path — the old value is kept.',
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Scrollback history (lines)'),
                const SizedBox(height: 4),
                TextField(
                  key: _historyLinesFieldKey,
                  controller: _historyLinesController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: 'default: $defaultHistoryLines',
                    errorText: _historyLines != null
                        ? null
                        : 'Enter a whole number between $minHistoryLines and '
                              '$maxHistoryLines.',
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Terminal color scheme'),
                const SizedBox(height: 4),
                DropdownButton<TerminalColorScheme>(
                  value: _colorScheme,
                  isExpanded: true,
                  onChanged: (scheme) =>
                      setState(() => _colorScheme = scheme ?? _colorScheme),
                  items: [
                    for (final scheme in TerminalColorScheme.values)
                      DropdownMenuItem(
                        value: scheme,
                        child: Text(terminalColorSchemeLabel(scheme)),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Terminal font'),
                const SizedBox(height: 4),
                DropdownButton<TerminalFontFamily>(
                  value: _fontFamily,
                  isExpanded: true,
                  onChanged: (family) =>
                      setState(() => _fontFamily = family ?? _fontFamily),
                  items: [
                    for (final family in TerminalFontFamily.values)
                      DropdownMenuItem(
                        value: family,
                        child: Text(terminalFontFamilyLabel(family)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: _displayedFontSize <= minTerminalFontSize
                              ? null
                              : _decrementFontSize,
                        ),
                        Text('${_displayedFontSize.round()}'),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: _displayedFontSize >= maxTerminalFontSize
                              ? null
                              : _incrementFontSize,
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: _fontIsDefault ? null : _resetFont,
                      child: const Text('Reset font'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TerminalPreview(
                  scheme: _colorScheme,
                  fontFamily: terminalFontFamilyName(_fontFamily),
                  fontSize: _displayedFontSize,
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _startQuakeAtLogin,
                  onChanged: (checked) =>
                      setState(() => _startQuakeAtLogin = checked ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Start quake mode at login'),
                ),
                CheckboxListTile(
                  value: _showStatusQuote,
                  onChanged: (checked) =>
                      setState(() => _showStatusQuote = checked ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Show a quote in the status bar'),
                ),
                const Divider(height: 24),
                ..._linkPreviewSection(context),
                const Divider(height: 24),
                JiraSection(draft: _jira, enabled: _linkPreviewEnabled),
                const SizedBox(height: 8),
                Text(
                  'v${widget.version}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _controller.text.isEmpty ? null : _reset,
          child: const Text('Reset to default'),
        ),
        TextButton(
          onPressed: _colorScheme == TerminalColorScheme.defaultScheme
              ? null
              : _resetColorScheme,
          child: const Text('Reset scheme'),
        ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _canSave ? _save : null,
          child: const Text('Save'),
        ),
      ],
    );
  }

  /// [fields] with the save error, if any, pinned beneath them where it is
  /// in view however far they are scrolled.
  Widget _withSaveError(BuildContext context, Widget fields) {
    final error = _saveError;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(child: fields),
        if (error != null)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  void _reset() => _controller.clear();

  void _resetColorScheme() =>
      setState(() => _colorScheme = TerminalColorScheme.defaultScheme);

  void _incrementFontSize() =>
      setState(() => _fontSize = clampFontSize(_displayedFontSize + 1));

  void _decrementFontSize() =>
      setState(() => _fontSize = clampFontSize(_displayedFontSize - 1));

  void _resetFont() => setState(() {
    _fontFamily = TerminalFontFamily.defaultFamily;
    _fontSize = null;
  });

  List<Widget> _linkPreviewSection(BuildContext context) {
    final caption = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: Colors.grey);
    return [
      ..._linkPreviewToggle(caption),
      const SizedBox(height: 16),
      ..._patternField(
        label: 'Never preview (regex, one per line)',
        fieldKey: _neverFieldKey,
        controller: _neverController,
        error: _neverError,
        hint: defaultLinkPreviewNever.first,
      ),
      const SizedBox(height: 16),
      ..._patternField(
        label: 'Only preview (regex, one per line)',
        fieldKey: _onlyFieldKey,
        controller: _onlyController,
        error: _onlyError,
        hint: 'default: any link',
      ),
      const SizedBox(height: 4),
      Text(
        'An empty "Only" list means any link not excluded above. '
        '"Never" wins over "Only".',
        style: caption,
      ),
      const SizedBox(height: 12),
      const Text('Preview sample'),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerLeft,
        child: LinkPreviewSample(
          enabled: _linkPreviewEnabled,
          scheme: _colorScheme,
          fontFamily: terminalFontFamilyName(_fontFamily),
          fontSize: _displayedFontSize,
        ),
      ),
    ];
  }

  List<Widget> _linkPreviewToggle(TextStyle? caption) {
    return [
      CheckboxListTile(
        value: _linkPreviewEnabled,
        onChanged: (checked) =>
            setState(() => _linkPreviewEnabled = checked ?? false),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: const Text('Preview links on hover'),
      ),
      Text(
        'Hovering a link fetches the page, so the site sees your IP.',
        style: caption,
      ),
    ];
  }

  List<Widget> _patternField({
    required String label,
    required Key fieldKey,
    required TextEditingController controller,
    required PatternError? error,
    required String hint,
  }) {
    return [
      Text(label),
      const SizedBox(height: 4),
      TextField(
        key: fieldKey,
        controller: controller,
        enabled: _linkPreviewEnabled,
        style: _patternStyle,
        keyboardType: TextInputType.multiline,
        minLines: 2,
        maxLines: 5,
        decoration: InputDecoration(
          hintText: hint,
          errorMaxLines: 3,
          errorText: error == null ? null : _patternMessage(error),
        ),
      ),
    ];
  }

  // Regex is read character by character, so it gets the terminal's monospace
  // face rather than the dialog's proportional one.
  static const _patternStyle = TextStyle(
    fontFamily: defaultTerminalFontFamily,
    fontFamilyFallback: terminalFontFamilyFallback,
  );

  String _patternMessage(PatternError error) =>
      'Line ${error.line}: invalid pattern — ${error.reason}.';

  Future<bool> _storeToken() async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await _jira.commit();
      return true;
    } on Exception {
      if (!mounted) return false;
      setState(() {
        _saving = false;
        _saveError = 'Could not update the token in the system keychain.';
      });
      return false;
    }
  }

  Settings _editedSettings() {
    return Settings(
      executablePath: normalizeExecutablePath(_controller.text),
      colorScheme: _colorScheme,
      fontFamily: _fontFamily,
      // Another window may have zoomed while this dialog was open: a size
      // left alone here keeps theirs.
      fontSize: _fontSize == _openedFontSize
          ? widget.settings.value.fontSize
          : _fontSize,
      startQuakeAtLogin: _startQuakeAtLogin,
      showStatusQuote: _showStatusQuote,
      historyLines: _historyLines!,
      linkPreviewEnabled: _linkPreviewEnabled,
      linkPreviewNever: patternLinesFromText(_neverController.text),
      linkPreviewOnly: patternLinesFromText(_onlyController.text),
      // An unusable address (editable only while preview is on, where it
      // blocks Save) leaves the stored one alone.
      jiraSite: _jira.siteInvalid
          ? widget.settings.value.jiraSite
          : _jira.site?.toString(),
      jiraEmail: _jira.email,
      // Not shown here: chosen from the Link and Git panes themselves.
      linkEdge: widget.settings.value.linkEdge,
      linkTheme: widget.settings.value.linkTheme,
      linkOpen: widget.settings.value.linkOpen,
      gitEdge: widget.settings.value.gitEdge,
      gitOpen: widget.settings.value.gitOpen,
      quakeLinkOpen: widget.settings.value.quakeLinkOpen,
      quakeGitOpen: widget.settings.value.quakeGitOpen,
    );
  }

  /// The settings are read off the fields before anything is awaited, so what
  /// is saved matches the token stored for it. The token goes first: if the
  /// keychain refuses, no setting is saved and the dialog stays open. A new
  /// token already written when deleting the old one fails stays stored.
  Future<void> _save() async {
    final updated = _editedSettings();
    if (!await _storeToken() || !mounted) return;
    if (updated.startQuakeAtLogin != widget.settings.value.startQuakeAtLogin) {
      widget.setLaunchAtLogin(updated.startQuakeAtLogin);
    }
    widget.settings.value = updated;
    writeSettings(updated, file: widget.file);
    Navigator.pop(context);
  }
}
