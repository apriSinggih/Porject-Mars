import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_process.dart';

void main() {
  test('reads the ready port and stops the child process', () async {
    if (!Platform.isLinux) return;

    final directory = await Directory.systemTemp.createTemp('mars-engine-test');
    addTearDown(() => directory.delete(recursive: true));
    final executable = File('${directory.path}/fake-engine');
    await executable.writeAsString('''
#!/bin/sh
printf '%s\\n' '{"status":"ready","port":43210}'
exec /bin/sleep 60
''');
    final chmod = await Process.run('chmod', ['u+x', executable.path]);
    if (chmod.exitCode != 0) {
      fail('Could not make test engine executable: ${chmod.stderr}');
    }

    final engine = EngineProcess();
    final connection = await engine.start(
      executable: executable.path,
      workspace: directory.path,
    );
    expect(connection.port, 43210);
    expect(connection.token.length, 43);
    await engine.stop();
  });
}
