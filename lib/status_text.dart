import 'window_status.dart';

/// "82%" of a quota's window, as the bar shows it.
String remainingText(QuotaWindow window) => '${window.remainingPercent}%';

/// How long ago [then] was, in its largest whole unit.
String agoText(DateTime then, DateTime now) {
  final age = now.difference(then);
  return age.inMinutes < 1 ? 'just now' : '${_spanText(age)} ago';
}

/// Everything known of [quota], for the tooltip.
String quotaDetail(AccountQuota quota, DateTime now) => [
  quota.account,
  for (final (name, window) in quota.windows) _windowDetail(name, window, now),
  'Updated ${agoText(quota.updatedAt, now)}',
].join('\n');

String _windowDetail(String name, QuotaWindow window, DateTime now) {
  final left = '$name: ${remainingText(window)} left';
  final resetsAt = window.resetsAt;
  if (resetsAt == null) return left;
  final wait = resetsAt.difference(now);
  if (wait.isNegative) return '$left, reset since';
  return '$left, resets in ${_spanText(wait)}';
}

String _spanText(Duration span) {
  if (span.inDays > 0) return '${span.inDays}d';
  if (span.inHours > 0) return '${span.inHours}h';
  return '${span.inMinutes}m';
}
