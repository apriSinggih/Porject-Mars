import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'core/engine_process.dart';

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
  EngineConnection? _connection;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_startEngine());
  }

  Future<void> _startEngine() async {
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
      setState(() {
        _connection = connection;
        _status = 'Go engine is ready';
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _startupError = error;
          _status = 'Go engine failed to start';
        });
      }
    }
  }

  Future<void> _stopEngine() async {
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
    return MaterialApp(
      title: 'Mars API',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.blueGrey)),
      home: Scaffold(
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
                  Text(_status, style: Theme.of(context).textTheme.titleLarge),
                  if (_connection case final connection?)
                    SelectableText('Listening on 127.0.0.1:${connection.port}'),
                  if (_startupError case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SelectableText(
                        error.toString(),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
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
