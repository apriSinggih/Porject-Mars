import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_client.dart';
import 'package:mars_flutter_app/shared/models/api_models.dart';

void main() {
  late HttpServer server;
  late EngineClient client;
  String? authorization;
  String? healthAuthorization;
  JsonMap? executePayload;
  Future<void> Function(HttpRequest request)? customHandler;

  setUp(() async {
    authorization = null;
    healthAuthorization = null;
    executePayload = null;
    customHandler = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (customHandler != null) {
        await customHandler!(request);
        return;
      }

      final response = request.response;
      response.headers.contentType = ContentType.json;
      switch (request.uri.path) {
        case '/health':
          healthAuthorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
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
                    'description': 'Local collection',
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
              },
            }),
          );
          break;
        case '/api/workspace/reload':
          authorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          response.write(
            jsonEncode({
              'success': true,
              'data': {
                'collections': [
                  {
                    'name': 'Reloaded API',
                    'request_tree': [],
                    'environments': [
                      {'name': 'staging', 'schema_version': '1'},
                    ],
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
                'headers': {
                  'Content-Type': ['application/json'],
                },
                'body': '{"ok":true}',
                'body_size_bytes': 11,
                'timing_metrics': {
                  'total_ms': 4.5,
                  'dns_lookup_ms': 0.5,
                  'tcp_connection_ms': 1.0,
                  'tls_handshake_ms': 0.0,
                  'ttfb_ms': 3.0,
                  'server_processing_ms': 1.5,
                  'content_transfer_ms': 1.5,
                },
              },
            }),
          );
          break;
        default:
          response.statusCode = HttpStatus.notFound;
          response.write(
            jsonEncode({
              'success': false,
              'error': {'code': 'not_found', 'message': 'route not found'},
            }),
          );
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
    expect(healthAuthorization, isNull);

    final workspace = await client.workspace();
    final collection = workspace.data!.collections.single;
    expect(collection.name, 'Sample API');
    expect(collection.requestTree.single.children.single.requestId, 'get-user');
    expect(collection.environments.single.name, 'local');
    expect(authorization, 'Bearer test-token');
  });

  test('reloadWorkspace posts with bearer token and parses workspace', () async {
    final reloaded = await client.reloadWorkspace();
    expect(reloaded.data?.collections.single.name, 'Reloaded API');
    expect(reloaded.data?.collections.single.environments.single.name, 'staging');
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
    expect(result.data?.headers['Content-Type'], ['application/json']);
    expect(result.data?.timingMetrics.totalMs, 4.5);
    expect(authorization, 'Bearer test-token');
    expect(executePayload?['environment'], 'local');
    expect(executePayload?['request']['method'], 'GET');
  });

  test('rejects /api/* requests when session token is empty', () async {
    final unauthenticated = EngineClient(port: server.port, sessionToken: '  ');
    addTearDown(() => unauthenticated.close(force: true));

    await expectLater(
      unauthenticated.workspace(),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.unauthorized)
            .having((e) => e.statusCode, 'statusCode', HttpStatus.unauthorized)
            .having((e) => e.errorCode, 'errorCode', 'missing_token'),
      ),
    );
  });

  test('maps 401 unauthorized response to EngineClientException', () async {
    customHandler = (request) async {
      request.response.statusCode = HttpStatus.unauthorized;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'success': false,
          'error': {
            'code': 'unauthorized',
            'message': 'missing or invalid bearer token',
          },
        }),
      );
      await request.response.close();
    };

    await expectLater(
      client.workspace(),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.unauthorized)
            .having((e) => e.statusCode, 'statusCode', HttpStatus.unauthorized)
            .having((e) => e.errorCode, 'errorCode', 'unauthorized')
            .having((e) => e.message, 'message', 'missing or invalid bearer token'),
      ),
    );
  });

  test('maps 4xx JSON error response to clientError', () async {
    customHandler = (request) async {
      request.response.statusCode = HttpStatus.badRequest;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'success': false,
          'error': {
            'code': 'environment_not_found',
            'message': 'environment "prod" was not found',
          },
        }),
      );
      await request.response.close();
    };

    await expectLater(
      client.execute(
        const ExecuteRequestDto(requestId: 'get-user', environment: 'prod'),
      ),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.clientError)
            .having((e) => e.statusCode, 'statusCode', HttpStatus.badRequest)
            .having((e) => e.errorCode, 'errorCode', 'environment_not_found')
            .having(
              (e) => e.message,
              'message',
              'environment "prod" was not found',
            ),
      ),
    );
  });

  test('maps 5xx JSON error response to serverError', () async {
    customHandler = (request) async {
      request.response.statusCode = HttpStatus.badGateway;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'success': false,
          'error': {
            'code': 'execution_failed',
            'message': 'dial tcp 127.0.0.1:9999: connect: connection refused',
          },
        }),
      );
      await request.response.close();
    };

    await expectLater(
      client.execute(
        const ExecuteRequestDto(
          request: RequestDto(method: 'GET', url: 'http://127.0.0.1:9999'),
        ),
      ),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.serverError)
            .having((e) => e.statusCode, 'statusCode', HttpStatus.badGateway)
            .having((e) => e.errorCode, 'errorCode', 'execution_failed'),
      ),
    );
  });

  test('handles plain-text 500 error without raw FormatException', () async {
    customHandler = (request) async {
      request.response.statusCode = HttpStatus.internalServerError;
      request.response.headers.contentType = ContentType.text;
      request.response.write('internal error');
      await request.response.close();
    };

    await expectLater(
      client.workspace(),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.serverError)
            .having(
              (e) => e.statusCode,
              'statusCode',
              HttpStatus.internalServerError,
            )
            .having((e) => e.message, 'message', contains('internal error')),
      ),
    );
  });

  test('maps invalid JSON on 200 OK to invalidResponse', () async {
    customHandler = (request) async {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.json;
      request.response.write('not-json');
      await request.response.close();
    };

    await expectLater(
      client.workspace(),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.invalidResponse),
      ),
    );
  });

  test('maps unreachable local engine to transient network error', () async {
    final closedPort = server.port;
    await server.close(force: true);

    await expectLater(
      client.workspace(),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.network)
            .having((e) => e.isTransient, 'isTransient', isTrue)
            .having(
              (e) => e.message,
              'message',
              contains('127.0.0.1:$closedPort'),
            ),
      ),
    );
  });

  test('maps slow response to transient timeout error', () async {
    final completer = Completer<void>();
    addTearDown(() {
      if (!completer.isCompleted) completer.complete();
    });
    customHandler = (request) async {
      await completer.future;
      await request.response.close();
    };

    await expectLater(
      client.workspace(timeout: const Duration(milliseconds: 50)),
      throwsA(
        isA<EngineClientException>()
            .having((e) => e.type, 'type', EngineErrorType.timeout)
            .having((e) => e.isTransient, 'isTransient', isTrue),
      ),
    );
  });

  test('saveRequest and saveEnvironment send bearer token and parse responses', () async {
    JsonMap? receivedBody;
    String? receivedMethod;
    String? receivedAuth;

    customHandler = (request) async {
      receivedMethod = request.method;
      receivedAuth = request.headers.value(HttpHeaders.authorizationHeader);
      final bodyText = await utf8.decoder.bind(request).join();
      receivedBody = bodyText.isEmpty ? null : jsonDecode(bodyText) as JsonMap;
      request.response.headers.contentType = ContentType.json;

      if (request.uri.path == '/api/requests') {
        request.response.write(
          jsonEncode({
            'success': true,
            'data': {
              'path': 'requests/users/get-user.yaml',
              'workspace': {'collections': []},
            },
          }),
        );
      } else if (request.uri.path == '/api/environments/local') {
        request.response.write(
          jsonEncode({
            'success': true,
            'data': {
              'name': 'local',
              'schema_version': '1',
              'variables': {'BASE_URL': 'http://127.0.0.1:8080'},
            },
          }),
        );
      } else if (request.uri.path == '/api/environments') {
        request.response.write(
          jsonEncode({
            'success': true,
            'data': {
              'path': 'environments/local.yaml',
              'environment': {
                'name': 'local',
                'schema_version': '1',
                'variables': {'BASE_URL': 'http://127.0.0.1:9090'},
              },
              'workspace': {'collections': []},
            },
          }),
        );
      }
      await request.response.close();
    };

    final savedReq = await client.saveRequest(
      const SaveRequestPayloadDto(
        path: 'requests/users/get-user.yaml',
        request: RequestDto(method: 'GET', url: '{{BASE_URL}}/users/1'),
      ),
    );
    expect(receivedMethod, 'PUT');
    expect(receivedAuth, 'Bearer test-token');
    expect(receivedBody?['path'], 'requests/users/get-user.yaml');
    expect(savedReq.data?.path, 'requests/users/get-user.yaml');

    final loadedEnv = await client.environment('local');
    expect(receivedMethod, 'GET');
    expect(loadedEnv.data?.variables['BASE_URL'], 'http://127.0.0.1:8080');

    final savedEnv = await client.saveEnvironment(
      const SaveEnvironmentPayloadDto(
        name: 'local',
        variables: {'BASE_URL': 'http://127.0.0.1:9090'},
      ),
    );
    expect(receivedMethod, 'PUT');
    expect(receivedAuth, 'Bearer test-token');
    expect(savedEnv.data?.path, 'environments/local.yaml');
    expect(
      savedEnv.data?.environment.variables['BASE_URL'],
      'http://127.0.0.1:9090',
    );
  });

  test(
    'saveCollection, deleteCollection, and deleteRequest send bearer token and decode workspace',
    () async {
      String? lastMethod;
      String? lastPath;
      String? lastQueryPath;
      String? lastAuth;
      JsonMap? lastBody;

      customHandler = (request) async {
        lastMethod = request.method;
        lastPath = request.uri.path;
        lastQueryPath = request.uri.queryParameters['path'];
        lastAuth = request.headers.value(HttpHeaders.authorizationHeader);
        final bodyText = await utf8.decoder.bind(request).join();
        lastBody = bodyText.trim().isEmpty
            ? null
            : jsonDecode(bodyText) as JsonMap;

        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/api/collection' && request.method == 'PUT') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'workspace': {
                  'collections': [
                    {
                      'name': 'Renamed Collection',
                      'description': 'Updated desc',
                      'request_tree': [],
                      'environments': [],
                    },
                  ],
                },
              },
            }),
          );
        } else if (request.uri.path == '/api/collection' &&
            request.method == 'DELETE') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'workspace': {'collections': []},
              },
            }),
          );
        } else if (request.uri.path == '/api/requests' &&
            request.method == 'DELETE') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'path': lastQueryPath,
                'workspace': {'collections': []},
              },
            }),
          );
        }
        await request.response.close();
      };

      final savedCol = await client.saveCollection(
        const SaveCollectionPayloadDto(
          name: 'Renamed Collection',
          description: 'Updated desc',
        ),
      );
      expect(lastMethod, 'PUT');
      expect(lastPath, '/api/collection');
      expect(lastAuth, 'Bearer test-token');
      expect(lastBody?['name'], 'Renamed Collection');
      expect(
        savedCol.data?.workspace.collections.single.name,
        'Renamed Collection',
      );

      final deletedReq = await client.deleteRequest(
        'requests/users/get-user.yaml',
      );
      expect(lastMethod, 'DELETE');
      expect(lastPath, '/api/requests');
      expect(lastQueryPath, 'requests/users/get-user.yaml');
      expect(lastAuth, 'Bearer test-token');
      expect(deletedReq.data?.path, 'requests/users/get-user.yaml');

      final deletedCol = await client.deleteCollection();
      expect(lastMethod, 'DELETE');
      expect(lastPath, '/api/collection');
      expect(lastAuth, 'Bearer test-token');
      expect(deletedCol.data?.workspace.collections, isEmpty);
    },
  );

  test(
    'createCollection, deleteCollection(id), createFolder, renameFolder, and deleteFolder work with bearer auth',
    () async {
      String? lastMethod;
      String? lastPath;
      String? lastQueryId;
      String? lastQueryPath;
      String? lastAuth;
      JsonMap? lastBody;

      customHandler = (request) async {
        lastMethod = request.method;
        lastPath = request.uri.path;
        lastQueryId = request.uri.queryParameters['id'];
        lastQueryPath = request.uri.queryParameters['path'];
        lastAuth = request.headers.value(HttpHeaders.authorizationHeader);
        final bodyText = await utf8.decoder.bind(request).join();
        lastBody = bodyText.trim().isEmpty
            ? null
            : jsonDecode(bodyText) as JsonMap;

        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/api/collections' &&
            request.method == 'POST') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'collection_id': 'billing-api',
                'workspace': {'collections': []},
              },
            }),
          );
        } else if (request.uri.path == '/api/folders' &&
            request.method == 'POST') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'path': 'collections/billing-api/requests/invoices',
                'workspace': {'collections': []},
              },
            }),
          );
        } else if (request.uri.path == '/api/folders' &&
            request.method == 'PUT') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'old_path': 'collections/billing-api/requests/invoices',
                'path': 'collections/billing-api/requests/charges',
                'workspace': {'collections': []},
              },
            }),
          );
        } else if (request.uri.path == '/api/folders' &&
            request.method == 'DELETE') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'path': lastQueryPath,
                'workspace': {'collections': []},
              },
            }),
          );
        } else if (request.uri.path == '/api/collection' &&
            request.method == 'DELETE') {
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'workspace': {'collections': []},
              },
            }),
          );
        }
        await request.response.close();
      };

      final createdCol = await client.createCollection(
        const SaveCollectionPayloadDto(name: 'Billing API'),
      );
      expect(lastMethod, 'POST');
      expect(lastPath, '/api/collections');
      expect(lastAuth, 'Bearer test-token');
      expect(createdCol.data?.collectionId, 'billing-api');

      final createdFolder = await client.createFolder(
        const CreateFolderPayloadDto(
          collectionId: 'billing-api',
          name: 'invoices',
        ),
      );
      expect(lastMethod, 'POST');
      expect(lastPath, '/api/folders');
      expect(lastBody?['collection_id'], 'billing-api');
      expect(
        createdFolder.data?.path,
        'collections/billing-api/requests/invoices',
      );

      final renamedFolder = await client.renameFolder(
        const RenameFolderPayloadDto(
          path: 'collections/billing-api/requests/invoices',
          newName: 'charges',
        ),
      );
      expect(lastMethod, 'PUT');
      expect(lastPath, '/api/folders');
      expect(
        renamedFolder.data?.path,
        'collections/billing-api/requests/charges',
      );

      final deletedFolder = await client.deleteFolder(
        'collections/billing-api/requests/charges',
      );
      expect(lastMethod, 'DELETE');
      expect(lastPath, '/api/folders');
      expect(lastQueryPath, 'collections/billing-api/requests/charges');
      expect(
        deletedFolder.data?.path,
        'collections/billing-api/requests/charges',
      );

      await client.deleteCollection(id: 'billing-api');
      expect(lastMethod, 'DELETE');
      expect(lastPath, '/api/collection');
      expect(lastQueryId, 'billing-api');
    },
  );
}
