import 'package:orthanc/jira_tickets.dart';
import 'package:orthanc/jira_tokens.dart';
import 'package:orthanc/link_preview.dart';

/// Tokens held in memory, in place of the operating system's keychain.
class FakeJiraTokens implements JiraTokens {
  FakeJiraTokens([Map<String, String> saved = const {}]) : saved = {...saved};

  final Map<String, String> saved;

  @override
  Future<String?> read(String host) async => saved[host];

  @override
  Future<void> write(String host, String token) async => saved[host] = token;

  @override
  Future<void> delete(String host) async => saved.remove(host);
}

/// Answers every ticket with [card] and every sign-in with [check],
/// recording what was asked.
class FakeJiraTickets implements JiraTickets {
  FakeJiraTickets(this.card, {this.check = (name: 'A. Chen', problem: null)});

  final LinkPreview card;
  final JiraSignIn check;
  final asked = <String>[];

  @override
  Future<LinkPreview> preview(Uri site, String key, JiraAccount account) async {
    asked.add('${site.host} $key ${account.email} ${account.token}');
    return card;
  }

  @override
  Future<JiraSignIn> signIn(Uri site, JiraAccount account) async {
    asked.add('${site.host} myself ${account.email} ${account.token}');
    return check;
  }
}
