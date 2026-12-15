import 'link_preview.dart';
import 'ticket_facts.dart';

final _ticketKey = RegExp(r'^[A-Za-z][A-Za-z0-9_]*-[0-9]+$');
final _hostName = RegExp(r'^[A-Za-z0-9.-]+$');
final _whitespace = RegExp(r'\s+');

/// The Jira site [input] names, as an https origin, or null when it names
/// none. A bare host takes https; any path is dropped. Plain http and
/// `user@host` are refused, since the API token travels to whatever this
/// returns.
Uri? jiraSiteFrom(String? input) {
  final trimmed = input?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final spelled = trimmed.contains('://') ? trimmed : 'https://$trimmed';
  final uri = Uri.tryParse(spelled);
  if (uri == null || uri.scheme != 'https') return null;
  if (uri.userInfo.isNotEmpty || !_hostName.hasMatch(uri.host)) return null;
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
  );
}

/// The ticket key [url] opens when it is a `/browse/KEY` link on [site],
/// else null.
String? jiraKeyOf(Uri url, {required Uri site}) {
  final onSite =
      url.scheme == site.scheme &&
      url.host == site.host &&
      url.port == site.port;
  // A trailing slash adds an empty last segment.
  final path = url.pathSegments.where((segment) => segment.isNotEmpty).toList();
  if (!onSite || path.length != 2 || path.first != 'browse') return null;
  return _ticketKey.hasMatch(path.last) ? path.last : null;
}

/// The card for the issue Jira's REST API (v3) returned as [json], or null
/// when it carries no key or no summary.
LinkPreview? jiraPreview(Map<String, dynamic> json) {
  final key = json['key'];
  final fields = json['fields'];
  if (key is! String || fields is! Map) return null;
  final summary = fields['summary'];
  if (summary is! String) return null;
  final type = _named(fields['issuetype']);
  final status = fields['status'];
  return LinkPreview(
    siteName: type == null ? key : '$key · $type',
    title: summary,
    ticket: TicketFacts(
      key: key,
      type: type,
      status: _named(status),
      stage: statusStageOf(_named(status, 'statusCategory', 'key')),
      priority: _named(fields['priority']),
      assignee: _named(fields['assignee'], 'displayName'),
    ),
    description: _plainText(fields['description']),
  );
}

/// The string at [property] of [field], or under [inner] within it when
/// given, or null when either is missing or not that shape.
String? _named(Object? field, [String property = 'name', String? inner]) {
  final value = field is Map ? field[property] : null;
  if (inner == null) return value is String ? value : null;
  return _named(value, inner);
}

/// The words of an Atlassian Document Format tree, on one line, or null when
/// it holds none.
String? _plainText(Object? document) {
  final words = StringBuffer();
  void walk(Object? node) {
    if (node is! Map) return;
    final text = node['text'];
    if (text is String) words.write(text);
    final content = node['content'];
    if (content is! List) return;
    content.forEach(walk);
    words.write(' ');
  }

  walk(document);
  final line = words.toString().replaceAll(_whitespace, ' ').trim();
  return line.isEmpty ? null : line;
}
