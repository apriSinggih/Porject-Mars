import 'dart:io';

class EngineLaunchConfig {
  const EngineLaunchConfig({
    required this.executable,
    required this.executableArguments,
    this.workingDirectory,
    required this.workspace,
  });

  final String executable;
  final List<String> executableArguments;
  final String? workingDirectory;
  final String workspace;
}

String engineBinaryName({bool? isWindows}) =>
    (isWindows ?? Platform.isWindows) ? 'mars_engine.exe' : 'mars_engine';

EngineLaunchConfig resolveEngineLaunchConfig({
  Map<String, String>? environment,
  String? resolvedExecutable,
  String? currentDirectory,
  bool? isWindows,
}) {
  final env = environment ?? Platform.environment;
  final exePath = resolvedExecutable ?? Platform.resolvedExecutable;
  final cwd = currentDirectory ?? Directory.current.path;
  final binaryName = engineBinaryName(isWindows: isWindows);
  final sep = Platform.pathSeparator;

  final exeDir = File(exePath).parent.path;
  final configuredDirectory = env['MARS_ENGINE_DIR'];
  final engineDirectory =
      configuredDirectory == null || configuredDirectory.isEmpty
      ? _findEngineDirectory(cwd)
      : Directory(configuredDirectory).absolute.path;

  final bundledSampleWorkspace = _firstExistingDir([
    '$exeDir${sep}data${sep}sample_workspace',
    if (engineDirectory != null) '$engineDirectory${sep}sample_workspace',
  ]);

  final configuredWorkspace = env['MARS_WORKSPACE_PATH'];
  final resolvedWorkspace =
      configuredWorkspace != null && configuredWorkspace.isNotEmpty
      ? Directory(configuredWorkspace).absolute.path
      : bundledSampleWorkspace;

  if (resolvedWorkspace == null) {
    throw StateError(
      'Set MARS_WORKSPACE_PATH, or bundle sample_workspace alongside the application.',
    );
  }

  final configuredExecutable = env['MARS_ENGINE_PATH'];
  if (configuredExecutable != null && configuredExecutable.isNotEmpty) {
    return EngineLaunchConfig(
      executable: File(configuredExecutable).absolute.path,
      executableArguments: const <String>[],
      workingDirectory: engineDirectory,
      workspace: resolvedWorkspace,
    );
  }

  final bundledExecutable = _firstExistingFile([
    '$exeDir${sep}data${sep}engine$sep$binaryName',
    '$exeDir$sep$binaryName',
    if (engineDirectory != null) '$engineDirectory${sep}bin$sep$binaryName',
  ]);
  if (bundledExecutable != null) {
    return EngineLaunchConfig(
      executable: bundledExecutable,
      executableArguments: const <String>[],
      workingDirectory: File(bundledExecutable).parent.path,
      workspace: resolvedWorkspace,
    );
  }

  if (engineDirectory == null) {
    throw StateError(
      'Could not locate $binaryName next to the app bundle or in go_engine/. '
      'Build the Go engine binary or set MARS_ENGINE_PATH.',
    );
  }

  return EngineLaunchConfig(
    executable: 'go',
    executableArguments: const ['run', './cmd/engine'],
    workingDirectory: engineDirectory,
    workspace: resolvedWorkspace,
  );
}

String? _firstExistingFile(List<String> candidates) {
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file.absolute.path;
    }
  }
  return null;
}

String? _firstExistingDir(List<String> candidates) {
  for (final path in candidates) {
    final dir = Directory(path);
    if (dir.existsSync()) {
      return dir.absolute.path;
    }
  }
  return null;
}

String? _findEngineDirectory(String cwd) {
  final sep = Platform.pathSeparator;
  for (final candidate in [
    Directory('$cwd${sep}go_engine'),
    Directory('$cwd$sep..${sep}go_engine'),
  ]) {
    if (Directory(
      '${candidate.path}${sep}cmd${sep}engine',
    ).existsSync()) {
      return candidate.absolute.path;
    }
  }
  return null;
}
