import 'dart:convert';
import 'dart:io';

/// Asks git about [folder] and answers with what it printed. Throws a
/// [GitFailure] when there is no answer.
typedef GitRun = Future<String> Function(String folder, List<String> arguments);

/// Why git gave no answer.
sealed class GitFailure implements Exception {
  const GitFailure();
}

/// No git to run on this machine.
class GitMissing extends GitFailure {
  const GitMissing();
}

/// Git ran and refused, in its own words.
class GitRefused extends GitFailure {
  const GitRefused(this.message);

  final String message;

  /// Whether the folder simply is not under git, which is no fault.
  bool get isOutsideRepository => message.contains('not a git repository');

  /// Whether the folder is gone.
  bool get isMissing => message.contains('cannot change to');

  /// Whether the branch checked out has no commit yet.
  bool get isUnborn => message.contains("bad revision 'HEAD'");
}

/// How long one question may take before git is stopped: a folder on a
/// network drive that has gone away would otherwise hold it for good.
const gitTimeLimit = Duration(seconds: 10);

/// Ahead of every question. Taking no optional lock keeps a question from
/// blocking the git an agent runs in the same folder. Without the monitor, a
/// folder's own config cannot start a program merely by being looked at.
const gitSafeArguments = ['--no-optional-locks', '-c', 'core.fsmonitor=false'];

/// Where Homebrew keeps git. A double-clicked app inherits no shell's PATH,
/// and the `/usr/bin/git` it would find instead may only be Apple's prompt
/// to install the developer tools.
const _homebrewGits = ['/opt/homebrew/bin/git', '/usr/local/bin/git'];

/// The git to run: Homebrew's on macOS when it [exists], else whichever is
/// on the PATH.
String gitExecutable({
  required bool isMacOS,
  required bool Function(String path) exists,
}) {
  if (!isMacOS) return 'git';
  return _homebrewGits.where(exists).firstOrNull ?? 'git';
}

final _executable = gitExecutable(
  isMacOS: Platform.isMacOS,
  exists: (path) => File(path).existsSync(),
);

/// The [GitRun] that runs the real thing.
Future<String> runGit(String folder, List<String> arguments) async {
  final process = await _start([
    ...gitSafeArguments,
    '-C',
    folder,
    ...arguments,
  ]);
  const text = Utf8Decoder(allowMalformed: true);
  final output = process.stdout.transform(text).join();
  final complaint = process.stderr.transform(text).join();
  var stopped = false;
  final code = await process.exitCode.timeout(
    gitTimeLimit,
    onTimeout: () {
      stopped = true;
      process.kill();
      return -1;
    },
  );
  if (stopped) throw const GitRefused('git took too long to answer');
  if (code != 0) throw GitRefused((await complaint).trim());
  return output;
}

Future<Process> _start(List<String> arguments) async {
  try {
    // Untranslated, so [GitRefused.isOutsideRepository] can read it.
    return await Process.start(
      _executable,
      arguments,
      environment: const {'LC_ALL': 'C'},
    );
  } on ProcessException {
    throw const GitMissing();
  }
}
