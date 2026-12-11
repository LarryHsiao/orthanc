/// The Program Status Protocol (OSC 7501): how a program in a pane says what
/// it is doing, rather than the app guessing from its output. Claude Code
/// speaks it once the terminal answers its support query.
/// Spec: https://www.superlogical.com/rex/docs/build/program-status
library;

import 'dart:convert';

/// The OSC code the protocol travels under.
const programStatusOsc = '7501';

/// The answer to a program's support query. A reply naming no states means all
/// of them are understood.
const programStatusReply = '\x1b]$programStatusOsc;?\x1b\\';

/// The protocol's limit on one report; a longer one is discarded whole.
const _maxReportLength = 4096;

const _clearState = 'clear';

final _controlCharacters = RegExp(r'[\x00-\x1f\x7f-\x9f]');

/// Characters that draw nothing but can reorder or hide the text around them:
/// zero-width marks, bidirectional embeddings and isolates, and the BOM.
final _invisibleCharacters = RegExp(
  r'[\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]',
);

enum ProgramState { idle, working, blocked, done, error }

/// What a program last said about itself.
class ProgramStatus {
  const ProgramStatus(this.state, this.message);

  final ProgramState state;

  /// The program's own words, such as why it is blocked. One line, possibly
  /// empty.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is ProgramStatus &&
      other.state == state &&
      other.message == message;

  @override
  int get hashCode => Object.hash(state, message);

  @override
  String toString() => 'ProgramStatus(${state.name}, "$message")';
}

/// One OSC 7501 sequence, understood.
sealed class StatusSignal {
  const StatusSignal();
}

/// The program asks whether this terminal understands status reports.
class StatusQuery extends StatusSignal {
  const StatusQuery();
}

/// The program reports its status; null means it withdraws the last one.
class StatusReport extends StatusSignal {
  const StatusReport(this.status);

  final ProgramStatus? status;
}

/// Reads the text following `OSC 7501 ;`. Null for anything to be ignored: a
/// malformed or oversized report, an unknown state, or a report carrying an
/// `id`, which is about a sub-task rather than the pane's program.
StatusSignal? parseProgramStatus(String body) {
  if (body.length > _maxReportLength) return null;
  if (body.trim() == '?') return const StatusQuery();

  final fields = _fields(body);
  if (fields.containsKey('id')) return null;
  final stateName = fields['state'];
  if (stateName == _clearState) return const StatusReport(null);
  final state = ProgramState.values.asNameMap()[stateName];
  if (state == null) return null;
  final message = _message(fields['msg']);
  if (message == null) return null;
  return StatusReport(ProgramStatus(state, message));
}

/// [status] in words, for a tooltip and a screen reader; empty when there is
/// nothing to say.
String statusLabel(ProgramStatus? status) {
  if (status == null || status.state == ProgramState.idle) return '';
  final reason = statusReason(status);
  if (reason.isEmpty) return status.state.name;
  return '${status.state.name}: $reason';
}

/// The mark the bars show for [state] in place of its name; empty when idle.
String statusMark(ProgramState state) => switch (state) {
  ProgramState.idle => '',
  ProgramState.working => '⏳',
  ProgramState.blocked => '❓',
  ProgramState.done => '✅',
  ProgramState.error => '❌',
};

/// The program's own words when [status] is one the reader acts on —
/// blocked or failed — and empty otherwise.
String statusReason(ProgramStatus status) {
  final explains =
      status.state == ProgramState.blocked ||
      status.state == ProgramState.error;
  return explains ? status.message : '';
}

/// `key=value` pairs separated by colons. A value may itself hold `=`.
Map<String, String> _fields(String body) {
  final fields = <String, String>{};
  for (final pair in body.split(':')) {
    final equals = pair.indexOf('=');
    if (equals < 0) continue;
    fields[pair.substring(0, equals).trim()] = pair
        .substring(equals + 1)
        .trim();
  }
  return fields;
}

/// The base64 `msg` field as one printable line, empty when there is none.
/// Null when it cannot be decoded or holds control characters: the protocol
/// has such a report discarded whole. It is text from an untrusted program, so
/// invisible characters are removed before it reaches the UI.
String? _message(String? encoded) {
  if (encoded == null) return '';
  try {
    final text = utf8.decode(base64.decode(base64.normalize(encoded)));
    if (text.contains(_controlCharacters)) return null;
    return text.replaceAll(_invisibleCharacters, '').trim();
  } on FormatException {
    return null;
  }
}
