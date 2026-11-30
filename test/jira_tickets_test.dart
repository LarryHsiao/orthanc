import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/jira_tickets.dart';

/// A local stand-in for Jira. It speaks plain http, which is why
/// [JiraTickets] takes the site as a [Uri] and leaves the https rule to
/// `jiraSiteFrom`.
void main() {
  late HttpServer server;
  late List<HttpRequest> requests;
  late void Function(HttpResponse) answer;

  const account = JiraAccount(email: 'me@example.com', token: 'secret');

  setUp(() async {
    requests = [];
    answer = (response) => response.write(
      jsonEncode({
        'key': 'ABC-1',
        'fields': {'summary': 'Login fails'},
      }),
    );
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      requests.add(request);
      answer(request.response);
      request.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  Uri site() => Uri.parse('http://127.0.0.1:${server.port}');

  test('asks for the issue with basic auth', () async {
    final expected =
        'Basic ${base64Encode(utf8.encode('me@example.com:secret'))}';

    final preview = await JiraTickets().preview(site(), 'ABC-1', account);

    expect(preview.title, 'Login fails');
    expect(requests.single.uri.path, '/rest/api/3/issue/ABC-1');
    expect(requests.single.headers.value('authorization'), expected);
  });

  test('never follows a redirect', () async {
    answer = (response) {
      response.statusCode = HttpStatus.found;
      response.headers.set('location', '/elsewhere');
    };

    final preview = await JiraTickets().preview(site(), 'ABC-1', account);

    expect(preview.description, jiraUnreachableMessage);
    expect(requests, hasLength(1));
  });

  for (final status in [HttpStatus.unauthorized, HttpStatus.forbidden]) {
    test('says sign-in failed on $status', () async {
      answer = (response) => response.statusCode = status;

      final preview = await JiraTickets().preview(site(), 'ABC-1', account);

      expect(preview.title, 'ABC-1');
      expect(preview.description, jiraSignInMessage);
    });
  }

  test('reads a 404 with a failed-login header as sign-in failed', () async {
    answer = (response) {
      response.statusCode = HttpStatus.notFound;
      response.headers.set('x-seraph-loginreason', 'AUTHENTICATED_FAILED');
    };

    final preview = await JiraTickets().preview(site(), 'ABC-1', account);

    expect(preview.description, jiraSignInMessage);
  });

  test('says not found on a plain 404', () async {
    answer = (response) => response.statusCode = HttpStatus.notFound;

    final preview = await JiraTickets().preview(site(), 'ABC-1', account);

    expect(preview.description, jiraNotFoundMessage);
  });

  test('says unreachable on a body that is not an issue', () async {
    answer = (response) => response.write('<html>');

    final preview = await JiraTickets().preview(site(), 'ABC-1', account);

    expect(preview.description, jiraUnreachableMessage);
  });

  test('says unreachable when nothing answers', () async {
    final gone = site();
    await server.close(force: true);

    final preview = await JiraTickets().preview(gone, 'ABC-1', account);

    expect(preview.description, jiraUnreachableMessage);
  });

  test('says unreachable when the site is too slow', () async {
    final silent = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    silent.listen((_) {});
    addTearDown(() => silent.close(force: true));
    final tickets = JiraTickets(timeout: const Duration(milliseconds: 100));

    final preview = await tickets.preview(
      Uri.parse('http://127.0.0.1:${silent.port}'),
      'ABC-1',
      account,
    );

    expect(preview.description, jiraUnreachableMessage);
  });

  test('says unreachable on a body over a megabyte', () async {
    answer = (response) => response.write(
      jsonEncode({
        'key': 'ABC-1',
        'fields': {'summary': 'x' * (1024 * 1024)},
      }),
    );

    final preview = await JiraTickets().preview(site(), 'ABC-1', account);

    expect(preview.description, jiraUnreachableMessage);
  });

  test('keeps an answer for sixty seconds, then asks again', () async {
    final tickets = JiraTickets();
    final start = DateTime(2026);
    Future<void> hoverAt(Duration later) => withClock(
      Clock.fixed(start.add(later)),
      () => tickets.preview(site(), 'ABC-1', account),
    );

    await hoverAt(Duration.zero);
    await hoverAt(const Duration(seconds: 59));
    expect(requests, hasLength(1));
    await hoverAt(const Duration(seconds: 61));

    expect(requests, hasLength(2));
  });

  test('does not reuse an answer got with another token', () async {
    final tickets = JiraTickets();
    const other = JiraAccount(email: 'me@example.com', token: 'new');

    await tickets.preview(site(), 'ABC-1', account);
    await tickets.preview(site(), 'ABC-1', other);

    expect(requests, hasLength(2));
  });

  test('names who a token signs in as', () async {
    answer = (response) =>
        response.write(jsonEncode({'displayName': 'A. Chen'}));

    final check = await JiraTickets().signIn(site(), account);

    expect(check, (name: 'A. Chen', problem: null));
    expect(requests.single.uri.path, '/rest/api/3/myself');
  });

  test('reports why a token does not sign in', () async {
    answer = (response) => response.statusCode = HttpStatus.unauthorized;

    final check = await JiraTickets().signIn(site(), account);

    expect(check, (name: null, problem: jiraSignInMessage));
  });
}
