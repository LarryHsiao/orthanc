import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'window_status.dart';

/// How long after one reading of the status files the next begins.
const statusInterval = Duration(seconds: 5);

/// How long a server may take to accept a connection before it counts as
/// gone.
const _connectTimeout = Duration(seconds: 1);

/// Whether something listens where [uri] points.
Future<bool> answers(Uri uri) async {
  try {
    final socket = await Socket.connect(
      uri.host,
      uri.port,
      timeout: _connectTimeout,
    );
    socket.destroy();
    return true;
  } on SocketException {
    return false;
  }
}

/// Keeps a [WindowStatus] of [directory], listing only the servers that
/// answer, from [start] until it is disposed.
class StatusWatch extends ValueNotifier<WindowStatus> {
  StatusWatch({required this.directory, this.isUp = answers})
    : super(const WindowStatus());

  final Directory directory;
  final Future<bool> Function(Uri uri) isUp;

  Timer? _timer;
  var _disposed = false;

  /// Reads now, and again [statusInterval] after each reading ends, however
  /// it ended: one that failed must not leave the bar frozen.
  Future<void> start() async {
    try {
      final status = await _read();
      if (!_disposed) value = status;
    } finally {
      if (!_disposed) _timer = Timer(statusInterval, start);
    }
  }

  Future<WindowStatus> _read() async {
    final status = readWindowStatus(directory, now: clock.now());
    final up = await Future.wait([
      for (final server in status.servers) isUp(server.uri),
    ]);
    return WindowStatus(
      servers: [
        for (final (index, server) in status.servers.indexed)
          if (up[index]) server,
      ],
      quotas: status.quotas,
      weather: status.weather,
      quote: status.quote,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
