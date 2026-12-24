import 'package:auto_updater/auto_updater.dart';

const appcastFeedUrl =
    'https://raw.githubusercontent.com/LarryHsiao/orthanc/master/appcast.xml';

/// Points the updater at the appcast feed and asks it to check.
///
/// With [inBackground] true the updater stays silent unless it finds
/// something; with it false (a user's own "Check for Updates…") the updater
/// shows its dialog either way, "up to date" included.
///
/// Never throws: a missing feed or a plugin hiccup must not reach the
/// terminal's owner. [setFeedUrl] and [check] default to [autoUpdater]'s own;
/// they exist so a test can stand in for the native updater.
Future<void> checkForUpdates({
  required bool inBackground,
  Future<void> Function(String url)? setFeedUrl,
  Future<void> Function({bool? inBackground})? check,
}) async {
  try {
    await (setFeedUrl ?? autoUpdater.setFeedURL)(appcastFeedUrl);
    await (check ?? autoUpdater.checkForUpdates)(inBackground: inBackground);
  } catch (_) {
    // Fail silent by design; the next check tries again.
  }
}
