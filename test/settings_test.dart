import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/link_theme.dart';
import 'package:orthanc/settings.dart';

void main() {
  test('round-trips executablePath through json', () {
    const expected = r'C:\custom\shell.exe';
    final settings = Settings(executablePath: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.executablePath, expected);
  });

  test('a missing executablePath field decodes to null', () {
    const expected = null;

    final result = settingsFromJson(const {});

    expect(result.executablePath, expected);
  });

  test('a blank executablePath in json decodes to null', () {
    const expected = null;

    final result = settingsFromJson(const {'executablePath': '   '});

    expect(result.executablePath, expected);
  });

  test('normalizeExecutablePath trims a real path', () {
    const expected = r'C:\custom\shell.exe';

    final result = normalizeExecutablePath('  C:\\custom\\shell.exe  ');

    expect(result, expected);
  });

  test('normalizeExecutablePath treats a blank string as null', () {
    const expected = null;

    final result = normalizeExecutablePath('   ');

    expect(result, expected);
  });

  test('normalizeExecutablePath passes null through', () {
    const expected = null;

    final result = normalizeExecutablePath(null);

    expect(result, expected);
  });

  test('round-trips fontFamily through json', () {
    const expected = TerminalFontFamily.jetBrainsMono;
    final settings = Settings(fontFamily: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.fontFamily, expected);
  });

  test('a missing fontFamily field decodes to defaultFamily', () {
    const expected = TerminalFontFamily.defaultFamily;

    final result = settingsFromJson(const {});

    expect(result.fontFamily, expected);
  });

  test('an unrecognized fontFamily name decodes to defaultFamily', () {
    const expected = TerminalFontFamily.defaultFamily;

    final result = settingsFromJson(const {'fontFamily': 'not-a-real-font'});

    expect(result.fontFamily, expected);
  });

  test('round-trips fontSize through json', () {
    const expected = 18.0;
    final settings = Settings(fontSize: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.fontSize, expected);
  });

  test('a missing fontSize field decodes to null', () {
    const expected = null;

    final result = settingsFromJson(const {});

    expect(result.fontSize, expected);
  });

  test('an integer fontSize in json decodes to a double', () {
    const expected = 16.0;

    final result = settingsFromJson(const {'fontSize': 16});

    expect(result.fontSize, expected);
  });

  test('round-trips startQuakeAtLogin through json', () {
    const expected = true;
    final settings = Settings(startQuakeAtLogin: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.startQuakeAtLogin, expected);
  });

  test('a missing startQuakeAtLogin field decodes to false', () {
    const expected = false;

    final result = settingsFromJson(const {});

    expect(result.startQuakeAtLogin, expected);
  });

  test('round-trips showStatusQuote through json', () {
    const expected = false;
    final settings = Settings(showStatusQuote: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.showStatusQuote, expected);
  });

  test('a missing showStatusQuote field decodes to true', () {
    const expected = true;

    final result = settingsFromJson(const {});

    expect(result.showStatusQuote, expected);
  });

  test('a text size change keeps showStatusQuote', () {
    const expected = false;

    final result = const Settings(showStatusQuote: expected).withFontSize(16);

    expect(result.showStatusQuote, expected);
  });

  test('round-trips historyLines through json', () {
    const expected = 50000;
    final settings = Settings(historyLines: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.historyLines, expected);
  });

  test('a missing historyLines field decodes to defaultHistoryLines', () {
    const expected = defaultHistoryLines;

    final result = settingsFromJson(const {});

    expect(result.historyLines, expected);
  });

  test('link preview is off by default', () {
    const expected = false;

    final result = settingsFromJson(const {});

    expect(result.linkPreviewEnabled, expected);
  });

  test('round-trips linkPreviewEnabled through json', () {
    const expected = true;
    final settings = Settings(linkPreviewEnabled: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.linkPreviewEnabled, expected);
  });

  test('a missing linkPreviewNever field decodes to the seeded list', () {
    const expected = defaultLinkPreviewNever;

    final result = settingsFromJson(const {});

    expect(result.linkPreviewNever, expected);
  });

  test('an explicitly empty linkPreviewNever stays empty, not re-seeded', () {
    const expected = <String>[];

    final result = settingsFromJson(const {'linkPreviewNever': <String>[]});

    expect(result.linkPreviewNever, expected);
  });

  test('round-trips linkPreviewNever through json', () {
    const expected = [r'^https://a\.example/', r'\.corp/'];
    final settings = Settings(linkPreviewNever: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.linkPreviewNever, expected);
  });

  test('a missing linkPreviewOnly field decodes to an empty list', () {
    const expected = <String>[];

    final result = settingsFromJson(const {});

    expect(result.linkPreviewOnly, expected);
  });

  test('round-trips linkPreviewOnly through json', () {
    const expected = [r'^https://github\.com/'];
    final settings = Settings(linkPreviewOnly: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.linkPreviewOnly, expected);
  });

  test('a non-list linkPreviewNever decodes to the seeded list', () {
    const expected = defaultLinkPreviewNever;

    final result = settingsFromJson(const {'linkPreviewNever': 'oops'});

    expect(result.linkPreviewNever, expected);
  });

  test('non-string entries in a link preview list are dropped', () {
    const expected = [r'^https://ok/'];

    final result = settingsFromJson(const {
      'linkPreviewOnly': [r'^https://ok/', 7, null],
    });

    expect(result.linkPreviewOnly, expected);
  });

  test('the Link pane docks at the top by default', () {
    const expected = DockEdge.top;

    final result = settingsFromJson(const {});

    expect(result.linkEdge, expected);
  });

  test('round-trips linkEdge through json', () {
    const expected = DockEdge.bottom;
    const settings = Settings(linkEdge: expected);

    final result = settingsFromJson(settingsToJson(settings));

    expect(result.linkEdge, expected);
  });

  test('an unrecognized linkEdge name decodes to the top', () {
    const expected = DockEdge.top;

    final result = settingsFromJson(const {'linkEdge': 'sideways'});

    expect(result.linkEdge, expected);
  });

  group('the Link pane', () {
    test('opens on the Heartbeat, closed, by default', () {
      const expected = (theme: LinkTheme.heartbeat, open: false);
      const settings = Settings();

      expect((theme: settings.linkTheme, open: settings.linkOpen), expected);
    });

    test('round-trips its theme and open state through json', () {
      const expected = (theme: LinkTheme.nightSky, open: true);
      const settings = Settings(linkTheme: LinkTheme.nightSky, linkOpen: true);

      final read = settingsFromJson(settingsToJson(settings));

      expect((theme: read.linkTheme, open: read.linkOpen), expected);
    });

    test('an unrecognized theme name decodes to the Heartbeat', () {
      const expected = LinkTheme.heartbeat;

      final read = settingsFromJson({'linkTheme': 'lava lamp'});

      expect(read.linkTheme, expected);
    });

    test('withLink changes only what it is given', () {
      const expected = (
        executable: '/bin/zsh',
        edge: DockEdge.bottom,
        theme: LinkTheme.city,
        open: true,
      );
      const settings = Settings(
        executablePath: '/bin/zsh',
        linkEdge: DockEdge.bottom,
        linkOpen: true,
      );

      final changed = settings.withLink(theme: LinkTheme.city);

      expect((
        executable: changed.executablePath,
        edge: changed.linkEdge,
        theme: changed.linkTheme,
        open: changed.linkOpen,
      ), expected);
    });
  });

  group('the quake window\'s panes', () {
    test('are closed by default, as an old file reads', () {
      const expected = (link: false, git: false);

      final read = settingsFromJson(const {});

      expect((link: read.quakeLinkOpen, git: read.quakeGitOpen), expected);
    });

    test('round-trip through json', () {
      const expected = (link: true, git: true);
      const settings = Settings(quakeLinkOpen: true, quakeGitOpen: true);

      final read = settingsFromJson(settingsToJson(settings));

      expect((link: read.quakeLinkOpen, git: read.quakeGitOpen), expected);
    });

    test('open state is kept apart from ordinary windows\'', () {
      const expected = (
        quakeLink: true,
        quakeGit: true,
        link: false,
        git: false,
      );

      final changed = const Settings()
          .withLinkOpen(true, quake: true)
          .withGitOpen(true, quake: true);

      expect((
        quakeLink: changed.linkOpenIn(quake: true),
        quakeGit: changed.gitOpenIn(quake: true),
        link: changed.linkOpenIn(quake: false),
        git: changed.gitOpenIn(quake: false),
      ), expected);
    });
  });

  group('the Git pane', () {
    test('docks at the right, closed, by default', () {
      const expected = (edge: DockEdge.right, open: false);

      final read = settingsFromJson(const {});

      expect((edge: read.gitEdge, open: read.gitOpen), expected);
    });

    test('round-trips its edge and open state through json', () {
      const expected = (edge: DockEdge.left, open: true);
      const settings = Settings(gitEdge: DockEdge.left, gitOpen: true);

      final read = settingsFromJson(settingsToJson(settings));

      expect((edge: read.gitEdge, open: read.gitOpen), expected);
    });

    test('withGitOpen leaves the Link pane as it was', () {
      const expected = (link: true, git: true);
      const settings = Settings(linkOpen: true);

      final changed = settings.withGitOpen(true, quake: false);

      expect((link: changed.linkOpen, git: changed.gitOpen), expected);
    });
  });
}
