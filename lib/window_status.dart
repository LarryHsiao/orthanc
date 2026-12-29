import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'hyperlink.dart';

/// The environment variable that names [statusDirectory] to a pane's
/// programs. Finding it set, a program may leave out of its own output what
/// it writes there, since the status bar shows it once for the whole window.
const statusDirectoryVariable = 'ORTHANC_STATUS_DIR';

/// How long a quota reading is taken as current.
const quotaFreshFor = Duration(minutes: 15);

/// How long a quota reading is shown at all: past this, even the longer of
/// its two windows has started over.
const quotaKeptFor = Duration(days: 7);

/// How long the weather is shown after it was written.
const weatherKeptFor = Duration(hours: 3);

/// How long a quote is shown after it was written.
const quoteKeptFor = Duration(hours: 3);

/// More than any status file runs to; a longer one is not one.
const _longestFile = 64 * 1024;

/// The last second a time in a status file may name: the start of 2100. A
/// time given in milliseconds by mistake lies far beyond it.
const _latestSecond = 4102444800;

const _highestPort = 65535;
const _quotaPrefix = 'quota-';
const _loopbackHosts = {'localhost', '127.0.0.1', '::1'};

/// Where a pane's programs leave what the status bar shows. Every window
/// reads the same one.
Directory statusDirectory() =>
    Directory(p.join(Directory.systemTemp.path, 'orthanc-status'));

/// A server on this machine, by the name its status file gives it.
class LocalServer {
  const LocalServer({required this.label, required this.uri});

  final String label;
  final Uri uri;
}

/// What is left of one of an account's rate limits.
class QuotaWindow {
  const QuotaWindow({required this.remainingPercent, this.resetsAt});

  final int remainingPercent;
  final DateTime? resetsAt;
}

/// One account's rate limits, as last written at [updatedAt].
class AccountQuota {
  const AccountQuota({
    required this.account,
    required this.updatedAt,
    this.mark = '',
    this.fiveHour,
    this.sevenDay,
  });

  final String account;

  /// The emoji that stands for the account where its name has no room.
  final String mark;
  final DateTime updatedAt;
  final QuotaWindow? fiveHour;
  final QuotaWindow? sevenDay;

  /// What stands for the account in the bar: [mark], or without one, its name.
  String get label => mark.isEmpty ? account : mark;

  /// The windows that are known, by the name each is shown under.
  List<(String, QuotaWindow)> get windows => [
    if (fiveHour case final window?) ('5h', window),
    if (sevenDay case final window?) ('7d', window),
  ];

  bool isStale(DateTime now) => now.difference(updatedAt) > quotaFreshFor;
}

/// Everything the status bar shows.
class WindowStatus {
  const WindowStatus({
    this.servers = const [],
    this.quotas = const [],
    this.weather,
    this.quote,
  });

  final List<LocalServer> servers;
  final List<AccountQuota> quotas;
  final String? weather;
  final String? quote;
}

/// Reads the status files in [directory]. One that is missing, malformed or
/// too old at [now] counts as not there.
WindowStatus readWindowStatus(Directory directory, {required DateTime now}) {
  return WindowStatus(
    servers: _servers(_readJson(File(p.join(directory.path, 'servers.json')))),
    quotas: _quotas(directory, now),
    weather: _text(directory, 'weather.json', now, keptFor: weatherKeptFor),
    quote: _text(directory, 'quote.json', now, keptFor: quoteKeptFor),
  );
}

Map<String, dynamic> _readJson(File file) {
  try {
    if (file.lengthSync() > _longestFile) return const {};
    final decoded = jsonDecode(file.readAsStringSync());
    return decoded is Map<String, dynamic> ? decoded : const {};
  } on FileSystemException {
    return const {};
  } on FormatException {
    return const {};
  }
}

List<LocalServer> _servers(Map<String, dynamic> json) {
  final entries = json['servers'];
  if (entries is! List) return const [];
  return [for (final entry in entries) ?_server(entry)];
}

/// Only a server on this machine: the bar connects to each one it lists,
/// which a file must not be able to turn into a request to anywhere else.
LocalServer? _server(Object? entry) {
  if (entry case {'label': final String label, 'url': final String url}) {
    final uri = Uri.tryParse(url);
    if (label.trim().isEmpty || uri == null) return null;
    if (!isLaunchableHyperlink(url)) return null;
    if (!_loopbackHosts.contains(uri.host)) return null;
    if (uri.port < 1 || uri.port > _highestPort) return null;
    return LocalServer(label: label.trim(), uri: uri);
  }
  return null;
}

List<AccountQuota> _quotas(Directory directory, DateTime now) {
  final quotas = [
    for (final file in _quotaFiles(directory)) ?_quota(_readJson(file), now),
  ];
  return quotas..sort((a, b) => a.account.compareTo(b.account));
}

List<File> _quotaFiles(Directory directory) {
  try {
    return [
      for (final file in directory.listSync().whereType<File>())
        if (p.basename(file.path).startsWith(_quotaPrefix) &&
            p.extension(file.path) == '.json')
          file,
    ];
  } on FileSystemException {
    return const [];
  }
}

AccountQuota? _quota(Map<String, dynamic> json, DateTime now) {
  final account = json['account'];
  final mark = json['mark'];
  final updatedAt = _time(json['updatedAt']);
  final fiveHour = _window(json['fiveHour']);
  final sevenDay = _window(json['sevenDay']);
  if (account is! String || updatedAt == null) return null;
  if (fiveHour == null && sevenDay == null) return null;
  if (now.difference(updatedAt) > quotaKeptFor) return null;
  return AccountQuota(
    account: account,
    mark: mark is String ? mark : '',
    updatedAt: updatedAt,
    fiveHour: fiveHour,
    sevenDay: sevenDay,
  );
}

QuotaWindow? _window(Object? json) {
  if (json case {'usedPercent': final num used}) {
    return QuotaWindow(
      remainingPercent: 100 - used.clamp(0, 100).round(),
      resetsAt: _time(json['resetsAt']),
    );
  }
  return null;
}

/// The line a `{text, updatedAt}` file holds, for [keptFor] after it was
/// written.
String? _text(
  Directory directory,
  String name,
  DateTime now, {
  required Duration keptFor,
}) {
  final json = _readJson(File(p.join(directory.path, name)));
  final text = json['text'];
  final updatedAt = _time(json['updatedAt']);
  if (text is! String || text.trim().isEmpty || updatedAt == null) return null;
  if (now.difference(updatedAt) > keptFor) return null;
  return text.trim();
}

/// A time given as whole seconds since the Unix epoch.
DateTime? _time(Object? seconds) {
  if (seconds is! int || seconds < 0 || seconds > _latestSecond) return null;
  return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
}
