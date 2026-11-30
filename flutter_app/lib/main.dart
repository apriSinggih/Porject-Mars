import 'dart:async';

import 'package:flutter/material.dart';

import 'core/engine_client.dart';
import 'core/engine_config.dart';
import 'core/engine_process.dart';
import 'features/workspace/workbench_screen.dart';
import 'shared/theme/app_theme.dart';
import 'shared/widgets/surface_panel.dart';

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
  ThemeMode _themeMode = ThemeMode.light;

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
      final config = resolveEngineLaunchConfig();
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

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mars API',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      home: _client != null
          ? WorkbenchScreen(
              client: _client!,
              isEngineRecovering: _isRecovering,
              onRestartEngine: () => unawaited(_restartEngine()),
              onToggleTheme: _toggleTheme,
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
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SurfacePanel(
              elevated: true,
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.royalBlue,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            BoxShadow(
                              color: AppPalette.royalBlue.withValues(alpha: 0.35),
                              offset: const Offset(0, 3),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const Text(
                          'MARS',
                          style: TextStyle(
                            color: Colors.white,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                        const SizedBox(width: 10),
                        Text(
                          'Local API Client',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        if (error == null) ...[
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                          const SizedBox(width: 12),
                        ] else ...[
                          Icon(
                            Icons.error_outline,
                            color: theme.colorScheme.error,
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            status,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      SelectableText(
                        error.toString(),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      const SizedBox(height: 18),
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
        ),
      );
  }
}
