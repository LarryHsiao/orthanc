import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/jira_ticket.dart';
import 'package:orthanc/ticket_facts.dart';

void main() {
  group('jiraSiteFrom', () {
    test('adds https to a bare host and drops any path', () {
      final expected = Uri.parse('https://team.atlassian.net');

      expect(jiraSiteFrom(' team.atlassian.net/jira/ '), expected);
    });

    test('refuses http, user info, blank and unparsable input', () {
      const Uri? expected = null;

      expect(jiraSiteFrom('http://team.atlassian.net'), expected);
      expect(jiraSiteFrom('https://me@team.atlassian.net'), expected);
      expect(jiraSiteFrom('  '), expected);
      expect(jiraSiteFrom(null), expected);
      expect(jiraSiteFrom('https://exa mple'), expected);
    });
  });

  group('jiraKeyOf', () {
    final site = Uri.parse('https://team.atlassian.net');

    test('reads the key of a browse link on the site', () {
      const expected = 'AB2_C-123';

      final key = jiraKeyOf(
        Uri.parse('https://team.atlassian.net/browse/AB2_C-123?x=1'),
        site: site,
      );

      expect(key, expected);
    });

    test('reads a browse link ending in a slash', () {
      const expected = 'ABC-1';

      final key = jiraKeyOf(
        Uri.parse('https://team.atlassian.net/browse/ABC-1/'),
        site: site,
      );

      expect(key, expected);
    });

    test('refuses another host, scheme, port, path or a non-key', () {
      const links = [
        'https://evil.example/browse/ABC-1',
        'https://team.atlassian.net.evil.example/browse/ABC-1',
        'http://team.atlassian.net/browse/ABC-1',
        'https://team.atlassian.net:8443/browse/ABC-1',
        'https://team.atlassian.net/projects/ABC-1',
        'https://team.atlassian.net/browse/ABC',
        'https://team.atlassian.net/browse/ABC-1/extra',
        'https://team.atlassian.net/browse/..%2F..%2Fmyself',
      ];

      final keys = [
        for (final link in links) jiraKeyOf(Uri.parse(link), site: site),
      ];

      expect(keys, everyElement(isNull));
    });
  });

  group('jiraPreview', () {
    Map<String, dynamic> issue(Map<String, dynamic> fields) => {
      'key': 'ABC-1',
      'fields': fields,
    };

    Map<String, dynamic> paragraph(List<String> texts) => {
      'type': 'paragraph',
      'content': [
        for (final text in texts) {'type': 'text', 'text': text},
      ],
    };

    test('carries type, summary, status, priority, assignee and text', () {
      final json = issue({
        'summary': 'Login fails',
        'issuetype': {'name': 'Bug'},
        'status': {
          'name': 'In Progress',
          'statusCategory': {'key': 'indeterminate'},
        },
        'priority': {'name': 'High'},
        'assignee': {'displayName': 'A. Chen'},
        'description': {
          'type': 'doc',
          'content': [
            paragraph(['First ', 'line.']),
            paragraph(['Second.']),
          ],
        },
      });

      const expected = TicketFacts(
        key: 'ABC-1',
        type: 'Bug',
        status: 'In Progress',
        stage: StatusStage.inProgress,
        priority: 'High',
        assignee: 'A. Chen',
      );

      final preview = jiraPreview(json)!;

      expect(preview.siteName, 'ABC-1 · Bug');
      expect(preview.title, 'Login fails');
      expect(preview.ticket, expected);
      expect(preview.description, 'First line. Second.');
    });

    test('names an unassigned ticket and omits what is missing', () {
      final json = issue({
        'summary': 'Tidy',
        'status': {'name': 'To Do'},
        'priority': null,
        'assignee': null,
        'description': null,
      });

      const expected = TicketFacts(key: 'ABC-1', status: 'To Do');

      final preview = jiraPreview(json)!;

      expect(preview.siteName, 'ABC-1');
      expect(preview.ticket, expected);
      expect(preview.description, isNull);
    });

    test('reads each status category as its stage', () {
      const expected = [
        StatusStage.toDo,
        StatusStage.inProgress,
        StatusStage.done,
        null,
      ];

      final stages = [
        for (final key in ['new', 'indeterminate', 'done', 'undefined'])
          jiraPreview(
            issue({
              'summary': 'S',
              'status': {
                'name': 'S',
                'statusCategory': {'key': key},
              },
            }),
          )!.ticket!.stage,
      ];

      expect(stages, expected);
    });

    test('is null when there is no key or summary', () {
      expect(jiraPreview({'fields': <String, dynamic>{}}), isNull);
      expect(jiraPreview(issue({})), isNull);
    });
  });
}
