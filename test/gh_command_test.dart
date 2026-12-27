import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/gh_command.dart';

void main() {
  group('ghExecutable', () {
    test('macOS runs the gh Homebrew installed, when there is one', () {
      const expected = '/opt/homebrew/bin/gh';

      final gh = ghExecutable(isMacOS: true, exists: (path) => true);

      expect(gh, expected);
    });

    test('macOS without Homebrew runs whichever is on the PATH', () {
      const expected = 'gh';

      final gh = ghExecutable(isMacOS: true, exists: (path) => false);

      expect(gh, expected);
    });

    test('elsewhere no Homebrew path is tried', () {
      const expected = 'gh';

      final gh = ghExecutable(isMacOS: false, exists: (path) => true);

      expect(gh, expected);
    });
  });

  group('GhRefused', () {
    test('gh asking to log in means signed out', () {
      const refused = GhRefused(
        'To get started with GitHub CLI, please run:  gh auth login',
      );

      expect((refused.isSignedOut, refused.isNotGitHub), (true, false));
    });

    test('a folder with no GitHub remote is not a GitHub repository', () {
      const refused = GhRefused('no git remotes found');

      expect((refused.isSignedOut, refused.isNotGitHub), (false, true));
    });

    test('a folder outside git is not a GitHub repository either', () {
      const refused = GhRefused(
        'failed to run git: fatal: not a git repository',
      );

      expect((refused.isSignedOut, refused.isNotGitHub), (false, true));
    });

    test('any other complaint is neither', () {
      const refused = GhRefused('HTTP 502');

      expect((refused.isSignedOut, refused.isNotGitHub), (false, false));
    });
  });
}
