import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/git_follow.dart';

void main() {
  group('followedSession', () {
    test('is the focused one while following the focus', () {
      const expected = 'a';

      final id = followedSession(GitFollow.focus, focused: 'a', worked: 'b');

      expect(id, expected);
    });

    test('is the one at work while following work', () {
      const expected = 'b';

      final id = followedSession(GitFollow.work, focused: 'a', worked: 'b');

      expect(id, expected);
    });

    test('falls back to the focused one before any has worked', () {
      const expected = 'a';

      final id = followedSession(GitFollow.work, focused: 'a', worked: null);

      expect(id, expected);
    });
  });

  group('workedSession', () {
    test('keeps the current one while it works, whoever else starts', () {
      const expected = 'a';

      expect(workedSession('a', ['a', 'b']), expected);
    });

    test('goes to the last one started once the current one stops', () {
      const expected = 'c';

      expect(workedSession('a', ['b', 'c']), expected);
    });

    test('stays on the last one when all have stopped', () {
      const expected = 'a';

      expect(workedSession('a', []), expected);
    });
  });
}
