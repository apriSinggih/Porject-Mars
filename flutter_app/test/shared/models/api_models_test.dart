import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/shared/models/api_models.dart';

void main() {
  test('execute payload uses Go JSON field names and excludes disabled rows', () {
    final payload = ExecuteRequestDto(
      request: const RequestDto(
        id: 'get-users',
        name: 'Get Users',
        method: 'POST',
        url: '{{BASE_URL}}/users',
        params: [
          KeyValueDto(key: 'expand', value: 'profile'),
          KeyValueDto(key: 'debug', value: '1', enabled: false),
        ],
        headers: [
          KeyValueDto(key: 'Content-Type', value: 'application/json'),
          KeyValueDto(key: 'X-Unused', value: 'skip', enabled: false),
        ],
        body: RequestBodyDto(type: 'raw', mode: 'json', raw: '{"name":"Mars"}'),
        options: ExecutionOptionsDto(
          timeout: '2s',
          followRedirects: true,
          insecureSkipVerify: true,
        ),
      ),
      environment: 'local',
    );

    final encoded = jsonDecode(jsonEncode(payload.toJson())) as JsonMap;
    expect(encoded, {
      'request': {
        'id': 'get-users',
        'name': 'Get Users',
        'method': 'POST',
        'url': '{{BASE_URL}}/users',
        'params': [
          {'key': 'expand', 'value': 'profile'},
        ],
        'headers': [
          {'key': 'Content-Type', 'value': 'application/json'},
        ],
        'body': {'type': 'raw', 'mode': 'json', 'raw': '{"name":"Mars"}'},
        'options': {
          'timeout': '2s',
          'follow_redirects': true,
          'insecure_skip_verify': true,
        },
      },
      'environment': 'local',
    });

    final decoded = ExecuteRequestDto.fromJson(encoded);
    expect(decoded.environment, 'local');
    expect(decoded.request?.method, 'POST');
    expect(decoded.request?.params, const [
      KeyValueDto(key: 'expand', value: 'profile'),
    ]);
    expect(decoded.request?.body.mode, 'json');
    expect(decoded.request?.options.insecureSkipVerify, isTrue);
  });

  test('response envelope parses response and decimal timing DTO fields', () {
    final response = ApiResponseDto<ResponseDto>.fromJson({
      'success': true,
      'data': {
        'status': 201,
        'status_text': 'Created',
        'headers': {
          'Content-Type': ['application/json'],
          'Set-Cookie': ['a=1', 'b=2'],
        },
        'body': '{"id":1}',
        'body_size_bytes': 8,
        'timing_metrics': {
          'total_ms': 10.5,
          'dns_lookup_ms': 1,
          'tcp_connection_ms': 2.25,
          'tls_handshake_ms': 3,
          'ttfb_ms': 7.5,
          'server_processing_ms': 0,
          'content_transfer_ms': 3.5,
        },
      },
    }, ResponseDto.fromJson);

    expect(response.success, isTrue);
    expect(response.data?.status, 201);
    expect(response.data?.headers['Content-Type'], ['application/json']);
    expect(response.data?.headers['Set-Cookie'], ['a=1', 'b=2']);
    expect(response.data?.timingMetrics.totalMs, 10.5);
    expect(response.data?.timingMetrics.dnsLookupMs, 1.0);
    expect(response.data?.timingMetrics.tcpConnectionMs, 2.25);
    expect(response.data?.timingMetrics.tlsHandshakeMs, 3.0);
    expect(response.data?.timingMetrics.ttfbMs, 7.5);
    expect(response.data?.timingMetrics.serverProcessingMs, 0.0);
    expect(response.data?.timingMetrics.contentTransferMs, 3.5);
    expect(response.error, isNull);
  });

  test('timing metrics accepts shorthand PRD keys and serializes Go keys', () {
    final metrics = TimingMetricsDto.fromJson({
      'dns_ms': 1.2,
      'tcp_ms': 2.3,
      'tls_ms': 3.4,
      'ttfb_ms': 4.5,
      'total_ms': 5.6,
    });

    expect(metrics.dnsLookupMs, 1.2);
    expect(metrics.tcpConnectionMs, 2.3);
    expect(metrics.tlsHandshakeMs, 3.4);
    expect(metrics.toJson(), {
      'total_ms': 5.6,
      'dns_lookup_ms': 1.2,
      'tcp_connection_ms': 2.3,
      'tls_handshake_ms': 3.4,
      'ttfb_ms': 4.5,
      'server_processing_ms': 0.0,
      'content_transfer_ms': 0.0,
    });
  });

  test('workspace DTO parses recursive request tree and environment variables', () {
    final workspace = WorkspaceDto.fromJson({
      'collections': [
        {
          'name': 'Sample API',
          'description': 'Example collection',
          'schema_version': '1',
          'request_tree': [
            {
              'type': 'folder',
              'name': 'users',
              'path': 'requests/users',
              'children': [
                {
                  'type': 'request',
                  'name': 'Get User',
                  'path': 'requests/users/get-user.yaml',
                  'request_id': 'get-user',
                  'method': 'GET',
                },
              ],
            },
          ],
          'environments': [
            {
              'name': 'local',
              'schema_version': '1',
              'variables': {'BASE_URL': 'http://127.0.0.1:8080'},
            },
            {'name': 'staging', 'schema_version': '1'},
          ],
        },
      ],
    });

    final collection = workspace.collections.single;
    final folder = collection.requestTree.single;
    final requestNode = folder.children.single;

    expect(collection.name, 'Sample API');
    expect(folder.isFolder, isTrue);
    expect(requestNode.isRequest, isTrue);
    expect(requestNode.requestId, 'get-user');
    expect(collection.environments.first.name, 'local');
    expect(collection.environments.first.variables, {
      'BASE_URL': 'http://127.0.0.1:8080',
    });
    expect(collection.environments.last.variables, isEmpty);
  });

  test('copyWith updates draft request and environment immutably', () {
    const draft = RequestDto(method: 'GET', url: 'https://example.test');
    final updated = draft.copyWith(
      method: 'PATCH',
      body: const RequestBodyDto(mode: 'json', raw: '{"active":true}'),
      options: const ExecutionOptionsDto(timeout: '5s', followRedirects: true),
    );

    expect(draft.method, 'GET');
    expect(updated.method, 'PATCH');
    expect(updated.body.raw, '{"active":true}');
    expect(updated.options.timeout, '5s');

    const env = EnvironmentDto(name: 'local', variables: {'A': '1'});
    final nextEnv = env.copyWith(variables: {'A': '2', 'B': '3'});
    expect(env.variables, {'A': '1'});
    expect(nextEnv.variables, {'A': '2', 'B': '3'});
  });
}
