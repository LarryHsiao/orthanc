import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/pane_title.dart';

void main() {
  test('shows activity alone when no name is set', () {
    const expected = 'check status';

    final result = paneTitle(name: '', activity: 'check status');

    expect(result, expected);
  });

  test('combines name and activity when both are set and differ', () {
    const expected = 'A — check status';

    final result = paneTitle(name: 'A', activity: 'check status');

    expect(result, expected);
  });

  test('shows activity alone when name equals activity', () {
    // The confirmed behavior of Claude Code's own OSC 0 title-setting
    // (see the spec's "Verified 2026-07-22" note): both notifiers fire from
    // the same event with the same string, so a naive combine would show
    // the value twice.
    const expected = '✳ Claude Code';

    final result = paneTitle(name: '✳ Claude Code', activity: '✳ Claude Code');

    expect(result, expected);
  });

  test('prefixes manualName ahead of activity when set', () {
    const expected = 'api-refactor — check status';

    final result = paneTitle(
      name: '',
      activity: 'check status',
      manualName: 'api-refactor',
    );

    expect(result, expected);
  });

  test('omits manualName prefix when empty', () {
    const expected = 'check status';

    final result = paneTitle(
      name: '',
      activity: 'check status',
      manualName: '',
    );

    expect(result, expected);
  });

  test(
    'prefixes manualName ahead of the collapsed name-equals-activity case',
    () {
      const expected = 'api-refactor — ✳ Claude Code';

      final result = paneTitle(
        name: '✳ Claude Code',
        activity: '✳ Claude Code',
        manualName: 'api-refactor',
      );

      expect(result, expected);
    },
  );

  test('shows only the last path segment when name is a path that differs '
      'from activity', () {
    const expected = 'orthanc — ✳ Compacting…';

    final result = paneTitle(
      name: '/Users/larryhsiao/orthanc',
      activity: '✳ Compacting…',
    );

    expect(result, expected);
  });

  test('falls back to the full path at the filesystem root, where there is no '
      'last segment', () {
    const expected = '/ — ✳ Thinking…';

    final result = paneTitle(name: '/', activity: '✳ Thinking…');

    expect(result, expected);
  });

  test('shows a Windows path\'s last segment too', () {
    const expected = 'orthanc — ✳ Compacting…';

    final result = paneTitle(
      name: r'C:\Users\larry\orthanc',
      activity: '✳ Compacting…',
    );

    expect(result, expected);
  });

  group('linkName', () {
    test('a name the user gave the pane wins', () {
      const expected = 'api work';

      final name = linkName(
        name: '/Users/larry/orthanc',
        manualName: 'api work',
        executable: '/bin/zsh',
      );

      expect(name, expected);
    });

    test('otherwise the project folder the shell last announced', () {
      const expected = 'orthanc';

      final name = linkName(
        name: '/Users/larry/orthanc',
        manualName: '',
        executable: '/bin/zsh',
      );

      expect(name, expected);
    });

    test('a Windows folder gives its last part too', () {
      const expected = 'orthanc';

      final name = linkName(
        name: r'C:\Users\larry\orthanc',
        manualName: '',
        executable: 'pwsh.exe',
      );

      expect(name, expected);
    });

    test("never the program's own wording", () {
      const expected = 'zsh';

      final name = linkName(
        name: '✳ Refactoring the link pane',
        manualName: '',
        executable: '/bin/zsh',
      );

      expect(name, expected);
    });

    test('with no folder announced, the program by its file name', () {
      const expected = 'pwsh';

      final name = linkName(
        name: '',
        manualName: '',
        executable: r'C:\Program Files\PowerShell\7\pwsh.exe',
      );

      expect(name, expected);
    });
  });

  group('agentName', () {
    test('is the name the user gave the pane, before anything else', () {
      const expected = 'reviewer';

      final name = agentName(
        manualName: 'reviewer',
        activity: '✳ Fix the bar',
        executable: '/bin/zsh',
      );

      expect(name, expected);
    });

    test('is the task, without the mark ahead of it', () {
      const expected = '修正 Link Pane';

      final name = agentName(
        manualName: '',
        activity: '✳ 修正 Link Pane',
        executable: '/bin/zsh',
      );

      expect(name, expected);
    });

    test('is the shell when the title is only its folder', () {
      const expected = 'zsh';

      final name = agentName(
        manualName: '',
        activity: '/Users/me/app',
        executable: '/bin/zsh',
      );

      expect(name, expected);
    });
  });

  group('looksLikePath', () {
    test('rejects a slash command with arguments', () {
      const expected = false;

      final result = looksLikePath('/minuial morning-start ritual');

      expect(result, expected);
    });

    test('accepts a folder with a space deeper than the root', () {
      const expected = true;

      final result = looksLikePath('/Users/me/My Docs');

      expect(result, expected);
    });

    test('accepts the root', () {
      const expected = true;

      final result = looksLikePath('/');

      expect(result, expected);
    });

    test('accepts a plain folder', () {
      const expected = true;

      final result = looksLikePath('/Users/me/orthanc');

      expect(result, expected);
    });

    test('accepts a Windows drive path', () {
      const expected = true;

      final result = looksLikePath(r'C:\work');

      expect(result, expected);
    });
  });

  test('keeps the folder ahead of a slash-command title', () {
    const expected = 'skadi — /minuial morning-start ritual';

    final result = paneTitle(
      name: '/Users/me/skadi',
      activity: '/minuial morning-start ritual',
    );

    expect(result, expected);
  });
}
