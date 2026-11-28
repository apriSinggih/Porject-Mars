import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/shared/models/api_models.dart';

void main() {
  test('execute payload uses the Go JSON field names', () {
    final payload = ExecuteRequestDto(
      request: const RequestDto(
        method: 'GET',
        url: '{{BASE_URL}}/users',
        params: [KeyValueDto(key: 'expand', value: 'profile')],
        options: ExecutionOptionsDto(timeout: '2s', followRedirects: true),
      ),
      environment: 'local',
    );

    expect(jsonDecode(jsonEncode(payload.toJson())), {
      'request': {
        'method': 'GET',
        'url': '{{BASE_URL}}/users',
        'params': [
          {'key': 'expand', 'value': 'profile'},
        ],
        'body': {},
        'options': {'timeout': '2s', 'follow_redirects': true},
      },
      'environment': 'local',
    });
  });

  test('response envelope parses response and timing DTO fields', () {
    final response = ApiResponseDto<ResponseDto>.fromJson({
      'success': true,
      'data': {
        'status': 201,
        'status_text': 'Created',
        'headers': {
          'Content-Type': ['application/json'],
        },
        'body': '{"id":1}',
        'body_size_bytes': 8,
        'timing_metrics': {
          'total_ms': 10.5,
          'dns_lookup_ms': 1,
          'tcp_connection_ms': 2,
          'tls_handshake_ms': 3,
          'ttfb_ms': 7,
          'server_processing_ms': 0,
          'content_transfer_ms': 3.5,
        },
      },
    }, ResponseDto.fromJson);

    expect(response.success, isTrue);
    expect(response.data?.status, 201);
    expect(response.data?.headers['Content-Type'], ['application/json']);
    expect(response.data?.timingMetrics.totalMs, 10.5);
    expect(response.error, isNull);
  });

  test('workspace DTO parses recursive request tree and environment list', () {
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
            {'name': 'local', 'schema_version': '1'},
          ],
        },
      ],
    });

    final collection = workspace.collections.single;
    expect(collection.name, 'Sample API');
    expect(collection.requestTree.single.children.single.requestId, 'get-user');
    expect(collection.environments.single.name, 'local');
  });
}
