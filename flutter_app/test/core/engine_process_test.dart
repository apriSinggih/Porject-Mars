import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_process.dart';

void main() {
  test('reads the ready port and stops the child process', () async {
    if (!Platform.isLinux) return;

    var healthChecks = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      healthChecks++;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        '{"status":"${healthChecks == 1 ? 'starting' : 'ok'}","version":"test"}',
      );
      await request.response.close();
    });
    addTearDown(() => server.close(force: true));

    final directory = await Directory.systemTemp.createTemp('mars-engine-test');
    addTearDown(() => directory.delete(recursive: true));
    final executable = File('${directory.path}/fake-engine');
    final argumentsFile = '${directory.path}/arguments.txt';
    await executable.writeAsString('''
#!/bin/sh
printf '%s\\n' "\$@" > "$argumentsFile"
printf '%s\\n' '{"status":"ready","port":${server.port}}'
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
      healthPollInterval: const Duration(milliseconds: 10),
    );
    expect(connection.port, server.port);
    expect(connection.token.length, 43);
    expect(healthChecks, greaterThan(1));
    expect(await File(argumentsFile).readAsLines(), [
      '--workspace',
      directory.path,
      '--port',
      '0',
      '--token',
      connection.token,
    ]);
    await engine.stop();
  });
}
