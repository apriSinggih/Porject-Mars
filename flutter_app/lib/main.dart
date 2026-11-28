import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'core/engine_client.dart';
import 'core/engine_process.dart';
import 'features/workspace/workbench_screen.dart';

void main() {
  runApp(const MarsApp());
}

class MarsApp extends StatefulWidget {
  const MarsApp({super.key});

  @override
  State<MarsApp> createState() => _MarsAppState();
}

class _MarsAppState extends State<MarsApp> with WidgetsBindingObserver {
  final EngineProcess _engine = EngineProcess();
  String _status = 'Starting Go engine...';
  Object? _startupError;
  EngineClient? _client;
  bool _isRecovering = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_startEngine());
  }

  Future<void> _startEngine() async {
    setState(() {
      _status = 'Starting Go engine...';
      _startupError = null;
    });

    try {
      final config = _engineConfig();
      final connection = await _engine.start(
        executable: config.executable,
        executableArguments: config.executableArguments,
        workingDirectory: config.workingDirectory,
        workspace: config.workspace,
      );
      if (!mounted) {
        await _engine.stop();
        return;
      }
      final client = EngineClient(
        port: connection.port,
        sessionToken: connection.token,
      );
      setState(() {
        _client?.close(force: true);
        _client = client;
        _isRecovering = false;
        _status = 'Go engine is ready';
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _isRecovering = false;
          _startupError = error;
          _status = 'Go engine failed to start';
        });
      }
    }
  }

  Future<void> _restartEngine() async {
    if (_isRecovering) return;
    setState(() => _isRecovering = true);
    await _stopEngine();
    if (!mounted) return;
    await _startEngine();
  }

  Future<void> _stopEngine() async {
    _client?.close(force: true);
    _client = null;
    await _engine.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      unawaited(_stopEngine());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stopEngine());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
    );

    return MaterialApp(
      title: 'Mars API',
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: _client != null
          ? WorkbenchScreen(
              client: _client!,
              isEngineRecovering: _isRecovering,
              onRestartEngine: () => unawaited(_restartEngine()),
            )
          : _EngineStartupScreen(
              status: _status,
              error: _startupError,
              onRetry: _startEngine,
            ),
    );
  }
}

class _EngineStartupScreen extends StatelessWidget {
  const _EngineStartupScreen({
    required this.status,
    required this.error,
    required this.onRetry,
  });

  final String status;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mars API')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (error == null) ...[
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                      const SizedBox(width: 12),
                    ] else ...[
                      Icon(Icons.error_outline, color: theme.colorScheme.error),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(status, style: theme.textTheme.titleLarge),
                    ),
                  ],
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  SelectableText(
                    error.toString(),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry Startup'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

({
  String executable,
  List<String> executableArguments,
  String? workingDirectory,
  String workspace,
})
_engineConfig() {
  final environment = Platform.environment;
  final configuredDirectory = environment['MARS_ENGINE_DIR'];
  final engineDirectory =
      configuredDirectory == null || configuredDirectory.isEmpty
      ? _findEngineDirectory()
      : Directory(configuredDirectory).absolute.path;
  final configuredExecutable = environment['MARS_ENGINE_PATH'];
  final workspace = environment['MARS_WORKSPACE_PATH'];
  final resolvedWorkspace = workspace != null && workspace.isNotEmpty
      ? Directory(workspace).absolute.path
      : engineDirectory == null
      ? null
      : '$engineDirectory${Platform.pathSeparator}sample_workspace';

  if (resolvedWorkspace == null) {
    throw StateError(
      'Set MARS_WORKSPACE_PATH, or run the app from a checkout containing go_engine/sample_workspace.',
    );
  }

  if (configuredExecutable != null && configuredExecutable.isNotEmpty) {
    return (
      executable: File(configuredExecutable).absolute.path,
      executableArguments: const <String>[],
      workingDirectory: engineDirectory,
      workspace: resolvedWorkspace,
    );
  }
  if (engineDirectory == null) {
    throw StateError(
      'Set MARS_ENGINE_PATH to the Go engine binary, or run from the source checkout with Go installed.',
    );
  }
  return (
    executable: 'go',
    executableArguments: const ['run', './cmd/engine'],
    workingDirectory: engineDirectory,
    workspace: resolvedWorkspace,
  );
}

String? _findEngineDirectory() {
  for (final candidate in [
    Directory('${Directory.current.path}${Platform.pathSeparator}go_engine'),
    Directory(
      '${Directory.current.path}${Platform.pathSeparator}..${Platform.pathSeparator}go_engine',
    ),
  ]) {
    if (Directory(
      '${candidate.path}${Platform.pathSeparator}cmd${Platform.pathSeparator}engine',
    ).existsSync()) {
      return candidate.absolute.path;
    }
  }
  return null;
}
