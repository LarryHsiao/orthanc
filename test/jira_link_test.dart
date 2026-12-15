import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/jira_link.dart';
import 'package:orthanc/link_preview.dart';
import 'package:orthanc/link_preview_fetch.dart';
import 'package:orthanc/link_preview_source.dart';
import 'package:orthanc/settings.dart';

import 'jira_fakes.dart';

void main() {
  const card = LinkPreview(siteName: 'ABC-1', title: 'Login fails');
  final ticket = Uri.parse('https://team.atlassian.net/browse/ABC-1');
  const configured = Settings(
    linkPreviewEnabled: true,
    jiraSite: 'https://team.atlassian.net',
    jiraEmail: 'me@example.com',
  );

  late FakeJiraTickets tickets;
  late JiraLink jira;

  setUp(() {
    tickets = FakeJiraTickets(card);
    jira = JiraLink(
      tickets: tickets,
      tokens: FakeJiraTokens({'team.atlassian.net': 'secret'}),
    );
  });

  test('asks the configured site, with its saved token', () async {
    final preview = await jira.preview(ticket, configured);

    expect(preview, card);
    expect(tickets.asked, ['team.atlassian.net ABC-1 me@example.com secret']);
  });

  test('is silent until site, email and token are all there', () async {
    const noSite = Settings(jiraEmail: 'me@example.com');
    const noEmail = Settings(jiraSite: 'https://team.atlassian.net');
    const noToken = Settings(
      jiraSite: 'https://other.atlassian.net',
      jiraEmail: 'me@example.com',
    );

    final answers = [
      await jira.preview(ticket, noSite),
      await jira.preview(ticket, noEmail),
      await jira.preview(
        Uri.parse('https://other.atlassian.net/browse/ABC-1'),
        noToken,
      ),
    ];

    expect(answers, everyElement(isNull));
    expect(tickets.asked, isEmpty);
  });

  test('a preview source names the ticket key of a link on the site', () {
    const expected = ['ABC-1', null];
    final source = LinkPreviewSource.forSettings(
      configured,
      LinkPreviewFetcher(),
      jira: jira,
    )!;

    final keys = [
      source.ticketKey?.call(ticket),
      source.ticketKey?.call(Uri.parse('https://evil.example/browse/ABC-1')),
    ];

    expect(keys, expected);
  });

  test('a preview source answers a ticket link from Jira', () async {
    final source = LinkPreviewSource.forSettings(
      configured,
      LinkPreviewFetcher(),
      jira: jira,
    )!;

    final preview = await source.preview(ticket);

    expect(preview, card);
  });

  test('the Never list keeps a ticket link from Jira too', () async {
    const never = Settings(
      linkPreviewEnabled: true,
      linkPreviewNever: ['atlassian'],
      jiraSite: 'https://team.atlassian.net',
      jiraEmail: 'me@example.com',
    );
    final source = LinkPreviewSource.forSettings(
      never,
      LinkPreviewFetcher(),
      jira: jira,
    )!;

    final preview = await source.preview(ticket);

    expect(preview, isNull);
    expect(tickets.asked, isEmpty);
  });

  test('preview switched off means no source to ask Jira at all', () {
    final source = LinkPreviewSource.forSettings(
      const Settings(
        jiraSite: 'https://team.atlassian.net',
        jiraEmail: 'me@example.com',
      ),
      LinkPreviewFetcher(),
      jira: jira,
    );

    expect(source, isNull);
  });

  test('an Only list that misses the ticket keeps it from Jira', () async {
    const only = Settings(
      linkPreviewEnabled: true,
      linkPreviewOnly: ['github'],
      jiraSite: 'https://team.atlassian.net',
      jiraEmail: 'me@example.com',
    );
    final source = LinkPreviewSource.forSettings(
      only,
      LinkPreviewFetcher(),
      jira: jira,
    )!;

    final preview = await source.preview(ticket);

    expect(preview, isNull);
    expect(tickets.asked, isEmpty);
  });

  test('settings keep the site and email across a round trip', () {
    final read = settingsFromJson(settingsToJson(configured));

    expect(read.jiraSite, configured.jiraSite);
    expect(read.jiraEmail, configured.jiraEmail);
    expect(settingsToJson(configured).values, isNot(contains('secret')));
  });
}
