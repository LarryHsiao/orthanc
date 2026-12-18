import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/git_command.dart';

void main() {
  test('macOS runs the git Homebrew installed, when there is one', () {
    const expected = '/opt/homebrew/bin/git';

    final git = gitExecutable(isMacOS: true, exists: (path) => true);

    expect(git, expected);
  });

  test('macOS without Homebrew runs whichever is on the PATH', () {
    const expected = 'git';

    final git = gitExecutable(isMacOS: true, exists: (path) => false);

    expect(git, expected);
  });

  test('elsewhere no Homebrew path is tried', () {
    const expected = 'git';

    final git = gitExecutable(isMacOS: false, exists: (path) => true);

    expect(git, expected);
  });
}
