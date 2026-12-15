import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_preview.dart';
import 'package:orthanc/link_preview_card.dart';
import 'package:orthanc/link_preview_hover.dart';
import 'package:orthanc/ticket_facts.dart';

const _ink = Color(0xFFFFFFFF);
const _paper = Color(0xFF000000);
final _url = Uri.parse('https://team.atlassian.net/browse/ABC-1');

Future<void> _pumpCard(WidgetTester tester, LinkPreview preview) {
  return tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: LinkPreviewCard(
          hovered: HoveredPreview(url: _url, preview: preview, cell: Rect.zero),
          textStyle: const TextStyle(fontSize: 14),
          background: _paper,
          foreground: _ink,
          border: _ink,
        ),
      ),
    ),
  );
}

Text _textWidget(WidgetTester tester, String data) =>
    tester.widget<Text>(find.text(data));

void main() {
  const populated = LinkPreview(
    siteName: 'ABC-1 · Bug',
    title: 'Login fails after token refresh',
    description: 'Refreshing an expired session returns to sign-in.',
    ticket: TicketFacts(
      key: 'ABC-1',
      type: 'Bug',
      status: 'In Progress',
      stage: StatusStage.inProgress,
      priority: 'High',
      assignee: 'A. Chen',
    ),
  );

  testWidgets('a ticket card heads with type, key and status above the title', (
    tester,
  ) async {
    await _pumpCard(tester, populated);

    final title = tester.getTopLeft(find.text(populated.title));
    for (final head in ['Bug', 'ABC-1', 'IN PROGRESS']) {
      expect(tester.getTopLeft(find.text(head)).dy, lessThan(title.dy));
    }
  });

  testWidgets('the status pill keeps to the right edge of the card', (
    tester,
  ) async {
    // The card's padding, the chip's padding and the border, with a pixel
    // to spare.
    const expectedInset = 17.0;

    await _pumpCard(tester, populated);

    final card = tester.getTopRight(find.byKey(LinkPreviewCard.cardKey));
    final pill = tester.getTopRight(find.text('IN PROGRESS'));
    expect(card.dx - pill.dx, lessThanOrEqualTo(expectedInset));
  });

  testWidgets('the status pill is coloured by the stage of the ticket', (
    tester,
  ) async {
    final expected = [
      LinkPreviewCard.stageFill[StatusStage.inProgress],
      LinkPreviewCard.stageFill[StatusStage.done],
      _ink.withValues(alpha: 0.16),
    ];

    final fills = <Color?>[];
    for (final stage in [StatusStage.inProgress, StatusStage.done, null]) {
      await _pumpCard(
        tester,
        LinkPreview(
          siteName: 'ABC-1',
          title: 'T',
          ticket: TicketFacts(key: 'ABC-1', status: 'S', stage: stage),
        ),
      );
      final pill = find.ancestor(
        of: find.text('S'),
        matching: find.byType(Container),
      );
      final box = tester.widget<Container>(pill.first).decoration;
      fills.add((box! as BoxDecoration).color);
    }

    expect(fills, expected);
  });

  testWidgets('the description wraps to three lines before the ellipsis', (
    tester,
  ) async {
    const expected = LinkPreviewCard.descriptionLines;

    await _pumpCard(tester, populated);

    final description = find.byKey(LinkPreviewCard.descriptionKey);
    expect(tester.widget<Text>(description).maxLines, expected);
  });

  testWidgets('the ticket title wraps to two lines before the ellipsis', (
    tester,
  ) async {
    const expected = LinkPreviewCard.ticketTitleLines;

    await _pumpCard(tester, populated);

    expect(_textWidget(tester, populated.title).maxLines, expected);
  });

  testWidgets('priority and assignee sit apart below the title', (
    tester,
  ) async {
    await _pumpCard(tester, populated);

    final title = tester.getTopLeft(find.text(populated.title));
    final priority = tester.getTopLeft(find.textContaining('High'));
    final assignee = tester.getTopLeft(find.textContaining('A. Chen'));
    expect(priority.dy, greaterThan(title.dy));
    expect(assignee.dy, priority.dy);
    expect(assignee.dx, greaterThan(priority.dx));
  });

  testWidgets('the footer names the host, not the whole link', (tester) async {
    const expected = 'team.atlassian.net';

    await _pumpCard(tester, populated);

    expect(find.text(expected), findsOneWidget);
    expect(find.text(_url.toString()), findsNothing);
  });

  testWidgets('a ticket card is the wider ticket width', (tester) async {
    const expected = LinkPreviewCard.ticketWidth;

    await _pumpCard(tester, populated);

    expect(tester.getSize(find.byKey(LinkPreviewCard.cardKey)).width, expected);
  });

  testWidgets('an unassigned ticket says so, and missing facts leave no gap', (
    tester,
  ) async {
    const sparse = LinkPreview(
      siteName: 'ABC-7 · Task',
      title: 'Tidy the build scripts',
      ticket: TicketFacts(
        key: 'ABC-7',
        type: 'Task',
        status: 'Done',
        stage: StatusStage.done,
      ),
    );

    await _pumpCard(tester, sparse);

    expect(find.text('Unassigned'), findsOneWidget);
    expect(find.textContaining('▲'), findsNothing);
    expect(find.byKey(LinkPreviewCard.descriptionKey), findsNothing);
  });

  testWidgets('the longest values fit without overflowing the card', (
    tester,
  ) async {
    const long = LinkPreview(
      siteName: 'PLATFORM-1048576 · Technical Debt Improvement',
      title:
          'Die Anmeldesitzung wird nach der Aktualisierung des '
          'Zugriffstokens ungültig, obwohl das Token noch gültig ist',
      description:
          'Wenn ein Benutzer mit eingeschränkten Kontoberechtigungen die App '
          'zum ersten Mal öffnet, wird die Sitzung nach der Aktualisierung '
          'des Zugriffstokens verworfen, obwohl das Token noch gültig ist.',
      ticket: TicketFacts(
        key: 'PLATFORM-1048576',
        type: 'Technical Debt Improvement',
        status: 'Waiting for external review by the legal department',
        priority: 'Highest',
        assignee: 'Maximiliane von Hohenzollern-Sigmaringen',
      ),
    );

    await _pumpCard(tester, long);

    expect(tester.takeException(), isNull);
  });

  testWidgets('a page card keeps its width and its full link', (tester) async {
    const expected = LinkPreviewCard.width;
    const page = LinkPreview(siteName: 'Example', title: 'A page');

    await _pumpCard(tester, page);

    expect(tester.getSize(find.byKey(LinkPreviewCard.cardKey)).width, expected);
    expect(find.text(_url.toString()), findsOneWidget);
  });

  testWidgets('the loading card names the ticket it is fetching', (
    tester,
  ) async {
    const expected = LinkPreviewCard.ticketWidth;

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: LinkPreviewLoadingCard(
            ticketKey: 'ABC-1',
            textStyle: TextStyle(fontSize: 14),
            background: _paper,
            foreground: _ink,
            border: _ink,
          ),
        ),
      ),
    );

    expect(find.text('ABC-1'), findsOneWidget);
    expect(find.text('loading…'), findsOneWidget);
    final card = find.byKey(LinkPreviewCard.loadingKey);
    expect(tester.getSize(card).width, expected);
  });
}
