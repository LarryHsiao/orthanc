import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/program_status.dart';

String _base64(String text) => base64.encode(utf8.encode(text));

ProgramStatus? _status(String body) =>
    (parseProgramStatus(body) as StatusReport).status;

void main() {
  test('reads a question mark as the support query', () {
    final signal = parseProgramStatus('?');

    expect(signal, isA<StatusQuery>());
  });

  test('reads each state Claude Code can report', () {
    for (final expected in ProgramState.values) {
      final status = _status('state=${expected.name}:app=claude-code');

      expect(status?.state, expected);
    }
  });

  test('decodes the message of a blocked report', () {
    const expected = ProgramStatus(ProgramState.blocked, 'trust this folder');

    final status = _status(
      'state=blocked:app=claude-code:kind=permission'
      ':msg=${_base64('trust this folder')}',
    );

    expect(status, expected);
  });

  test('discards a report whose message holds control characters', () {
    const StatusSignal? expected = null;

    final signal = parseProgramStatus(
      'state=blocked:msg=${_base64('run\nthis?\u001b\tyes')}',
    );

    expect(signal, expected);
  });

  test('discards a report whose message cannot be decoded', () {
    const StatusSignal? expected = null;

    expect(parseProgramStatus('state=blocked:msg=!!!'), expected);
    // Valid base64, but the single byte 0xFF is not UTF-8.
    expect(parseProgramStatus('state=blocked:msg=/w=='), expected);
  });

  test('strips characters that would reorder or hide the message', () {
    const expected = 'delete safe.txt';

    final status = _status(
      'state=blocked:msg=${_base64('delete \u202esafe\u2066.\u200btxt\ufeff')}',
    );

    expect(status?.message, expected);
  });

  test('reads clear as a report with no status', () {
    const ProgramStatus? expected = null;

    final status = _status('state=clear');

    expect(status, expected);
  });

  test('ignores a report with no state or an unknown one', () {
    const StatusSignal? expected = null;

    expect(parseProgramStatus('app=claude-code'), expected);
    expect(parseProgramStatus('state=sleeping'), expected);
    expect(parseProgramStatus(''), expected);
  });

  test('ignores a report about a sub-task, which carries an id', () {
    const StatusSignal? expected = null;

    final signal = parseProgramStatus('state=done:id=agent/1');

    expect(signal, expected);
  });

  test('discards a report longer than the protocol allows', () {
    const StatusSignal? expected = null;

    final signal = parseProgramStatus('state=done:app=${'a' * 4096}');

    expect(signal, expected);
  });

  group('statusLabel', () {
    test('is empty with no status and when idle', () {
      const expected = '';

      expect(statusLabel(null), expected);
      expect(statusLabel(const ProgramStatus(ProgramState.idle, '')), expected);
    });

    test('is the state name while working and when done', () {
      expect(
        statusLabel(const ProgramStatus(ProgramState.working, 'compiling')),
        'working',
      );
      expect(statusLabel(const ProgramStatus(ProgramState.done, '')), 'done');
    });

    test('adds the reason when blocked or failed', () {
      const expected = 'blocked: trust this folder';

      final label = statusLabel(
        const ProgramStatus(ProgramState.blocked, 'trust this folder'),
      );

      expect(label, expected);
    });

    test('is the bare state when blocked without a reason', () {
      const expected = 'blocked';

      final label = statusLabel(const ProgramStatus(ProgramState.blocked, ''));

      expect(label, expected);
    });
  });

  group('statusMark', () {
    test('marks each state the bars show', () {
      const expected = {
        ProgramState.idle: '',
        ProgramState.working: '⏳',
        ProgramState.blocked: '❓',
        ProgramState.done: '✅',
        ProgramState.error: '❌',
      };

      final marks = {
        for (final state in ProgramState.values) state: statusMark(state),
      };

      expect(marks, expected);
    });
  });

  group('statusReason', () {
    test('is the message when blocked or failed', () {
      const expected = ['trust this folder', 'rate limit reached'];

      final reasons = [
        statusReason(
          const ProgramStatus(ProgramState.blocked, 'trust this folder'),
        ),
        statusReason(
          const ProgramStatus(ProgramState.error, 'rate limit reached'),
        ),
      ];

      expect(reasons, expected);
    });

    test('is empty while working or when done, whatever the message', () {
      const expected = ['', ''];

      final reasons = [
        statusReason(const ProgramStatus(ProgramState.working, 'compiling')),
        statusReason(const ProgramStatus(ProgramState.done, 'all green')),
      ];

      expect(reasons, expected);
    });
  });
}
