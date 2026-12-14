import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/hourglass_mark.dart';

void main() {
  Future<void> pumpMark(WidgetTester tester) {
    return tester.pumpWidget(
      const MaterialApp(
        home: HourglassMark(style: TextStyle(), semanticsLabel: 'w'),
      ),
    );
  }

  double turns(WidgetTester tester) => tester
      .widget<RotationTransition>(
        find.descendant(
          of: find.byType(HourglassMark),
          matching: find.byType(RotationTransition),
        ),
      )
      .turns
      .value;

  testWidgets('rests upright with its sand running', (tester) async {
    const expected = 0.0;
    const glyph = '⏳';

    await pumpMark(tester);
    // Let the app's own first frames pass before asking after the glass's.
    await tester.pump(const Duration(milliseconds: 500));

    expect(turns(tester), expected);
    expect(find.text(glyph), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('turns over, run out, after resting', (tester) async {
    const upright = 0.0;
    const turnedOver = 0.5;
    const glyph = '⌛';
    await pumpMark(tester);

    await tester.pump(HourglassMark.rest);
    await tester.pump(HourglassMark.flip ~/ 2);

    expect(turns(tester), allOf(greaterThan(upright), lessThan(turnedOver)));
    expect(find.text(glyph), findsOneWidget);
  });

  testWidgets('stands upright again, then turns once more', (tester) async {
    const upright = 0.0;
    await pumpMark(tester);

    await tester.pump(HourglassMark.rest);
    await tester.pumpAndSettle();
    final stood = turns(tester);
    await tester.pump(HourglassMark.rest);
    await tester.pump(HourglassMark.flip ~/ 2);

    expect(stood, upright);
    expect(turns(tester), greaterThan(upright));
  });
}
