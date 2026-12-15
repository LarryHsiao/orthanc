import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_layout.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

void main() {
  group('LinkRows', () {
    test('shares the height evenly between many rows', () {
      const expected = 20.0;

      expect(LinkRows(288, 14).height, expected);
    });

    test('keeps a lone row no taller than its cap', () {
      const expected = LinkRows.maxHeight;

      expect(LinkRows(300, 1).height, expected);
    });

    test('has no height at all with no rows', () {
      const expected = 0.0;

      expect(LinkRows(300, 0).height, expected);
    });

    test('finds the row under a point, and each row is its own', () {
      final expected = [for (var i = 0; i < 14; i++) i];
      final rows = LinkRows(288, 14);

      expect([
        for (var i = 0; i < 14; i++) rows.indexAt(rows.centerOf(i)),
      ], expected);
    });

    test('finds no row when there is no room for one', () {
      const int? expected = null;

      expect(LinkRows(4, 3).indexAt(2), expected);
    });

    test('finds no row in the margin or below the last', () {
      const expected = [null, null];
      final rows = LinkRows(300, 1);

      expect([rows.indexAt(1), rows.indexAt(200)], expected);
    });
  });

  group('LinkLabel', () {
    const style = TextStyle(fontSize: 10);

    test('keeps the same layout while nothing changes', () {
      final label = LinkLabel();
      final first = label.of('a', style, 100);

      expect(label.of('a', style, 100), same(first));
    });

    test('lays out again when the name changes', () {
      final label = LinkLabel();
      final first = label.of('a', style, 100);

      expect(label.of('b', style, 100), isNot(same(first)));
    });

    test('lays out again when the width changes', () {
      final label = LinkLabel();
      final first = label.of('a', style, 100);

      expect(label.of('a', style, 50), isNot(same(first)));
    });

    test('lays out again when the style changes', () {
      final label = LinkLabel();
      final first = label.of('a', style, 100);

      expect(
        label.of('a', const TextStyle(fontSize: 12), 100),
        isNot(same(first)),
      );
    });
  });

  group('linkNameStyle', () {
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );
    TextStyle styleOf(ProgramState state) =>
        linkNameStyle(state, palette, fontSize: 10);

    test('a blocked name is bold, in the blocked colour', () {
      final expected = (weight: FontWeight.w700, color: palette.blocked);

      final style = styleOf(ProgramState.blocked);

      expect((weight: style.fontWeight, color: style.color), expected);
    });

    test('a failed name is in the error colour', () {
      final expected = (weight: FontWeight.w400, color: palette.error);

      final style = styleOf(ProgramState.error);

      expect((weight: style.fontWeight, color: style.color), expected);
    });

    test('any other name is plain and soft', () {
      final expected = (
        weight: FontWeight.w400,
        color: palette.foreground.withValues(alpha: .8),
      );

      final style = styleOf(ProgramState.working);

      expect((weight: style.fontWeight, color: style.color), expected);
    });
  });

  group('name plate', () {
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );

    test('a plate reaches past its name by a margin on every side', () {
      const expected = Rect.fromLTWH(7, 19, 46, 12);

      final plate = linkNamePlate(const Offset(10, 20), const Size(40, 10));

      expect(plate, expected);
    });

    test('a plate is the background colour, a little see-through', () {
      final expected = palette.background.withValues(alpha: .8);

      expect(linkNamePlateColour(palette), expected);
    });
  });
}
