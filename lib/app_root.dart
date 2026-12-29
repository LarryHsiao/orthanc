import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'session.dart';
import 'settings.dart';
import 'status_bar.dart';
import 'status_watch.dart';
import 'terminal_color_schemes.dart';
import 'update_check.dart';
import 'update_note.dart';
import 'update_note_banner.dart';
import 'window_status.dart';
import 'workspace_view.dart';

const _lastSeenVersionKey = 'last_seen_version';

/// Hosts the workspace, the [StatusBar] beneath it, and around them: a silent
/// launch-time update check (Sparkle/WinSparkle, via [checkForUpdates]) and a
/// one-time note if the last check already landed one. Those two are
/// best-effort — neither may ever block the terminal from opening or stand
/// between the user and their keyboard.
///
/// Those two run in the first instance alone. Every window is its own process, so
/// without that gate a second window would mean a second Sparkle checking,
/// noting, and eventually installing over a bundle its siblings are running
/// from. The menu's "Check for Updates…" is the one exception: the user asks
/// for it by hand, so it runs from any window.
class AppRoot extends StatefulWidget {
  const AppRoot({
    super.key,
    required this.settings,
    required this.isFirstInstance,
    required this.onEmpty,
    required this.supportDir,
    required this.paneOffers,
    required this.linkPaneRequests,
    required this.gitPaneRequests,
    required this.saveSettings,
    required this.isQuake,
    this.startSession = WorkspaceView.startProcess,
    this.statusDir,
  });

  final ValueNotifier<Settings> settings;
  final bool isFirstInstance;

  /// Forwarded to [WorkspaceView] — see its own doc for what "empty" means.
  final void Function(int exitCode) onEmpty;

  /// Forwarded to [WorkspaceView] — where a pane handed to this instance
  /// lands, and where this instance's own outgoing handoffs are addressed.
  final Directory supportDir;

  /// Forwarded to [WorkspaceView] — panes arriving from another window.
  final Stream<PtyOffer> paneOffers;

  /// Forwarded to [WorkspaceView] — the "Link Pane" menu choices.
  final Stream<void> linkPaneRequests;

  /// Forwarded to [WorkspaceView] — the "Git Pane" menu choices.
  final Stream<void> gitPaneRequests;

  /// Forwarded to [WorkspaceView] — keeps the Link and Git panes'
  /// settings.
  final void Function(Settings settings) saveSettings;

  /// Forwarded to [WorkspaceView] — whether this is the quake window, which
  /// keeps its own Link and Git panes' open-or-closed memory.
  final bool isQuake;

  /// Forwarded to [WorkspaceView] — a test passes its own.
  final void Function(Session session) startSession;

  /// Where the status bar reads from; null is [statusDirectory]. A test
  /// passes its own, so the machine's real files stay out of it.
  final Directory? statusDir;

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  late final _status = StatusWatch(
    directory: widget.statusDir ?? statusDirectory(),
  );
  UpdateNoteState? _note;

  @override
  void initState() {
    super.initState();
    _status.start();
    if (widget.isFirstInstance) {
      _showUpdateNoteIfAny();
      checkForUpdates(inBackground: true);
    }
  }

  @override
  void dispose() {
    _status.dispose();
    super.dispose();
  }

  Future<void> _showUpdateNoteIfAny() async {
    final info = await PackageInfo.fromPlatform();
    final prefs = await SharedPreferences.getInstance();
    final state = await updateNoteOnLaunch(
      readLastSeenVersion: () async => prefs.getString(_lastSeenVersionKey),
      writeLastSeenVersion: (version) =>
          prefs.setString(_lastSeenVersionKey, version),
      currentVersion: info.version,
    );
    if (state.shouldShow && mounted) {
      setState(() => _note = state);
    }
  }

  @override
  Widget build(BuildContext context) {
    final note = _note;
    return Column(
      children: [
        if (note != null)
          UpdateNoteBanner(
            version: note.version,
            onDismiss: () => setState(() => _note = null),
          ),
        Expanded(
          child: WorkspaceView(
            settings: widget.settings,
            onEmpty: widget.onEmpty,
            supportDir: widget.supportDir,
            paneOffers: widget.paneOffers,
            linkPaneRequests: widget.linkPaneRequests,
            gitPaneRequests: widget.gitPaneRequests,
            saveSettings: widget.saveSettings,
            isQuake: widget.isQuake,
            startSession: widget.startSession,
          ),
        ),
        ValueListenableBuilder(
          valueListenable: widget.settings,
          builder: (context, settings, _) => StatusBar(
            status: _status,
            theme: terminalThemeFor(settings.colorScheme),
            onOpen: launchUrl,
            showsQuote: settings.showStatusQuote,
          ),
        ),
      ],
    );
  }
}
