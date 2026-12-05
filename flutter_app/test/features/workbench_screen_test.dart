import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_client.dart';
import 'package:mars_flutter_app/features/workspace/workbench_screen.dart';
import 'package:mars_flutter_app/shared/models/api_models.dart';
import 'package:mars_flutter_app/shared/theme/app_theme.dart';
import 'package:mars_flutter_app/shared/widgets/mars_logo.dart';

class _FakeEngineClient extends EngineClient {
  _FakeEngineClient() : super(port: 8080, sessionToken: 'widget-token');

  ExecuteRequestDto? lastExecutePayload;
  SaveRequestPayloadDto? lastSaveRequestPayload;
  SaveEnvironmentPayloadDto? lastSaveEnvironmentPayload;
  Completer<void>? pendingExecute;
  EngineClientException? executeError;

  final Map<String, Map<String, String>> _envVars = {
    'local': {'BASE_URL': 'http://127.0.0.1:8080'},
    'staging': {'BASE_URL': 'https://staging.example.test'},
  };

  WorkspaceDto _workspace = const WorkspaceDto(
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

  int reloadCalls = 0;
  WorkspaceDto? reloadedWorkspace;

  @override
  Future<ApiResponseDto<WorkspaceDto>> reloadWorkspace({
    Duration? timeout,
  }) async {
    reloadCalls++;
    if (reloadedWorkspace != null) {
      _workspace = reloadedWorkspace!;
    }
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
        finalUrl: 'http://127.0.0.1:8080/api/v1/users/1?include=profile',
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
  Future<ApiResponseDto<SaveRequestResponseDto>> saveRequest(
    SaveRequestPayloadDto payload, {
    Duration? timeout,
  }) async {
    lastSaveRequestPayload = payload;
    final colId = payload.collectionId ?? '';
    final slug = (payload.request.name ?? payload.request.id ?? 'request')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    final basePrefix = colId.isEmpty
        ? 'requests'
        : 'collections/$colId/requests';
    final savedPath = payload.path ??
        (payload.folderPath != null && payload.folderPath!.isNotEmpty
            ? '${payload.folderPath}/$slug.yaml'
            : '$basePrefix/$slug.yaml');

    final newNode = WorkspaceNodeDto(
      type: 'request',
      name: payload.request.name ?? 'Get User',
      path: savedPath,
      requestId: payload.request.id ?? slug,
      method: payload.request.method,
      request: payload.request,
    );

    bool updatedExisting = false;
    List<WorkspaceNodeDto> upsertNode(List<WorkspaceNodeDto> nodes) {
      final result = <WorkspaceNodeDto>[];
      for (final node in nodes) {
        if (node.isRequest && node.path == savedPath) {
          updatedExisting = true;
          result.add(newNode);
        } else if (node.isFolder) {
          var nextChildren = upsertNode(node.children);
          if (!updatedExisting &&
              payload.folderPath != null &&
              node.path == payload.folderPath) {
            updatedExisting = true;
            nextChildren = [...nextChildren, newNode];
          }
          result.add(
            WorkspaceNodeDto(
              type: node.type,
              name: node.name,
              path: node.path,
              children: nextChildren,
            ),
          );
        } else {
          result.add(node);
        }
      }
      return result;
    }

    _workspace = WorkspaceDto(
      collections: [
        for (final col in _workspace.collections)
          if (col.id == colId ||
              (payload.path != null &&
                  (col.id.isEmpty
                      ? payload.path!.startsWith('requests/')
                      : payload.path!.startsWith('collections/${col.id}/'))))
            () {
              var nextTree = upsertNode(col.requestTree);
              if (!updatedExisting &&
                  (payload.folderPath == null || payload.folderPath!.isEmpty)) {
                nextTree = [...nextTree, newNode];
              }
              return CollectionDto(
                id: col.id,
                name: col.name,
                description: col.description,
                schemaVersion: col.schemaVersion,
                environments: col.environments,
                requestTree: nextTree,
              );
            }()
          else
            col,
      ],
    );

    return ApiResponseDto(
      success: true,
      data: SaveRequestResponseDto(path: savedPath, workspace: _workspace),
    );
  }

  @override
  Future<ApiResponseDto<EnvironmentDto>> environment(
    String name, {
    Duration? timeout,
  }) async {
    return ApiResponseDto(
      success: true,
      data: EnvironmentDto(
        name: name,
        schemaVersion: '1',
        variables: Map<String, String>.from(_envVars[name] ?? const {}),
      ),
    );
  }

  @override
  Future<ApiResponseDto<SaveEnvironmentResponseDto>> saveEnvironment(
    SaveEnvironmentPayloadDto payload, {
    Duration? timeout,
  }) async {
    lastSaveEnvironmentPayload = payload;
    _envVars[payload.name] = Map<String, String>.from(payload.variables);
    return ApiResponseDto(
      success: true,
      data: SaveEnvironmentResponseDto(
        path: 'environments/${payload.name}.yaml',
        environment: EnvironmentDto(
          name: payload.name,
          schemaVersion: payload.schemaVersion,
          variables: payload.variables,
        ),
        workspace: _workspace,
      ),
    );
  }

  @override
  Future<ApiResponseDto<CreateCollectionResponseDto>> createCollection(
    SaveCollectionPayloadDto payload, {
    Duration? timeout,
  }) async {
    final hasRoot = _workspace.collections.any((c) => c.id.isEmpty);
    final colId = hasRoot
        ? payload.name
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
              .replaceAll(RegExp(r'^-|-$'), '')
        : '';
    final envs = _workspace.collections.isNotEmpty
        ? _workspace.collections.first.environments
        : const [EnvironmentDto(name: 'local', schemaVersion: '1')];
    _workspace = WorkspaceDto(
      collections: [
        ..._workspace.collections,
        CollectionDto(
          id: colId,
          name: payload.name,
          description: payload.description,
          schemaVersion: payload.schemaVersion,
          environments: envs,
          requestTree: const [],
        ),
      ],
    );
    return ApiResponseDto(
      success: true,
      data: CreateCollectionResponseDto(
        collectionId: colId,
        workspace: _workspace,
      ),
    );
  }

  @override
  Future<ApiResponseDto<SaveCollectionResponseDto>> saveCollection(
    SaveCollectionPayloadDto payload, {
    Duration? timeout,
  }) async {
    if (_workspace.collections.isEmpty) {
      _workspace = WorkspaceDto(
        collections: [
          CollectionDto(
            id: payload.id,
            name: payload.name,
            description: payload.description,
            schemaVersion: payload.schemaVersion,
            environments: const [EnvironmentDto(name: 'local', schemaVersion: '1')],
            requestTree: const [],
          ),
        ],
      );
    } else {
      _workspace = WorkspaceDto(
        collections: [
          for (final col in _workspace.collections)
            if (col.id == payload.id)
              CollectionDto(
                id: col.id,
                name: payload.name,
                description: payload.description,
                schemaVersion: payload.schemaVersion,
                environments: col.environments,
                requestTree: col.requestTree,
              )
            else
              col,
        ],
      );
    }
    return ApiResponseDto(
      success: true,
      data: SaveCollectionResponseDto(workspace: _workspace),
    );
  }

  @override
  Future<ApiResponseDto<DeleteCollectionResponseDto>> deleteCollection({
    String? id,
    Duration? timeout,
  }) async {
    final targetId = id ?? '';
    _workspace = WorkspaceDto(
      collections: [
        for (final col in _workspace.collections)
          if (col.id != targetId) col,
      ],
    );
    return ApiResponseDto(
      success: true,
      data: DeleteCollectionResponseDto(workspace: _workspace),
    );
  }

  @override
  Future<ApiResponseDto<CreateFolderResponseDto>> createFolder(
    CreateFolderPayloadDto payload, {
    Duration? timeout,
  }) async {
    final folderPath =
        payload.parentPath != null && payload.parentPath!.isNotEmpty
        ? '${payload.parentPath}/${payload.name}'
        : (payload.collectionId.isEmpty
              ? 'requests/${payload.name}'
              : 'collections/${payload.collectionId}/requests/${payload.name}');
    final newFolder = WorkspaceNodeDto(
      type: 'folder',
      name: payload.name,
      path: folderPath,
    );

    List<WorkspaceNodeDto> addToTree(List<WorkspaceNodeDto> nodes) {
      if (payload.parentPath == null || payload.parentPath!.isEmpty) {
        return [...nodes, newFolder];
      }
      return [
        for (final node in nodes)
          if (node.isFolder && node.path == payload.parentPath)
            WorkspaceNodeDto(
              type: node.type,
              name: node.name,
              path: node.path,
              children: [...node.children, newFolder],
            )
          else if (node.isFolder)
            WorkspaceNodeDto(
              type: node.type,
              name: node.name,
              path: node.path,
              children: addToTree(node.children),
            )
          else
            node,
      ];
    }

    _workspace = WorkspaceDto(
      collections: [
        for (final col in _workspace.collections)
          if (col.id == payload.collectionId)
            CollectionDto(
              id: col.id,
              name: col.name,
              description: col.description,
              schemaVersion: col.schemaVersion,
              environments: col.environments,
              requestTree: addToTree(col.requestTree),
            )
          else
            col,
      ],
    );
    return ApiResponseDto(
      success: true,
      data: CreateFolderResponseDto(path: folderPath, workspace: _workspace),
    );
  }

  @override
  Future<ApiResponseDto<RenameFolderResponseDto>> renameFolder(
    RenameFolderPayloadDto payload, {
    Duration? timeout,
  }) async {
    final lastSlash = payload.path.lastIndexOf('/');
    final newPath = '${payload.path.substring(0, lastSlash)}/${payload.newName}';

    WorkspaceNodeDto remapPrefix(WorkspaceNodeDto node) {
      final mappedPath = node.path.startsWith(payload.path)
          ? '$newPath${node.path.substring(payload.path.length)}'
          : node.path;
      return WorkspaceNodeDto(
        type: node.type,
        name: node.path == payload.path ? payload.newName : node.name,
        path: mappedPath,
        requestId: node.requestId,
        method: node.method,
        request: node.request,
        children: [for (final c in node.children) remapPrefix(c)],
      );
    }

    List<WorkspaceNodeDto> renameInTree(List<WorkspaceNodeDto> nodes) => [
      for (final node in nodes)
        if (node.isFolder && node.path == payload.path)
          remapPrefix(node)
        else if (node.isFolder)
          WorkspaceNodeDto(
            type: node.type,
            name: node.name,
            path: node.path,
            children: renameInTree(node.children),
          )
        else
          node,
    ];

    _workspace = WorkspaceDto(
      collections: [
        for (final col in _workspace.collections)
          CollectionDto(
            id: col.id,
            name: col.name,
            description: col.description,
            schemaVersion: col.schemaVersion,
            environments: col.environments,
            requestTree: renameInTree(col.requestTree),
          ),
      ],
    );
    return ApiResponseDto(
      success: true,
      data: RenameFolderResponseDto(
        oldPath: payload.path,
        path: newPath,
        workspace: _workspace,
      ),
    );
  }

  @override
  Future<ApiResponseDto<DeleteFolderResponseDto>> deleteFolder(
    String path, {
    Duration? timeout,
  }) async {
    List<WorkspaceNodeDto> removeFolder(List<WorkspaceNodeDto> nodes) => [
      for (final node in nodes)
        if (node.isFolder && node.path == path)
          ...[]
        else if (node.isFolder)
          WorkspaceNodeDto(
            type: node.type,
            name: node.name,
            path: node.path,
            children: removeFolder(node.children),
          )
        else
          node,
    ];

    _workspace = WorkspaceDto(
      collections: [
        for (final col in _workspace.collections)
          CollectionDto(
            id: col.id,
            name: col.name,
            description: col.description,
            schemaVersion: col.schemaVersion,
            environments: col.environments,
            requestTree: removeFolder(col.requestTree),
          ),
      ],
    );
    return ApiResponseDto(
      success: true,
      data: DeleteFolderResponseDto(path: path, workspace: _workspace),
    );
  }

  @override
  Future<ApiResponseDto<DeleteRequestResponseDto>> deleteRequest(
    String path, {
    Duration? timeout,
  }) async {
    List<WorkspaceNodeDto> removePath(List<WorkspaceNodeDto> nodes) {
      final result = <WorkspaceNodeDto>[];
      for (final node in nodes) {
        if (node.isRequest && node.path == path) {
          continue;
        }
        if (node.isFolder) {
          result.add(
            WorkspaceNodeDto(
              type: node.type,
              name: node.name,
              path: node.path,
              children: removePath(node.children),
            ),
          );
        } else {
          result.add(node);
        }
      }
      return result;
    }

    _workspace = WorkspaceDto(
      collections: [
        for (final col in _workspace.collections)
          CollectionDto(
            id: col.id,
            name: col.name,
            description: col.description,
            schemaVersion: col.schemaVersion,
            environments: col.environments,
            requestTree: removePath(col.requestTree),
          ),
      ],
    );
    return ApiResponseDto(
      success: true,
      data: DeleteRequestResponseDto(path: path, workspace: _workspace),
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

  testWidgets('tracks dirty state, saves request, and edits environment YAML', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    await tester.tap(find.text('Get User'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('request-dirty-badge')), findsNothing);
    expect(
      find.byKey(const Key('dirty-dot-requests/users/get-user.yaml')),
      findsNothing,
    );

    await tester.enterText(
      find.byKey(const Key('url-input')),
      '{{BASE_URL}}/api/v1/users/42',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('request-dirty-badge')), findsOneWidget);
    expect(
      find.byKey(const Key('dirty-dot-requests/users/get-user.yaml')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('save-request-button')));
    await tester.pumpAndSettle();

    expect(
      client.lastSaveRequestPayload?.path,
      'requests/users/get-user.yaml',
    );
    expect(
      client.lastSaveRequestPayload?.request.url,
      '{{BASE_URL}}/api/v1/users/42',
    );
    expect(find.byKey(const Key('request-dirty-badge')), findsNothing);
    expect(
      find.byKey(const Key('dirty-dot-requests/users/get-user.yaml')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('edit-environment-button')));
    await tester.pumpAndSettle();

    expect(find.text('Edit Environment'), findsOneWidget);
    expect(find.byKey(const Key('env-dirty-badge')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('env-var-value-0')),
      'http://127.0.0.1:9090',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('env-dirty-badge')), findsOneWidget);

    await tester.tap(find.byKey(const Key('save-env-button')));
    await tester.pumpAndSettle();

    expect(client.lastSaveEnvironmentPayload?.name, 'local');
    expect(
      client.lastSaveEnvironmentPayload?.variables['BASE_URL'],
      'http://127.0.0.1:9090',
    );
  });

  testWidgets(
    'reloads workspace from disk and records reviewable execution history',
    (tester) async {
      await pumpWorkbench(tester);

      // Simulate external YAML edit / git branch switch, then reload workspace.
      client.reloadedWorkspace = const WorkspaceDto(
        collections: [
          CollectionDto(
            name: 'Reloaded Branch Collection',
            description: 'Updated externally',
            schemaVersion: '1',
            environments: [EnvironmentDto(name: 'local', schemaVersion: '1')],
            requestTree: [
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
                ),
              ),
            ],
          ),
        ],
      );

      await tester.tap(find.byKey(const Key('reload-workspace-button')));
      await tester.pumpAndSettle();

      expect(client.reloadCalls, 1);
      expect(find.text('Reloaded Branch Collection'), findsOneWidget);

      // Execute a request, then inspect it in the History tab.
      await tester.tap(find.text('Get User'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('send-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('sidebar-history-tab')));
      await tester.pumpAndSettle();

      expect(find.text('History (1)'), findsOneWidget);
      expect(
        find.text('http://127.0.0.1:8080/api/v1/users/1?include=profile'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('history-entry-exec-1')), findsOneWidget);

      // Start a new blank request, then click the history entry to restore its response & draft.
      await tester.tap(find.byKey(const Key('sidebar-collections-tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-request-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('response-status-badge')), findsNothing);

      await tester.tap(find.byKey(const Key('sidebar-history-tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('history-entry-exec-1')));
      await tester.pumpAndSettle();

      expect(find.text('200 OK'), findsOneWidget);

      await tester.tap(find.byKey(const Key('clear-history-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('history-entry-exec-1')), findsNothing);
    },
  );

  testWidgets('renders without bottom overflow at compact desktop height', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(960, 440));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: WorkbenchScreen(client: client),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get User'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send-button')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('200 OK'), findsOneWidget);
  });

  testWidgets('toggles between light and dark clay themes cleanly', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var mode = ThemeMode.light;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            home: WorkbenchScreen(
              client: client,
              onToggleTheme: () => setState(() {
                mode = mode == ThemeMode.dark
                    ? ThemeMode.light
                    : ThemeMode.dark;
              }),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggle-theme-button')));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
    expect(mode, ThemeMode.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switches UI labels between English and Bahasa Indonesia', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggle-language-button')));
    await tester.pumpAndSettle();

    expect(find.text('ID'), findsOneWidget);
    expect(find.text('Koleksi'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Kirim'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('Opsi'), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggle-language-button')));
    await tester.pumpAndSettle();

    expect(find.text('EN'), findsOneWidget);
    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
  });

  testWidgets('edits, renames, and deletes collections and requests', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    // 1. Verify collection menu has Edit (no Rename) and update name + description.
    await tester.tap(find.byKey(const Key('collection-actions-button')));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('collection-name-input')),
      'Mars Core API',
    );
    await tester.enterText(
      find.byKey(const Key('collection-description-input')),
      'Updated collection notes',
    );
    await tester.tap(find.byKey(const Key('save-collection-button')));
    await tester.pumpAndSettle();

    expect(find.text('Mars Core API'), findsOneWidget);
    expect(find.text('Updated collection notes'), findsOneWidget);

    // 2. Rename request via sidebar action menu and header rename button.
    await tester.tap(find.text('Get User'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('request-actions-requests/users/get-user.yaml')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('rename-request-input')),
      'Fetch Profile',
    );
    await tester.tap(find.byKey(const Key('confirm-rename-request-button')));
    await tester.pumpAndSettle();

    expect(find.text('Fetch Profile'), findsWidgets);

    await tester.tap(find.byKey(const Key('rename-request-header-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('rename-request-input')),
      'Fetch User v2',
    );
    await tester.tap(find.byKey(const Key('confirm-rename-request-button')));
    await tester.pumpAndSettle();

    expect(find.text('Fetch User v2'), findsWidgets);

    // 4. Delete request via sidebar action menu.
    await tester.tap(
      find.byKey(const Key('request-actions-requests/users/get-user.yaml')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-button')));
    await tester.pumpAndSettle();

    expect(find.text('Fetch User v2'), findsNothing);

    // 5. Delete collection and recreate a new collection.
    await tester.tap(find.byKey(const Key('collection-actions-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-button')));
    await tester.pumpAndSettle();

    expect(find.text('Mars Core API'), findsNothing);
    expect(find.byKey(const Key('create-collection-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-collection-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('collection-name-input')),
      'Fresh Collection',
    );
    await tester.tap(find.byKey(const Key('save-collection-button')));
    await tester.pumpAndSettle();

    expect(find.text('Fresh Collection'), findsOneWidget);
  });

  testWidgets('supports multiple collections, folder CRUD, and new requests in folders', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    // 1. Add a second collection via add-collection-button.
    await tester.tap(find.byKey(const Key('add-collection-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('collection-name-input')),
      'Billing API',
    );
    await tester.enterText(
      find.byKey(const Key('collection-description-input')),
      'Payment endpoints',
    );
    await tester.tap(find.byKey(const Key('save-collection-button')));
    await tester.pumpAndSettle();

    expect(find.text('Sample API Collection'), findsOneWidget);
    expect(find.text('Billing API'), findsOneWidget);

    // 2. Create a folder inside Billing API.
    await tester.tap(find.byKey(const Key('collection-actions-billing-api')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Folder').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('folder-name-input')),
      'invoices',
    );
    await tester.tap(find.byKey(const Key('save-folder-button')));
    await tester.pumpAndSettle();

    expect(find.text('invoices'), findsOneWidget);

    // 3. Create a new request inside that folder.
    await tester.tap(
      find.byKey(
        const Key('folder-actions-collections/billing-api/requests/invoices'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Request').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('create-request-name-input')),
      'List Invoices',
    );
    await tester.enterText(
      find.byKey(const Key('create-request-url-input')),
      '{{BASE_URL}}/invoices',
    );
    await tester.tap(find.byKey(const Key('confirm-create-request-button')));
    await tester.pumpAndSettle();

    expect(find.text('List Invoices'), findsWidgets);

    // 4. Rename the folder.
    await tester.tap(
      find.byKey(
        const Key('folder-actions-collections/billing-api/requests/invoices'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('folder-name-input')),
      'receipts',
    );
    await tester.tap(find.byKey(const Key('save-folder-button')));
    await tester.pumpAndSettle();

    expect(find.text('receipts'), findsOneWidget);
    expect(find.text('invoices'), findsNothing);

    // 5. Delete the folder and the second collection.
    await tester.tap(
      find.byKey(
        const Key('folder-actions-collections/billing-api/requests/receipts'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-button')));
    await tester.pumpAndSettle();

    expect(find.text('receipts'), findsNothing);
    expect(find.text('List Invoices'), findsNothing);

    await tester.tap(find.byKey(const Key('collection-actions-billing-api')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-button')));
    await tester.pumpAndSettle();

    expect(find.text('Billing API'), findsNothing);
    expect(find.text('Sample API Collection'), findsOneWidget);
  });

  testWidgets('collapses and expands collection contents when header is tapped', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    expect(find.text('Sample API Collection'), findsOneWidget);
    expect(find.text('auth'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('users'), findsOneWidget);
    expect(find.text('Get User'), findsOneWidget);

    await tester.tap(find.byKey(const Key('collection-header-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('Sample API Collection'), findsOneWidget);
    expect(find.text('auth'), findsNothing);
    expect(find.text('Login'), findsNothing);
    expect(find.text('users'), findsNothing);
    expect(find.text('Get User'), findsNothing);

    await tester.tap(find.byKey(const Key('collection-header-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('Sample API Collection'), findsOneWidget);
    expect(find.text('auth'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('users'), findsOneWidget);
    expect(find.text('Get User'), findsOneWidget);
  });

  testWidgets('renders MarsLogo in light/dark themes and syncs window meta', (
    tester,
  ) async {
    const channel = MethodChannel('mars/window');
    final recordedCalls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      recordedCalls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final client = _FakeEngineClient();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        home: WorkbenchScreen(client: client),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MarsLogo), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Get User'));
    await tester.pumpAndSettle();

    final metaCalls = recordedCalls
        .where((call) => call.method == 'setWindowMeta')
        .toList();
    expect(metaCalls, isNotEmpty);
    final lastArgs = Map<Object?, Object?>.from(metaCalls.last.arguments as Map);
    expect(lastArgs['title'], 'Mars — Get User');
    expect(lastArgs['subtitle'], 'Get User · local');
  });
}
