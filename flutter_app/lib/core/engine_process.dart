import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

class EngineProcess {
  Process? _process;
  StreamSubscription<String>? _stderrSubscription;
  final StringBuffer _stderr = StringBuffer();

  Future<EngineConnection> start({
    required String executable,
    required String workspace,
    Duration startupTimeout = const Duration(seconds: 15),
  }) async {
    if (_process != null) {
      throw StateError('Stop the current Go engine before starting another.');
    }

    final token = _generateSessionToken();
    final process = await Process.start(executable, [
      '--workspace',
      workspace,
      '--port',
      '0',
      '--token',
      token,
    ]);
    _process = process;
    _stderr.clear();
    _stderrSubscription = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(_stderr.write);

    try {
      final line = await process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(startupTimeout);
      final ready = jsonDecode(line);
      if (ready is! Map<String, dynamic> ||
          ready['status'] != 'ready' ||
          ready['port'] is! int ||
          (ready['port'] as int) < 1 ||
          (ready['port'] as int) > 65535) {
        throw const FormatException(
          'Go engine returned an invalid ready message',
        );
      }
      return EngineConnection(port: ready['port'] as int, token: token);
    } catch (error, stackTrace) {
      await stop();
      Error.throwWithStackTrace(
        EngineStartupException(error, _stderr.toString()),
        stackTrace,
      );
    }
  }

  Future<void> stop() async {
    final process = _process;
    if (process == null) return;
    _process = null;

    process.kill(ProcessSignal.sigterm);
    try {
      await process.exitCode.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
    } finally {
      await _stderrSubscription?.cancel();
      _stderrSubscription = null;
    }
  }

  String _generateSessionToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}

class EngineConnection {
  const EngineConnection({required this.port, required this.token});

  final int port;
  final String token;
}

class EngineStartupException implements Exception {
  const EngineStartupException(this.cause, this.stderr);

  final Object cause;
  final String stderr;

  @override
  String toString() {
    final details = stderr.trim();
    return 'Go engine failed to start: $cause'
        '${details.isEmpty ? '' : '\n$details'}';
  }
}
