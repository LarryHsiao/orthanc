import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/shell_prompt_hook.dart';

void main() {
  group('shellKind', () {
    test('recognizes bash', () {
      const expected = ShellKind.bash;

      final result = shellKind('/bin/bash');

      expect(result, expected);
    });

    test('recognizes zsh', () {
      const expected = ShellKind.zsh;

      final result = shellKind('/bin/zsh');

      expect(result, expected);
    });

    test('returns null for a shell it does not know how to hook', () {
      const expected = null;

      final result = shellKind('/usr/bin/fish');

      expect(result, expected);
    });

    test('recognizes bash on Windows, backslash path and .exe extension', () {
      const expected = ShellKind.bash;

      final result = shellKind(r'C:\Program Files\Git\bin\bash.exe');

      expect(result, expected);
    });

    test('recognizes zsh regardless of case in the .exe extension', () {
      const expected = ShellKind.zsh;

      final result = shellKind(r'C:\tools\zsh.EXE');

      expect(result, expected);
    });
  });

  group('isCmdShell', () {
    test('recognizes cmd.exe', () {
      const expected = true;

      final result = isCmdShell('cmd.exe');

      expect(result, expected);
    });

    test('recognizes cmd.exe by its full path, case-insensitively', () {
      const expected = true;

      final result = isCmdShell(r'C:\Windows\System32\CMD.EXE');

      expect(result, expected);
    });

    test('returns false for bash', () {
      const expected = false;

      final result = isCmdShell('/bin/bash');

      expect(result, expected);
    });

    test('returns false for PowerShell', () {
      const expected = false;

      final result = isCmdShell('powershell.exe');

      expect(result, expected);
    });
  });

  group('bashPromptHookScript', () {
    test('sources the user rc file when one is given', () {
      final expected =
          '[ -f "/home/larry/.bashrc" ] && source "/home/larry/.bashrc"';

      final result = bashPromptHookScript(userBashrc: '/home/larry/.bashrc');

      expect(result.contains(expected), isTrue);
    });

    test('omits the source line when there is no user rc file', () {
      final result = bashPromptHookScript(userBashrc: null);

      expect(result.contains('source'), isFalse);
    });

    test('resets both OSC 1 and OSC 2 to pwd, never OSC 0', () {
      final result = bashPromptHookScript(userBashrc: null);

      expect(result.contains(']1;%s'), isTrue);
      expect(result.contains(']2;%s'), isTrue);
      expect(result.contains(']0;'), isFalse);
    });

    test('preserves any PROMPT_COMMAND the sourced rc file already set', () {
      final expected = r'${PROMPT_COMMAND:+; $PROMPT_COMMAND}';

      final result = bashPromptHookScript(userBashrc: null);

      expect(result.contains(expected), isTrue);
    });
  });

  group('zshPromptHookScript', () {
    test('sources the user rc file when one is given', () {
      final expected =
          '[ -f "/home/larry/.zshrc" ] && source "/home/larry/.zshrc"';

      final result = zshPromptHookScript(userZshrc: '/home/larry/.zshrc');

      expect(result.contains(expected), isTrue);
    });

    test('omits the source line when there is no user rc file', () {
      final result = zshPromptHookScript(userZshrc: null);

      expect(result.contains('source'), isFalse);
    });

    test('appends to precmd_functions rather than overwriting precmd', () {
      final expected = 'precmd_functions+=(__orthanc_title_hook)';

      final result = zshPromptHookScript(userZshrc: null);

      expect(result.contains(expected), isTrue);
    });

    test('resets both OSC 1 and OSC 2 to pwd, never OSC 0', () {
      final result = zshPromptHookScript(userZshrc: null);

      expect(result.contains(']1;%s'), isTrue);
      expect(result.contains(']2;%s'), isTrue);
      expect(result.contains(']0;'), isFalse);
    });
  });

  group('prompt mark', () {
    test('bash and zsh announce each new prompt with OSC 133;A', () {
      const expected = r'\033]133;A\033\\';

      expect(bashPromptHookScript(userBashrc: null), contains(expected));
      expect(zshPromptHookScript(userZshrc: null), contains(expected));
    });

    test('cmd announces each new prompt with OSC 133;A', () {
      const expected = r'$E]133;A$E\';

      expect(cmdPromptHookArguments().last, contains(expected));
    });
  });

  group('zshEnvHookScript', () {
    test('sources the user zshenv file when one is given', () {
      final expected =
          '[ -f "/home/larry/.zshenv" ] && source "/home/larry/.zshenv"';

      final result = zshEnvHookScript(userZshenv: '/home/larry/.zshenv');

      expect(result.contains(expected), isTrue);
    });

    test('is empty when there is no user zshenv file', () {
      const expected = '';

      final result = zshEnvHookScript(userZshenv: null);

      expect(result, expected);
    });
  });

  group('zshProfileHookScript', () {
    test('sources the user zprofile file when one is given', () {
      final expected =
          '[ -f "/home/larry/.zprofile" ] && source "/home/larry/.zprofile"';

      final result = zshProfileHookScript(
        userZshProfile: '/home/larry/.zprofile',
      );

      expect(result.contains(expected), isTrue);
    });

    test('is empty when there is no user zprofile file', () {
      const expected = '';

      final result = zshProfileHookScript(userZshProfile: null);

      expect(result, expected);
    });
  });

  group('cmdPromptHookArguments', () {
    test('runs cmd.exe with /K so it stays interactive', () {
      const expected = '/K';

      final result = cmdPromptHookArguments();

      expect(result.first, expected);
    });

    test(
      'resets both OSC 1 and OSC 2 via the PROMPT special codes, never OSC 0',
      () {
        final result = cmdPromptHookArguments();

        expect(result.last.contains(r']1;'), isTrue);
        expect(result.last.contains(r']2;'), isTrue);
        expect(result.last.contains(r']0;'), isFalse);
      },
    );
  });

  group('shellPromptHook', () {
    test('uses the cmd.exe hook on Windows when the shell is cmd.exe', () {
      final expected = cmdPromptHookArguments();

      final result = shellPromptHook(
        isWindows: true,
        executable: 'cmd.exe',
        environment: const {},
      );

      expect(result.arguments, expected);
    });

    test(
      'returns no launch extras for a shell it does not know how to hook',
      () {
        const expected = ShellLaunch.none;

        final result = shellPromptHook(
          isWindows: false,
          executable: '/usr/bin/fish',
          environment: const {},
        );

        expect(result.arguments, expected.arguments);
        expect(result.environment, expected.environment);
      },
    );

    test('never hands cmd.exe arguments to a non-cmd shell configured on '
        'Windows', () {
      const expected = ShellLaunch.none;

      final result = shellPromptHook(
        isWindows: true,
        executable:
            r'C:\Windows\System32\WindowsPowerShell\v1.0\'
            'powershell.exe',
        environment: const {},
      );

      expect(result.arguments, expected.arguments);
      expect(result.environment, expected.environment);
    });

    test('installs the bash rc hook for Git Bash configured on Windows, not '
        'the cmd.exe hook', () {
      final result = shellPromptHook(
        isWindows: true,
        executable: r'C:\Program Files\Git\bin\bash.exe',
        environment: const {'HOME': r'C:\Users\larry'},
      );

      expect(result.arguments.first, '--rcfile');
    });

    test('writes a bash rcfile and points --rcfile at it', () {
      final result = shellPromptHook(
        isWindows: false,
        executable: '/bin/bash',
        environment: const {'HOME': '/home/larry'},
      );

      expect(result.arguments.first, '--rcfile');
      final rcFile = File(result.arguments.last);
      expect(rcFile.existsSync(), isTrue);
      expect(
        rcFile.readAsStringSync(),
        bashPromptHookScript(userBashrc: '/home/larry/.bashrc'),
      );
    });

    test('falls back to USERPROFILE for the bash rc when Windows has no '
        'HOME, as a double-clicked launch does not', () {
      final result = shellPromptHook(
        isWindows: true,
        executable: r'C:\Program Files\Git\bin\bash.exe',
        environment: const {'USERPROFILE': r'C:\Users\larry'},
      );

      expect(
        File(result.arguments.last).readAsStringSync(),
        bashPromptHookScript(userBashrc: r'C:\Users\larry/.bashrc'),
      );
    });

    test('still prefers HOME for the bash rc when Windows has both', () {
      final result = shellPromptHook(
        isWindows: true,
        executable: r'C:\Program Files\Git\bin\bash.exe',
        environment: const {
          'HOME': r'C:\Users\larry',
          'USERPROFILE': r'D:\elsewhere',
        },
      );

      expect(
        File(result.arguments.last).readAsStringSync(),
        bashPromptHookScript(userBashrc: r'C:\Users\larry/.bashrc'),
      );
    });

    test('omits the bash source line when Windows offers no home at all', () {
      final result = shellPromptHook(
        isWindows: true,
        executable: r'C:\Program Files\Git\bin\bash.exe',
        environment: const {'PATH': r'C:\Windows'},
      );

      expect(
        File(result.arguments.last).readAsStringSync().contains('source'),
        isFalse,
      );
    });

    test('falls back to USERPROFILE for ZDOTDIR when Windows has no HOME', () {
      final result = shellPromptHook(
        isWindows: true,
        executable: r'C:\tools\zsh.exe',
        environment: const {'USERPROFILE': r'C:\Users\larry'},
      );

      expect(
        File('${result.environment['ZDOTDIR']}/.zshrc').readAsStringSync(),
        zshPromptHookScript(userZshrc: r'C:\Users\larry/.zshrc'),
      );
    });

    test(
      'writes a zsh .zshrc and launches it as a login shell so ZDOTDIR is honored',
      () {
        final result = shellPromptHook(
          isWindows: false,
          executable: '/bin/zsh',
          environment: const {'HOME': '/home/larry'},
        );

        expect(result.arguments, ['-l']);
        final zdotdir = result.environment['ZDOTDIR'];
        expect(zdotdir, isNotNull);
        final rcFile = File('$zdotdir/.zshrc');
        expect(rcFile.existsSync(), isTrue);
        expect(
          rcFile.readAsStringSync(),
          zshPromptHookScript(userZshrc: '/home/larry/.zshrc'),
        );
        final envFile = File('$zdotdir/.zshenv');
        expect(envFile.existsSync(), isTrue);
        expect(
          envFile.readAsStringSync(),
          zshEnvHookScript(userZshenv: '/home/larry/.zshenv'),
        );
        final profileFile = File('$zdotdir/.zprofile');
        expect(profileFile.existsSync(), isTrue);
        expect(
          profileFile.readAsStringSync(),
          zshProfileHookScript(userZshProfile: '/home/larry/.zprofile'),
        );
      },
    );
  });
}
