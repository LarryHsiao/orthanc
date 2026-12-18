import 'dart:io';

import 'package:clock/clock.dart';
import 'package:path/path.dart' as p;

import 'pane_title.dart';

/// The environment variable that tells a pane's programs where to write the
/// folder they are working in.
const reportedFolderVariable = 'ORTHANC_FOLDER_FILE';

/// The folder a pane's program says it is working in.
///
/// Claude Code can move to another worktree while the shell that started it
/// stays where it was, so the shell's own announcement does not tell. The
/// program, or a hook of its, writes the folder's full path to [file] as
/// plain UTF-8 text; [refresh] reads it back.
class ReportedFolder {
  ReportedFolder(this.file);

  /// One whose file no other pane uses, in this window or another. The file
  /// is not there until a program writes it.
  factory ReportedFolder.fresh() => ReportedFolder(
    File(
      p.join(
        Directory.systemTemp.path,
        '$_prefix$pid-${clock.now().microsecondsSinceEpoch}-${_next++}',
      ),
    ),
  );

  /// The one another window read at [path] until it handed the pane over. A
  /// [path] that is no such file is left alone, since [clear] deletes it.
  factory ReportedFolder.handedOver(String path) =>
      p.basename(path).startsWith(_prefix)
      ? ReportedFolder(File(path))
      : ReportedFolder.fresh();

  static const _prefix = 'orthanc-folder-';
  static var _next = 0;

  /// How long a move must last before it counts, so that a brief visit to
  /// another folder does not flip what is shown there and back.
  static const settleTime = Duration(seconds: 2);

  /// More than any path runs to; a longer file is not one.
  static const _longestFile = 4096;

  final File file;
  String? _path;
  String? _candidate;
  DateTime? _candidateSince;

  /// The folder last reported, or null when none has been.
  String? get path => _path;

  /// Whether a move has been reported that does not count yet.
  bool get isSettling => _candidate != null;

  /// Reads [file] again. The first folder reported counts at once, and a
  /// later one after [settleTime].
  void refresh() {
    final reported = _read();
    if (reported == null || reported == _path) {
      _candidate = null;
      return;
    }
    if (reported != _candidate) {
      _candidate = reported;
      _candidateSince = clock.now();
    }
    if (_path == null ||
        clock.now().difference(_candidateSince!) >= settleTime) {
      _path = reported;
      _candidate = null;
    }
  }

  /// Forgets what was reported: the program that did so has ended.
  void clear() {
    _path = null;
    _candidate = null;
    try {
      file.deleteSync();
    } on FileSystemException {
      // Nothing was ever written there.
    }
  }

  String? _read() {
    try {
      if (file.lengthSync() > _longestFile) return null;
      final text = file.readAsStringSync().trim();
      return looksLikePath(text) && !text.contains('\n') ? text : null;
    } on FileSystemException {
      return null;
    }
  }
}
