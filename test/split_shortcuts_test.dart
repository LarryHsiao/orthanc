import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/font_zoom.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/split_shortcuts.dart';

PaneAction? macAction(
  LogicalKeyboardKey key, {
  bool shift = false,
  bool meta = false,
  bool alt = false,
}) => paneAction(
  isWindows: false,
  key: key,
  isControlPressed: false,
  isShiftPressed: shift,
  isAltPressed: alt,
  isMetaPressed: meta,
);

PaneAction? windowsAction(
  LogicalKeyboardKey key, {
  bool shift = false,
  bool control = false,
  bool alt = false,
}) => paneAction(
  isWindows: true,
  key: key,
  isControlPressed: control,
  isShiftPressed: shift,
  isAltPressed: alt,
  isMetaPressed: false,
);

void main() {
  group('font zoom', () {
    final chords = {
      LogicalKeyboardKey.equal: FontZoom.larger,
      LogicalKeyboardKey.add: FontZoom.larger,
      LogicalKeyboardKey.numpadAdd: FontZoom.larger,
      LogicalKeyboardKey.minus: FontZoom.smaller,
      LogicalKeyboardKey.numpadSubtract: FontZoom.smaller,
      LogicalKeyboardKey.digit0: FontZoom.reset,
      LogicalKeyboardKey.numpad0: FontZoom.reset,
    };

    for (final MapEntry(key: key, value: expected) in chords.entries) {
      test('Cmd and Ctrl with ${key.debugName} zoom $expected', () {
        final mac = macAction(key, meta: true);
        final windows = windowsAction(key, control: true);

        expect((mac as ZoomFont).zoom, expected);
        expect((windows as ZoomFont).zoom, expected);
      });
    }

    test('Shift is allowed for the plus sign', () {
      const expected = FontZoom.larger;

      final mac = macAction(LogicalKeyboardKey.equal, meta: true, shift: true);
      final windows = windowsAction(
        LogicalKeyboardKey.equal,
        control: true,
        shift: true,
      );

      expect((mac as ZoomFont).zoom, expected);
      expect((windows as ZoomFont).zoom, expected);
    });

    test('other modifiers leave the key to the terminal', () {
      const PaneAction? expected = null;

      expect(macAction(LogicalKeyboardKey.equal), expected);
      expect(
        macAction(LogicalKeyboardKey.minus, meta: true, shift: true),
        expected,
      );
      expect(
        macAction(LogicalKeyboardKey.digit0, meta: true, alt: true),
        expected,
      );
      expect(windowsAction(LogicalKeyboardKey.minus), expected);
      expect(
        windowsAction(LogicalKeyboardKey.minus, control: true, shift: true),
        expected,
      );
      expect(
        windowsAction(LogicalKeyboardKey.digit0, control: true, alt: true),
        expected,
      );
    });
  });

  group('macOS', () {
    test('Cmd+D splits into a row', () {
      const expected = SplitAxis.row;

      final action = macAction(LogicalKeyboardKey.keyD, meta: true);

      expect((action as SplitPane).axis, expected);
    });

    test('Cmd+Shift+D splits into a column', () {
      const expected = SplitAxis.column;

      final action = macAction(
        LogicalKeyboardKey.keyD,
        meta: true,
        shift: true,
      );

      expect((action as SplitPane).axis, expected);
    });

    test('Cmd+W closes the pane', () {
      final action = macAction(LogicalKeyboardKey.keyW, meta: true);

      expect(action, isA<ClosePane>());
    });

    test('Cmd+Opt+Left moves focus left', () {
      const expected = Direction.left;

      final action = macAction(
        LogicalKeyboardKey.arrowLeft,
        meta: true,
        alt: true,
      );

      expect((action as MoveFocus).direction, expected);
    });

    test('Cmd+Shift+Enter toggles collapse', () {
      final action = macAction(
        LogicalKeyboardKey.enter,
        meta: true,
        shift: true,
      );

      expect(action, isA<ToggleCollapse>());
    });

    test('Cmd+Shift+W is left for the terminal — extra modifier', () {
      const expected = null;

      final action = macAction(
        LogicalKeyboardKey.keyW,
        meta: true,
        shift: true,
      );

      expect(action, expected);
    });

    test('a bare D is left for the terminal', () {
      const expected = null;

      final action = macAction(LogicalKeyboardKey.keyD);

      expect(action, expected);
    });

    test('Ctrl+N is left for the terminal — that chord is the Windows one', () {
      const expected = null;

      final action = paneAction(
        isWindows: false,
        key: LogicalKeyboardKey.keyN,
        isControlPressed: true,
        isShiftPressed: false,
        isAltPressed: false,
        isMetaPressed: false,
      );

      expect(action, expected);
    });

    test(
      'Cmd+C is left for the terminal — xterm\'s own keytab copies there',
      () {
        const expected = null;

        final action = macAction(LogicalKeyboardKey.keyC, meta: true);

        expect(action, expected);
      },
    );

    test(
      'Cmd+V is left for the terminal — xterm\'s own keytab pastes there',
      () {
        const expected = null;

        final action = macAction(LogicalKeyboardKey.keyV, meta: true);

        expect(action, expected);
      },
    );
  });

  group('Windows', () {
    test('Alt+Shift+Equal splits into a row', () {
      const expected = SplitAxis.row;

      final action = windowsAction(
        LogicalKeyboardKey.equal,
        alt: true,
        shift: true,
      );

      expect((action as SplitPane).axis, expected);
    });

    test('Alt+Shift+Minus splits into a column', () {
      const expected = SplitAxis.column;

      final action = windowsAction(
        LogicalKeyboardKey.minus,
        alt: true,
        shift: true,
      );

      expect((action as SplitPane).axis, expected);
    });

    test('Ctrl+Shift+W closes the pane', () {
      final action = windowsAction(
        LogicalKeyboardKey.keyW,
        control: true,
        shift: true,
      );

      expect(action, isA<ClosePane>());
    });

    test('Ctrl+Shift+C copies the selection', () {
      final action = windowsAction(
        LogicalKeyboardKey.keyC,
        control: true,
        shift: true,
      );

      expect(action, isA<CopySelection>());
    });

    test('Ctrl+Shift+V pastes the clipboard', () {
      final action = windowsAction(
        LogicalKeyboardKey.keyV,
        control: true,
        shift: true,
      );

      expect(action, isA<PasteClipboard>());
    });

    test('Ctrl+C is left for the terminal — it is SIGINT', () {
      const expected = null;

      final action = windowsAction(LogicalKeyboardKey.keyC, control: true);

      expect(action, expected);
    });

    test('Ctrl+V pastes the clipboard, as in Windows Terminal', () {
      final action = windowsAction(LogicalKeyboardKey.keyV, control: true);

      expect(action, isA<PasteClipboard>());
    });

    test('Ctrl+Alt+V is left for the terminal — extra modifier', () {
      const expected = null;

      final action = windowsAction(
        LogicalKeyboardKey.keyV,
        control: true,
        alt: true,
      );

      expect(action, expected);
    });

    test('Ctrl+Shift+Alt+C is left for the terminal — extra modifier', () {
      const expected = null;

      final action = windowsAction(
        LogicalKeyboardKey.keyC,
        control: true,
        shift: true,
        alt: true,
      );

      expect(action, expected);
    });

    test('a bare C is left for the terminal', () {
      const expected = null;

      final action = windowsAction(LogicalKeyboardKey.keyC);

      expect(action, expected);
    });

    test('Alt+Down moves focus down', () {
      const expected = Direction.down;

      final action = windowsAction(LogicalKeyboardKey.arrowDown, alt: true);

      expect((action as MoveFocus).direction, expected);
    });

    test('Alt+Shift+Z toggles collapse', () {
      final action = windowsAction(
        LogicalKeyboardKey.keyZ,
        alt: true,
        shift: true,
      );

      expect(action, isA<ToggleCollapse>());
    });

    test('Ctrl+D is never bound — it is EOF', () {
      const expected = null;

      final action = windowsAction(LogicalKeyboardKey.keyD, control: true);

      expect(action, expected);
    });

    test('Ctrl+N asks for a new window', () {
      final action = windowsAction(LogicalKeyboardKey.keyN, control: true);

      expect(action, isA<NewWindow>());
    });

    test('Ctrl+Shift+N is left for the terminal — extra modifier', () {
      const expected = null;

      final action = windowsAction(
        LogicalKeyboardKey.keyN,
        control: true,
        shift: true,
      );

      expect(action, expected);
    });

    test('a bare N is left for the terminal', () {
      const expected = null;

      final action = windowsAction(LogicalKeyboardKey.keyN);

      expect(action, expected);
    });

    test('Ctrl+Alt+Left is left for the terminal — extra modifier', () {
      const expected = null;

      final action = windowsAction(
        LogicalKeyboardKey.arrowLeft,
        control: true,
        alt: true,
      );

      expect(action, expected);
    });
  });

  test('the mac scheme does not fire on Windows', () {
    const expected = null;

    final action = windowsAction(LogicalKeyboardKey.keyD, control: true);

    expect(action, expected);
  });

  test('Ctrl+Shift+L opens the Link pane on Windows', () {
    final action = windowsAction(
      LogicalKeyboardKey.keyL,
      control: true,
      shift: true,
    );

    expect(action, isA<OpenLinkPane>());
  });

  test('Cmd+Shift+L is left to the macOS app menu', () {
    const PaneAction? expected = null;

    final action = macAction(LogicalKeyboardKey.keyL, meta: true, shift: true);

    expect(action, expected);
  });

  test('Ctrl+Shift+G opens the Git pane on Windows', () {
    final action = windowsAction(
      LogicalKeyboardKey.keyG,
      control: true,
      shift: true,
    );

    expect(action, isA<OpenGitPane>());
  });

  test('Cmd+Shift+G is left to the macOS app menu', () {
    const PaneAction? expected = null;

    final action = macAction(LogicalKeyboardKey.keyG, meta: true, shift: true);

    expect(action, expected);
  });
}
