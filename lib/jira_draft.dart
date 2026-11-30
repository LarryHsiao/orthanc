import 'package:flutter/widgets.dart';

import 'jira_ticket.dart';
import 'jira_tickets.dart';
import 'jira_tokens.dart';

const jiraConnectedPrefix = '✓ Connected as ';
const jiraNoTokenMessage = 'Enter an API token first.';
const jiraSettingsSignInMessage =
    'Jira sign-in failed — check the email and token.';

/// The Jira fields as Settings is editing them: nothing is stored until
/// [commit].
class JiraDraft extends ChangeNotifier {
  JiraDraft({
    required String? site,
    required String? email,
    required this.tokens,
    required this.tickets,
  }) : _savedSite = site,
       siteField = TextEditingController(text: site ?? ''),
       emailField = TextEditingController(text: email ?? '') {
    siteField.addListener(_siteChanged);
    emailField.addListener(_edited);
    tokenField.addListener(_edited);
    _lookUpToken();
  }

  final JiraTokens tokens;
  final JiraTickets tickets;
  final TextEditingController siteField;
  final TextEditingController emailField;
  final tokenField = TextEditingController();
  final String? _savedSite;

  bool _hasSavedToken = false;
  bool _removing = false;
  bool _disposed = false;
  String? _outcome;
  String? _lookedUpHost;

  /// Bumped on every edit, so a connection test answering late is dropped.
  int _generation = 0;

  /// The site the field names, or null when it names none.
  Uri? get site => jiraSiteFrom(siteField.text);

  /// Whether something is typed that names no site.
  bool get siteInvalid => siteField.text.trim().isNotEmpty && site == null;

  String? get email {
    final typed = emailField.text.trim();
    return typed.isEmpty ? null : typed;
  }

  String? get _typedToken {
    final typed = tokenField.text.trim();
    return typed.isEmpty ? null : typed;
  }

  /// Whether a token is already stored for the site now named.
  bool get hasSavedToken => _hasSavedToken && !_removing;

  /// The last connection test's result, or null.
  String? get outcome => _outcome;

  bool get canTest => site != null && email != null;

  bool get canRemove =>
      siteField.text.isNotEmpty ||
      emailField.text.isNotEmpty ||
      tokenField.text.isNotEmpty;

  /// Empties the fields, and has [commit] delete the stored token.
  void remove() {
    siteField.clear();
    emailField.clear();
    tokenField.clear();
    // Last: clearing one field notifies while the others still hold text,
    // which would read as the user typing again.
    _removing = true;
    _edited();
  }

  Future<void> testConnection() async {
    final site = this.site;
    final email = this.email;
    if (site == null || email == null) return;
    final generation = _generation;
    final token = _typedToken ?? await tokens.read(site.host);
    final outcome = token == null
        ? jiraNoTokenMessage
        : await _signIn(site, JiraAccount(email: email, token: token));
    if (_disposed || generation != _generation) return;
    _outcome = outcome;
    notifyListeners();
  }

  Future<String> _signIn(Uri site, JiraAccount account) async {
    final check = await tickets.signIn(site, account);
    final name = check.name;
    if (name != null) return '$jiraConnectedPrefix$name';
    return check.problem == jiraSignInMessage || check.problem == null
        ? jiraSettingsSignInMessage
        : check.problem!;
  }

  /// Stores a typed token, and deletes the one this draft makes obsolete:
  /// the old site's, once removed or pointed elsewhere. The new token is
  /// written first, so a refusal leaves the old one in place. An unusable
  /// address changes nothing, as the stored site is then kept too.
  Future<void> commit() async {
    if (siteInvalid) return;
    final host = site?.host;
    final oldHost = jiraSiteFrom(_savedSite)?.host;
    final token = _typedToken;
    final obsolete = _removing || oldHost != host;
    final replaced = oldHost == host && token != null;
    if (host != null && token != null) await tokens.write(host, token);
    if (oldHost != null && obsolete && !replaced) await tokens.delete(oldHost);
  }

  void _siteChanged() {
    _edited();
    _lookUpToken();
  }

  void _edited() {
    // Typing after Remove takes the removal back.
    if (canRemove) _removing = false;
    _generation++;
    _outcome = null;
    notifyListeners();
  }

  Future<void> _lookUpToken() async {
    final host = site?.host;
    if (host == _lookedUpHost) return;
    _lookedUpHost = host;
    _hasSavedToken = false;
    final token = host == null ? null : await tokens.read(host);
    if (_disposed || host != _lookedUpHost) return;
    _hasSavedToken = token != null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    siteField.dispose();
    emailField.dispose();
    tokenField.dispose();
    super.dispose();
  }
}
