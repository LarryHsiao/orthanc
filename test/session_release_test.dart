import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_pty/flutter_pty.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/session.dart';

/// A pty that logs how it is released into [calls].
class _FakePty implements Pty {
  final calls = <String>[];
  final exit = Completer<int>();
  final answer = Completer<bool>();

  @override
  Stream<Uint8List> get output => const Stream.empty();

  @override
  Future<int> get exitCode => exit.future;

  @override
  void resize(int rows, int cols) {}

  @override
  void resume() {}

  @override
  Future<void> detach() async {}

  @override
  Future<bool> send(String endpoint, Uint8List metadata, {int targetPid = 0}) =>
      answer.future;

  @override
  void discard() => calls.add('discard');

  @override
  void close() => calls.add('close');

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    calls.add('kill');
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  ({Session session, _FakePty pty}) adopted({required bool isWindows}) {
    final session = Session(id: 'a', executable: 'sh', isWindows: isWindows);
    final pty = _FakePty();
    session.adoptPty(pty);
    return (session: session, pty: pty);
  }

  Future<bool> handOff(Session session) =>
      session.handOffTo('endpoint', metadata: Uint8List(0));

  test('disposing closes the pty off Windows', () {
    const expected = ['close'];
    final (:session, :pty) = adopted(isWindows: false);

    session.dispose();

    expect(pty.calls, expected);
  });

  test('disposing after the shell exited still closes the pty', () async {
    const expected = ['close'];
    final (:session, :pty) = adopted(isWindows: false);
    pty.exit.complete(0);
    await session.exitCode;

    session.dispose();

    expect(pty.calls, expected);
  });

  test('disposing on Windows kills the shell', () {
    const expected = ['kill'];
    final (:session, :pty) = adopted(isWindows: true);

    session.dispose();

    expect(pty.calls, expected);
  });

  test('disposing on Windows after the shell exited does nothing', () async {
    const expected = <String>[];
    final (:session, :pty) = adopted(isWindows: true);
    pty.exit.complete(0);
    await session.exitCode;

    session.dispose();

    expect(pty.calls, expected);
  });

  test('disposing mid-handoff leaves the pty until the answer', () async {
    const expected = <String>[];
    final (:session, :pty) = adopted(isWindows: false);
    final transfer = handOff(session);

    session.dispose();
    final callsWhileWaiting = [...pty.calls];
    pty.answer.complete(false);
    await transfer;

    expect(callsWhileWaiting, expected);
  });

  test('a refused handoff of a disposed session closes the pty', () async {
    const expected = ['close'];
    final (:session, :pty) = adopted(isWindows: false);
    final transfer = handOff(session);

    session.dispose();
    pty.answer.complete(false);
    await transfer;

    expect(pty.calls, expected);
  });

  test('an accepted handoff of a disposed session never closes', () async {
    const expected = ['discard'];
    final (:session, :pty) = adopted(isWindows: false);
    final transfer = handOff(session);

    session.dispose();
    pty.answer.complete(true);
    await transfer;

    expect(pty.calls, expected);
  });

  test('a disposed session never starts a process', () {
    final session = Session(id: 'a', executable: 'sh');
    session.dispose();

    session.start();

    expect(session.pid, isNull);
  });

  test('a disposed session closes a pty it is handed', () {
    const expected = ['close'];
    final session = Session(id: 'a', executable: 'sh', isWindows: false);
    final pty = _FakePty();
    session.dispose();

    session.adoptPty(pty);

    expect(pty.calls, expected);
  });
}
