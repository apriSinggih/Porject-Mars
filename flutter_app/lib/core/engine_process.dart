import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'engine_client.dart';

class EngineProcess {
  Process? _process;
  Future<Process>? _spawnFuture;
  int? _processExitCode;
  StreamSubscription<String>? _stderrSubscription;
  final StringBuffer _stderr = StringBuffer();
  bool _stopRequested = false;

  Future<EngineConnection> start({
    required String executable,
    required String workspace,
    String? workingDirectory,
    List<String> executableArguments = const [],
    Duration startupTimeout = const Duration(seconds: 30),
    Duration healthPollInterval = const Duration(milliseconds: 100),
  }) async {
    if (_process != null || _spawnFuture != null) {
      throw StateError('Stop the current Go engine before starting another.');
    }

    _stopRequested = false;
    _processExitCode = null;
    final token = _generateSessionToken();
    final spawning = Process.start(executable, [
      ...executableArguments,
      '--workspace',
      workspace,
      '--port',
      '0',
      '--token',
      token,
    ], workingDirectory: workingDirectory);
    _spawnFuture = spawning;
    late final Process process;
    try {
      process = await spawning;
    } finally {
      _spawnFuture = null;
    }
    if (_stopRequested) {
      await _terminate(process);
      throw StateError('Go engine startup was cancelled.');
    }

    _process = process;
    _stderr.clear();
    unawaited(
      process.exitCode.then<void>((code) {
        _processExitCode = code;
      }),
    );
    _stderrSubscription = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(_stderr.write);

    HttpClient? healthClient;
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
          !(_validPort(ready['port']))) {
        throw const FormatException(
          'Go engine returned an invalid ready message',
        );
      }
      healthClient = HttpClient();
      await _waitUntilHealthy(
        healthClient,
        ready['port'] as int,
        startupTimeout,
        healthPollInterval,
      );
      return EngineConnection(port: ready['port'] as int, token: token);
    } catch (error, stackTrace) {
      await stop();
      Error.throwWithStackTrace(
        EngineStartupException(error, _stderr.toString()),
        stackTrace,
      );
    } finally {
      healthClient?.close(force: true);
    }
  }

  Future<void> stop() async {
    _stopRequested = true;
    var process = _process;
    final spawning = _spawnFuture;
    if (process == null && spawning != null) {
      try {
        process = await spawning;
      } on ProcessException {
        return;
      }
      _process = process;
    }
    if (process == null) return;
    _process = null;

    await _terminate(process);
    await _stderrSubscription?.cancel();
    _stderrSubscription = null;
  }

  Future<void> dispose() => stop();

  Future<void> _waitUntilHealthy(
    HttpClient client,
    int port,
    Duration timeout,
    Duration pollInterval,
  ) async {
    if (timeout <= Duration.zero || pollInterval <= Duration.zero) {
      throw ArgumentError('Health timeout and poll interval must be positive.');
    }
    final stopwatch = Stopwatch()..start();
    final engineClient = EngineClient(
      port: port,
      sessionToken: '',
      httpClient: client,
    );
    try {
      while (stopwatch.elapsed < timeout) {
        if (_stopRequested) {
          throw StateError('Go engine startup was cancelled.');
        }
        final exitCode = _processExitCode;
        if (exitCode != null) {
          throw StateError('Go engine exited before becoming healthy (exit $exitCode).');
        }

        try {
          final health = await engineClient
              .health(timeout: const Duration(seconds: 1));
          if (health.status == 'ok') return;
        } on EngineClientException catch (error) {
          if (!error.isTransient) rethrow;
          // Retry transient network/timeout failures while the local HTTP server initializes.
        } on SocketException {
          // The listener may need a short time to begin serving after its ready line.
        } on HttpException {
          // Retry transient failures while the local HTTP server initializes.
        } on TimeoutException {
          // Retry until the startup deadline is reached.
        }

        await Future<void>.delayed(pollInterval);
      }
    } finally {
      engineClient.close(force: true);
    }
    throw TimeoutException('Go engine health check timed out after $timeout.');
  }

  Future<void> _terminate(Process process) async {
    process.kill(ProcessSignal.sigterm);
    try {
      await process.exitCode.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
    }
  }

  bool _validPort(Object? value) =>
      value is int && value > 0 && value <= 65535;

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
