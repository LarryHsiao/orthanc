import 'dart:io';

import 'package:flutter/foundation.dart';

import 'reported_folder.dart';
import 'session.dart';
import 'settings.dart';
import 'shell_command.dart';

/// The living sessions, by id.
///
/// The layout tree owns the arrangement; this owns the things arranged. Neither
/// knows about the other, which is what keeps the tree testable.
class Sessions {
  Sessions({required this.settings});

  final ValueNotifier<Settings> settings;

  final _byId = <String, Session>{};
  var _next = 0;

  final _all = ValueNotifier<List<Session>>(const []);

  /// Every live session, in the order they arrived — what the Link pane
  /// watches to see panes come and go.
  ValueListenable<List<Session>> get all => _all;

  void _publish() => _all.value = List.unmodifiable(_byId.values);

  /// Starts a session running the configured executable, or the detected
  /// shell when none is configured — the same command for every pane.
  Session spawn() => _register(
    shellCommand(
      isWindows: Platform.isWindows,
      environment: Platform.environment,
      configured: settings.value.executablePath,
    ),
  );

  /// Registers a session for a pane arriving from another window, without
  /// spawning anything — the caller wires its pty separately via
  /// [Session.adoptPty] once the transfer completes. [executable] comes
  /// from the sender's own offer, not this instance's configured shell:
  /// an adopted pane keeps running whatever program it already was.
  /// [reportedFolder] is read where its program already writes.
  Session adopt({
    required String executable,
    required ReportedFolder reportedFolder,
  }) => _register(executable, reportedFolder: reportedFolder);

  Session _register(String executable, {ReportedFolder? reportedFolder}) {
    final session = Session(
      id: '${_next++}',
      executable: executable,
      historyLines: settings.value.historyLines,
      reportedFolder: reportedFolder,
    );
    _byId[session.id] = session;
    _publish();
    return session;
  }

  Session? operator [](String id) => _byId[id];

  void remove(String id) {
    final session = _byId.remove(id);
    _publish();
    session?.dispose();
  }

  /// Removes [id] from the registry without disposing it — the session
  /// keeps running under whoever takes it over next, e.g. a pane handed
  /// off to another window. Unlike [remove], nothing about the session
  /// itself is torn down here; the caller now owns its whole lifecycle.
  Session? detach(String id) {
    final session = _byId.remove(id);
    _publish();
    return session;
  }

  void disposeAll() {
    final leaving = [..._byId.values];
    _byId.clear();
    _publish();
    for (final session in leaving) {
      session.dispose();
    }
  }
}
