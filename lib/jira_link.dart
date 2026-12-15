import 'jira_ticket.dart';
import 'jira_tickets.dart';
import 'jira_tokens.dart';
import 'link_preview.dart';
import 'settings.dart';

/// The preview of a link to a ticket on the user's own Jira site.
class JiraLink {
  const JiraLink({required this.tickets, required this.tokens});

  final JiraTickets tickets;
  final JiraTokens tokens;

  /// The ticket card for [url], or null when [url] is not a ticket on the
  /// site [settings] name, or Jira is not fully set up — the link then
  /// previews like any other.
  Future<LinkPreview?> preview(Uri url, Settings settings) async {
    final site = jiraSiteFrom(settings.jiraSite);
    final email = settings.jiraEmail;
    if (site == null || email == null) return null;
    final key = jiraKeyOf(url, site: site);
    if (key == null) return null;
    final token = await tokens.read(site.host);
    if (token == null) return null;
    return tickets.preview(site, key, JiraAccount(email: email, token: token));
  }

  /// The ticket key [url] opens on the site [settings] name, or null when it
  /// opens none — read before the ticket is fetched, so the loading card can
  /// name it.
  String? keyOf(Uri url, Settings settings) {
    final site = jiraSiteFrom(settings.jiraSite);
    return site == null ? null : jiraKeyOf(url, site: site);
  }
}
