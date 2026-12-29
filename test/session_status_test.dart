import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/session.dart';

String _osc(String body) => '\x1b]7501;$body\x1b\\';

const _prompt = '\x1b]133;A\x1b\\';

Session _session() => Session(id: 'a', executable: 'cmd.exe');

void main() {
  test('answers the support query ahead of the device attributes', () {
    const expected = [programStatusReply, '\x1b[?1;2c'];
    final session = _session();
    final sent = <String>[];
    session.terminal.onOutput = sent.add;

    session.terminal.write('${_osc('?')}\x1b[c');

    expect(sent, expected);
  });

  test('holds the status the program reports', () {
    const expected = ProgramStatus(ProgramState.blocked, 'trust this folder');
    final session = _session();
    final message = base64.encode(utf8.encode('trust this folder'));

    session.terminal.write(_osc('state=blocked:msg=$message'));

    expect(session.programStatus.value, expected);
  });

  test('drops the status when the program withdraws it', () {
    const ProgramStatus? expected = null;
    final session = _session();
    session.terminal.write(_osc('state=working'));

    session.terminal.write(_osc('state=clear'));

    expect(session.programStatus.value, expected);
  });

  test('ignores other private sequences', () {
    const ProgramStatus? expected = null;
    final session = _session();

    session.terminal.write('\x1b]7777;state=working\x1b\\');

    expect(session.programStatus.value, expected);
  });

  for (final state in ['blocked', 'done', 'error']) {
    test('wants attention when an unfocused program reports $state', () {
      const expected = true;
      final session = _session();

      session.terminal.write(_osc('state=$state'));

      expect(session.needsAttention.value, expected);
    });
  }

  test('stops wanting attention once the program is working again', () {
    const expected = false;
    final session = _session();
    session.terminal.write(_osc('state=blocked'));

    session.terminal.write(_osc('state=working'));

    expect(session.needsAttention.value, expected);
  });

  test('a program that reports status is not judged by its title', () {
    fakeAsync((async) {
      const expected = false;
      final session = _session();
      session.terminal.write(_osc('state=working'));

      session.activity.value = 'one';
      session.activity.value = 'two';
      async.elapse(const Duration(seconds: 5));

      expect(session.needsAttention.value, expected);
    });
  });

  test('a report cancels a title burst already counting down', () {
    fakeAsync((async) {
      const expected = false;
      final session = _session();
      session.activity.value = 'one';
      session.activity.value = 'two';

      session.terminal.write(_osc('state=working'));
      async.elapse(const Duration(seconds: 5));

      expect(session.needsAttention.value, expected);
    });
  });

  for (final state in ['working', 'blocked']) {
    test('a new shell prompt drops a $state status left behind', () {
      const ProgramStatus? expected = null;
      final session = _session();
      session.terminal.write(_osc('state=$state'));

      session.terminal.write(_prompt);

      expect(session.programStatus.value, expected);
      expect(session.needsAttention.value, false);
    });
  }

  test('a new shell prompt keeps the result of a finished program', () {
    const expected = ProgramStatus(ProgramState.done, '');
    final session = _session();
    session.terminal.write(_osc('state=done'));

    session.terminal.write(_prompt);

    expect(session.programStatus.value, expected);
    expect(session.needsAttention.value, true);
  });

  test('judges by the title again after a new shell prompt', () {
    fakeAsync((async) {
      const expected = true;
      final session = _session();
      session.terminal.write(_osc('state=done'));
      session.terminal.write(_prompt);
      session.needsAttention.value = false;

      session.activity.value = 'one';
      session.activity.value = 'two';
      async.elapse(const Duration(seconds: 5));

      expect(session.needsAttention.value, expected);
    });
  });

  test('judges by the title again once the status is withdrawn', () {
    fakeAsync((async) {
      const expected = true;
      final session = _session();
      session.terminal.write(_osc('state=working'));
      session.terminal.write(_osc('state=clear'));

      session.activity.value = 'one';
      session.activity.value = 'two';
      async.elapse(const Duration(seconds: 5));

      expect(session.needsAttention.value, expected);
    });
  });

  test('counts an answer when working turns to done', () {
    const expected = 1;
    final session = _session();
    session.terminal.write(_osc('state=working'));

    session.terminal.write(_osc('state=done'));

    expect(session.answers.value, expected);
  });

  test('counts no answer for a done with no work before it', () {
    const expected = 0;
    final session = _session();

    session.terminal.write(_osc('state=done'));

    expect(session.answers.value, expected);
  });

  test('counts no answer when work ends in an error', () {
    const expected = 0;
    final session = _session();
    session.terminal.write(_osc('state=working'));

    session.terminal.write(_osc('state=error'));

    expect(session.answers.value, expected);
  });

  test('counts each answer of a session once', () {
    const expected = 2;
    final session = _session();

    for (var turn = 0; turn < 2; turn++) {
      session.terminal.write(_osc('state=working'));
      session.terminal.write(_osc('state=done'));
      session.terminal.write(_osc('state=done'));
    }

    expect(session.answers.value, expected);
  });

  /// How long the last answer took when the program reports each state in
  /// turn, spending the minutes beside it there.
  Duration answerTime(List<(String, int)> states) => fakeAsync((async) {
    final session = _session();
    for (final (state, minutes) in states) {
      session.terminal.write(_osc('state=$state'));
      async.elapse(Duration(minutes: minutes));
    }
    return session.answerTime;
  });

  test('times an answer from the start of its work to its end', () {
    const expected = Duration(minutes: 12);

    expect(answerTime([('idle', 5), ('working', 12), ('done', 30)]), expected);
  });

  test('leaves the time spent blocked out of an answer', () {
    const expected = Duration(minutes: 7);

    final actual = answerTime([
      ('working', 3),
      ('blocked', 60),
      ('working', 4),
      ('done', 0),
    ]);

    expect(actual, expected);
  });

  test('keeps timing through repeated reports of work', () {
    const expected = Duration(minutes: 7);

    expect(answerTime([('working', 3), ('working', 4), ('done', 0)]), expected);
  });

  for (final end in ['done', 'error', 'idle', 'clear']) {
    test('times work after $end afresh', () {
      const expected = Duration(minutes: 2);

      final actual = answerTime([
        ('working', 9),
        (end, 1),
        ('working', 2),
        ('done', 0),
      ]);

      expect(actual, expected);
    });
  }

  test('stops timing when the program is killed', () {
    fakeAsync((async) {
      const expected = Duration(minutes: 9);
      final session = _session();
      session.terminal.write(_osc('state=working'));
      async.elapse(expected);
      session.terminal.write(_prompt);

      async.elapse(const Duration(minutes: 5));

      expect(session.answerTime, expected);
    });
  });

  test('times work afresh after the program was killed', () {
    fakeAsync((async) {
      const expected = Duration(minutes: 2);
      final session = _session();
      session.terminal.write(_osc('state=working'));
      async.elapse(const Duration(minutes: 9));
      session.terminal.write(_prompt);
      session.terminal.write(_osc('state=working'));
      async.elapse(expected);

      session.terminal.write(_osc('state=done'));

      expect(session.answerTime, expected);
    });
  });
}
