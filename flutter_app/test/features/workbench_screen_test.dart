import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_client.dart';
import 'package:mars_flutter_app/features/workspace/workbench_screen.dart';
import 'package:mars_flutter_app/shared/models/api_models.dart';

class _FakeEngineClient extends EngineClient {
  _FakeEngineClient() : super(port: 8080, sessionToken: 'widget-token');

  ExecuteRequestDto? lastExecutePayload;
  Completer<void>? pendingExecute;
  EngineClientException? executeError;

  final WorkspaceDto _workspace = const WorkspaceDto(
    collections: [
      CollectionDto(
        name: 'Sample API Collection',
        description: 'Local sample endpoints',
        schemaVersion: '1',
        environments: [
          EnvironmentDto(name: 'local', schemaVersion: '1'),
          EnvironmentDto(name: 'staging', schemaVersion: '1'),
        ],
        requestTree: [
          WorkspaceNodeDto(
            type: 'folder',
            name: 'auth',
            path: 'requests/auth',
            children: [
              WorkspaceNodeDto(
                type: 'request',
                name: 'Login',
                path: 'requests/auth/login.yaml',
                requestId: 'login',
                method: 'POST',
                request: RequestDto(
                  id: 'login',
                  name: 'Login',
                  method: 'POST',
                  url: '{{BASE_URL}}/api/v1/auth/login',
                  headers: [
                    KeyValueDto(
                      key: 'Content-Type',
                      value: 'application/json',
                    ),
                  ],
                  body: RequestBodyDto(
                    type: 'json',
                    mode: 'raw',
                    raw: '{"username":"{{USERNAME}}"}',
                  ),
                  options: ExecutionOptionsDto(timeout: '2s'),
                ),
              ),
            ],
          ),
          WorkspaceNodeDto(
            type: 'folder',
            name: 'users',
            path: 'requests/users',
            children: [
              WorkspaceNodeDto(
                type: 'request',
                name: 'Get User',
                path: 'requests/users/get-user.yaml',
                requestId: 'get-user',
                method: 'GET',
                request: RequestDto(
                  id: 'get-user',
                  name: 'Get User',
                  method: 'GET',
                  url: '{{BASE_URL}}/api/v1/users/1',
                  params: [KeyValueDto(key: 'include', value: 'profile')],
                  headers: [KeyValueDto(key: 'X-Request', value: 'get-user')],
                  options: ExecutionOptionsDto(timeout: '1s'),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  @override
  Future<ApiResponseDto<WorkspaceDto>> workspace({Duration? timeout}) async {
    return ApiResponseDto(success: true, data: _workspace);
  }

  @override
  Future<ApiResponseDto<WorkspaceDto>> reloadWorkspace({
    Duration? timeout,
  }) async {
    return ApiResponseDto(success: true, data: _workspace);
  }

  @override
  Future<ApiResponseDto<ResponseDto>> execute(
    ExecuteRequestDto payload, {
    Duration? timeout,
  }) async {
    lastExecutePayload = payload;
    if (pendingExecute != null) {
      await pendingExecute!.future;
    }
    if (executeError != null) {
      throw executeError!;
    }
    return const ApiResponseDto(
      success: true,
      data: ResponseDto(
        status: 200,
        statusText: 'OK',
        headers: {
          'Content-Type': ['application/json'],
          'X-Engine': ['mars-go'],
        },
        body: '{"id":1,"name":"Mars"}',
        bodySizeBytes: 23,
        timingMetrics: TimingMetricsDto(
          totalMs: 14.5,
          dnsLookupMs: 1.2,
          tcpConnectionMs: 2.5,
          tlsHandshakeMs: 3.1,
          ttfbMs: 10.0,
          serverProcessingMs: 2.0,
          contentTransferMs: 4.5,
        ),
      ),
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeEngineClient client;

  setUp(() {
    client = _FakeEngineClient();
  });

  tearDown(() {
    if (client.pendingExecute != null && !client.pendingExecute!.isCompleted) {
      client.pendingExecute!.complete();
    }
    client.close(force: true);
  });

  Future<void> pumpWorkbench(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: WorkbenchScreen(client: client),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'loads workspace tree, populates request builder, and executes request',
    (tester) async {
      await pumpWorkbench(tester);

      expect(find.text('Sample API Collection'), findsOneWidget);
      expect(find.text('local'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Get User'), findsOneWidget);

      await tester.tap(find.text('Get User'));
      await tester.pumpAndSettle();

      final urlField = tester.widget<TextField>(
        find.byKey(const Key('url-input')),
      );
      expect(urlField.controller?.text, '{{BASE_URL}}/api/v1/users/1');
      expect(find.text('{{BASE_URL}}'), findsOneWidget);
      expect(find.text('Params (1)'), findsOneWidget);
      expect(find.text('Headers (1)'), findsOneWidget);

      client.pendingExecute = Completer<void>();
      await tester.tap(find.byKey(const Key('send-button')));
      await tester.pump();

      expect(
        find.byKey(const Key('response-loading-indicator')),
        findsOneWidget,
      );

      client.pendingExecute!.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('response-status-badge')), findsOneWidget);
      expect(find.text('200 OK'), findsOneWidget);
      expect(find.byKey(const Key('timing-breakdown-bar')), findsOneWidget);
      expect(find.text('1.2 ms'), findsOneWidget);
      expect(find.text('2.5 ms'), findsOneWidget);
      expect(find.text('3.1 ms'), findsOneWidget);
      expect(find.text('10.0 ms'), findsOneWidget);
      expect(find.text('14.5 ms'), findsWidgets);

      final bodyText = tester.widget<SelectableText>(
        find.byKey(const Key('response-body-text')),
      );
      expect(bodyText.data, contains('{\n  "id": 1,\n  "name": "Mars"\n}'));

      await tester.tap(find.text('Response Headers (2)'));
      await tester.pumpAndSettle();
      expect(find.text('X-Engine'), findsOneWidget);
      expect(find.text('mars-go'), findsOneWidget);

      expect(client.lastExecutePayload?.environment, 'local');
      expect(client.lastExecutePayload?.request?.method, 'GET');
    },
  );

  testWidgets('supports editing method, body modes, options, and error view', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Body (json)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('body-mode-selector')), findsOneWidget);
    expect(find.byKey(const Key('format-json-button')), findsOneWidget);

    await tester.tap(find.text('text'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('body-raw-input')),
      'plain payload',
    );

    await tester.tap(find.text('Options'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('options-timeout-input')),
      '5s',
    );
    await tester.tap(find.byKey(const Key('options-follow-redirects-switch')));
    await tester.tap(find.byKey(const Key('options-skip-tls-switch')));
    await tester.pumpAndSettle();

    client.executeError = const EngineClientException(
      type: EngineErrorType.serverError,
      statusCode: HttpStatus.badGateway,
      errorCode: 'execution_failed',
      message: 'dial tcp 127.0.0.1:9999: connection refused',
    );
    await tester.tap(find.byKey(const Key('send-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('response-error-card')), findsOneWidget);
    expect(
      find.text('dial tcp 127.0.0.1:9999: connection refused'),
      findsOneWidget,
    );
    expect(client.lastExecutePayload?.request?.body.type, 'text');
    expect(client.lastExecutePayload?.request?.body.raw, 'plain payload');
    expect(client.lastExecutePayload?.request?.options.timeout, '5s');
    expect(client.lastExecutePayload?.request?.options.followRedirects, isTrue);
    expect(
      client.lastExecutePayload?.request?.options.insecureSkipVerify,
      isTrue,
    );
  });
}
