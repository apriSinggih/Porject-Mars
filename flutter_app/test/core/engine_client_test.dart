import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_client.dart';
import 'package:mars_flutter_app/shared/models/api_models.dart';

void main() {
  late HttpServer server;
  late EngineClient client;
  String? authorization;
  JsonMap? executePayload;

  setUp(() async {
    authorization = null;
    executePayload = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      response.headers.contentType = ContentType.json;
      switch (request.uri.path) {
        case '/health':
          response.write(
            jsonEncode({'status': 'ok', 'version': 'dev', 'workspace': '/tmp'}),
          );
          break;
        case '/api/workspace':
          authorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          response.write(
            jsonEncode({
              'success': true,
              'data': {
                'collections': [
                  {
                    'name': 'Sample API',
                    'request_tree': [],
                    'environments': [],
                  },
                ],
              },
            }),
          );
          break;
        case '/api/execute':
          authorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          executePayload = jsonDecode(await utf8.decoder.bind(request).join());
          response.write(
            jsonEncode({
              'success': true,
              'data': {
                'status': 200,
                'status_text': 'OK',
                'headers': {},
                'body': 'ok',
                'body_size_bytes': 2,
                'timing_metrics': {'total_ms': 4.5},
              },
            }),
          );
          break;
        default:
          response.statusCode = HttpStatus.notFound;
      }
      await response.close();
    });
    client = EngineClient(port: server.port, sessionToken: 'test-token');
  });

  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
  });

  test('health is public and workspace uses the bearer token', () async {
    expect((await client.health()).status, 'ok');

    final workspace = await client.workspace();
    expect(workspace.data?.collections.single.name, 'Sample API');
    expect(authorization, 'Bearer test-token');
  });

  test('execute posts the request DTO and parses response timing', () async {
    final result = await client.execute(
      const ExecuteRequestDto(
        request: RequestDto(method: 'GET', url: 'https://example.test'),
        environment: 'local',
      ),
    );

    expect(result.data?.status, 200);
    expect(result.data?.timingMetrics.totalMs, 4.5);
    expect(authorization, 'Bearer test-token');
    expect(executePayload?['environment'], 'local');
    expect(executePayload?['request']['method'], 'GET');
  });
}
