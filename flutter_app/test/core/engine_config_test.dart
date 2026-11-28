import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_config.dart';

void main() {
  test('prefers bundled binary and workspace next to executable', () async {
    final temp = await Directory.systemTemp.createTemp('mars-bundle-test');
    addTearDown(() => temp.delete(recursive: true));

    final bundleDir = Directory('${temp.path}/bundle')..createSync();
    final engineDir = Directory('${bundleDir.path}/data/engine')
      ..createSync(recursive: true);
    final workspaceDir = Directory('${bundleDir.path}/data/sample_workspace')
      ..createSync(recursive: true);

    final binaryName = engineBinaryName();
    final engineBin = File('${engineDir.path}/$binaryName')..createSync();
    final appBin = File('${bundleDir.path}/mars_flutter_app')..createSync();

    final config = resolveEngineLaunchConfig(
      environment: const {},
      resolvedExecutable: appBin.path,
      currentDirectory: temp.path,
    );

    expect(config.executable, engineBin.absolute.path);
    expect(config.executableArguments, isEmpty);
    expect(config.workspace, workspaceDir.absolute.path);
  });

  test('respects MARS_ENGINE_PATH and MARS_WORKSPACE_PATH overrides', () async {
    final temp = await Directory.systemTemp.createTemp('mars-override-test');
    addTearDown(() => temp.delete(recursive: true));

    final customEngine = File('${temp.path}/custom_engine')..createSync();
    final customWorkspace = Directory('${temp.path}/ws')..createSync();

    final config = resolveEngineLaunchConfig(
      environment: {
        'MARS_ENGINE_PATH': customEngine.path,
        'MARS_WORKSPACE_PATH': customWorkspace.path,
      },
      resolvedExecutable: '${temp.path}/mars_flutter_app',
      currentDirectory: temp.path,
    );

    expect(config.executable, customEngine.absolute.path);
    expect(config.workspace, customWorkspace.absolute.path);
  });
}
