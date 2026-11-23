import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_preview_card.dart';
import 'package:orthanc/link_preview_sample.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/settings_validation.dart';
import 'package:orthanc/terminal_font_families.dart';

void main() {
  Future<void> pumpSample(
    WidgetTester tester, {
    required bool enabled,
    double fontSize = 14,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LinkPreviewSample(
            enabled: enabled,
            scheme: TerminalColorScheme.values.first,
            fontFamily: terminalFontFamilyName(TerminalFontFamily.values.first),
            fontSize: fontSize,
          ),
        ),
      ),
    );
  }

  double opacityOfCard(WidgetTester tester) => tester
      .widget<Opacity>(
        find.ancestor(
          of: find.byKey(LinkPreviewCard.cardKey),
          matching: find.byType(Opacity),
        ),
      )
      .opacity;

  testWidgets('enabled shows the sample card at full strength', (tester) async {
    final expectedTitle = LinkPreviewSample.title;
    final expectedOpacity = 1.0;

    await pumpSample(tester, enabled: true);

    expect(find.byKey(LinkPreviewCard.cardKey), findsOneWidget);
    expect(find.text(expectedTitle), findsOneWidget);
    expect(opacityOfCard(tester), expectedOpacity);
  });

  testWidgets('disabled keeps the same card, greyed out', (tester) async {
    final expectedTitle = LinkPreviewSample.title;
    final expectedOpacity = LinkPreviewSample.disabledOpacity;

    await pumpSample(tester, enabled: false);

    expect(find.byKey(LinkPreviewCard.cardKey), findsOneWidget);
    expect(find.text(expectedTitle), findsOneWidget);
    expect(opacityOfCard(tester), expectedOpacity);
  });

  testWidgets('the sample card carries no picture', (tester) async {
    await pumpSample(tester, enabled: true);

    expect(find.byType(Image), findsNothing);
  });

  testWidgets('the largest font keeps the card at its fixed width', (
    tester,
  ) async {
    final expected = LinkPreviewCard.width;

    await pumpSample(tester, enabled: true, fontSize: maxTerminalFontSize);

    final actual = tester.getSize(find.byKey(LinkPreviewCard.cardKey)).width;
    expect(actual, expected);
    expect(tester.takeException(), isNull);
  });
}
