import 'dart:convert';
import 'dart:io';

/// Asks the GitHub CLI about [folder] and answers with what it printed.
/// Throws a [GhFailure] when there is no answer.
typedef GhRun = Future<String> Function(String folder, List<String> arguments);

/// Why gh gave no answer.
sealed class GhFailure implements Exception {
  const GhFailure();
}

/// No gh to run on this machine.
class GhMissing extends GhFailure {
  const GhMissing();
}

/// gh ran and refused, in its own words.
class GhRefused extends GhFailure {
  const GhRefused(this.message);

  final String message;

  /// Whether gh has no login, which it answers by telling how to make one.
  bool get isSignedOut => message.contains('gh auth login');

  /// Whether the folder has no remote on a GitHub host, or is not under git.
  bool get isNotGitHub =>
      message.contains('no git remotes found') ||
      message.contains('not a git repository') ||
      message.contains('none of the git remotes');
}

/// How long one question may take before gh is stopped.
const ghTimeLimit = Duration(seconds: 15);

/// Where Homebrew keeps gh. A double-clicked app inherits no shell's PATH.
const _homebrewGhs = ['/opt/homebrew/bin/gh', '/usr/local/bin/gh'];

/// The gh to run: Homebrew's on macOS when it [exists], else whichever is on
/// the PATH.
String ghExecutable({
  required bool isMacOS,
  required bool Function(String path) exists,
}) {
  if (!isMacOS) return 'gh';
  return _homebrewGhs.where(exists).firstOrNull ?? 'gh';
}

final _executable = ghExecutable(
  isMacOS: Platform.isMacOS,
  exists: (path) => File(path).existsSync(),
);

/// The [GhRun] that runs the real thing, from inside [folder] so gh finds
/// the repository's remote there.
Future<String> runGh(String folder, List<String> arguments) async {
  final process = await _start(folder, arguments);
  const text = Utf8Decoder(allowMalformed: true);
  final output = process.stdout.transform(text).join();
  final complaint = process.stderr.transform(text).join();
  var stopped = false;
  final code = await process.exitCode.timeout(
    ghTimeLimit,
    onTimeout: () {
      stopped = true;
      process.kill();
      return -1;
    },
  );
  if (stopped) throw const GhRefused('gh took too long to answer');
  if (code != 0) throw GhRefused((await complaint).trim());
  return output;
}

Future<Process> _start(String folder, List<String> arguments) async {
  try {
    return await Process.start(
      _executable,
      arguments,
      workingDirectory: folder,
      // Never wait on a prompt that nobody can answer.
      environment: const {'GH_PROMPT_DISABLED': '1', 'NO_COLOR': '1'},
    );
  } on ProcessException {
    throw const GhMissing();
  }
}
