import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';

import 'jira_ticket.dart';
import 'link_preview.dart';

const jiraSignInMessage = 'Jira sign-in failed — check Settings';
const jiraNotFoundMessage = 'Ticket not found, or no permission';
const jiraUnreachableMessage = 'Jira could not be reached';

/// A ticket changes while it is being worked on, so an answer is only reused
/// this long.
const jiraCacheLifetime = Duration(seconds: 60);

const _maxBytes = 1024 * 1024;
const _maxEntries = 200;
const _issueFields = 'summary,issuetype,status,priority,assignee,description';

/// Who the API is asked as.
class JiraAccount {
  const JiraAccount({required this.email, required this.token});

  final String email;
  final String token;
}

/// Whether a token signs in: the account's [name], or the [problem] met.
typedef JiraSignIn = ({String? name, String? problem});

/// One answer from the API: its JSON, or the problem met instead.
typedef _Answer = ({Map<String, dynamic>? json, String? problem});

/// The tickets of a Jira Cloud site, read through its REST API.
///
/// Every request carries the account's token, so a redirect is never
/// followed: the token goes to the site it was asked for and nowhere else.
class JiraTickets {
  JiraTickets({Duration timeout = const Duration(seconds: 5)})
    : _timeout = timeout;

  /// How long one request may take, connection and body together.
  final Duration _timeout;
  final _cache = <Object, ({DateTime at, Future<LinkPreview> preview})>{};

  /// The card for ticket [key] on [site]. A failure is a card too, saying
  /// what went wrong. Answers are reused for [jiraCacheLifetime].
  Future<LinkPreview> preview(Uri site, String key, JiraAccount account) {
    final id = (site, key, account.email, account.token);
    final now = clock.now();
    final cached = _cache[id];
    if (cached != null && now.difference(cached.at) < jiraCacheLifetime) {
      return cached.preview;
    }
    final preview = _load(site, key, account);
    _cache.remove(id);
    _cache[id] = (at: now, preview: preview);
    if (_cache.length > _maxEntries) _cache.remove(_cache.keys.first);
    return preview;
  }

  /// Asks [site] who [account] is.
  Future<JiraSignIn> signIn(Uri site, JiraAccount account) async {
    final answer = await _get(
      site.replace(path: '/rest/api/3/myself'),
      account,
    );
    final name = answer.json?['displayName'];
    if (name is String) return (name: name, problem: null);
    return (name: null, problem: answer.problem ?? jiraUnreachableMessage);
  }

  Future<LinkPreview> _load(Uri site, String key, JiraAccount account) async {
    final answer = await _get(
      site.replace(
        path: '/rest/api/3/issue/$key',
        queryParameters: {'fields': _issueFields},
      ),
      account,
    );
    final json = answer.json;
    final card = json == null ? null : jiraPreview(json);
    // The problem goes in the summary, which wraps: a title is cut at one
    // line, and the end of the message says what to do.
    return card ??
        LinkPreview(
          siteName: 'Jira',
          title: key,
          description: answer.problem ?? jiraUnreachableMessage,
        );
  }

  Future<_Answer> _get(Uri url, JiraAccount account) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      return await _ask(client, url, account).timeout(_timeout);
    } on Exception {
      return (json: null, problem: jiraUnreachableMessage);
    } finally {
      client.close(force: true);
    }
  }

  Future<_Answer> _ask(HttpClient client, Uri url, JiraAccount account) async {
    final request = await client.getUrl(url);
    request.followRedirects = false;
    final basic = base64Encode(
      utf8.encode('${account.email}:${account.token}'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Basic $basic');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close();
    final problem = _problemOf(response);
    if (problem != null) return (json: null, problem: problem);
    final json = jsonDecode(await _body(response));
    return json is Map<String, dynamic>
        ? (json: json, problem: null)
        : (json: null, problem: jiraUnreachableMessage);
  }

  /// Jira Cloud may answer a bad token with a 404, as it would a stranger;
  /// only the login-reason header then tells the two apart.
  String? _problemOf(HttpClientResponse response) {
    final reason = response.headers.value('x-seraph-loginreason') ?? '';
    final refused =
        response.statusCode == HttpStatus.unauthorized ||
        response.statusCode == HttpStatus.forbidden ||
        reason.contains('AUTHENTICATED_FAILED') ||
        reason.contains('AUTHENTICATION_DENIED');
    if (refused) return jiraSignInMessage;
    if (response.statusCode == HttpStatus.notFound) return jiraNotFoundMessage;
    return response.statusCode == HttpStatus.ok ? null : jiraUnreachableMessage;
  }

  Future<String> _body(HttpClientResponse response) async {
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) throw const FormatException('too large');
    }
    return utf8.decode(bytes);
  }
}
