import 'dart:ui';

import 'package:flutter/widgets.dart' show Directionality;
import 'package:flutter/painting.dart' show TextStyle;
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_preview.dart';
import 'package:orthanc/link_preview_card.dart';
import 'package:orthanc/link_preview_hover.dart';

void main() {
  testWidgets('a card draws its details line under the title', (tester) async {
    const details = 'In Progress · High · A. Chen';
    const ink = Color(0xFFFFFFFF);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinkPreviewCard(
          hovered: HoveredPreview(
            url: Uri.parse('https://team.atlassian.net/browse/ABC-1'),
            preview: const LinkPreview(
              siteName: 'ABC-1 · Bug',
              title: 'Login fails',
              details: details,
            ),
            cell: Rect.zero,
          ),
          textStyle: const TextStyle(fontSize: 14),
          background: ink,
          foreground: ink,
          border: ink,
        ),
      ),
    );

    final title = tester.getTopLeft(find.text('Login fails'));
    expect(tester.getTopLeft(find.text(details)).dy, greaterThan(title.dy));
  });
}
