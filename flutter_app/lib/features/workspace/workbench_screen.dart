import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/engine_client.dart';
import '../../shared/models/api_models.dart';
import '../request_editor/request_builder_panel.dart';
import '../request_editor/request_draft.dart';
import '../response_viewer/response_viewer_panel.dart';
import 'workspace_panel.dart';

class WorkbenchScreen extends StatefulWidget {
  const WorkbenchScreen({super.key, required this.client});

  final EngineClient client;

  @override
  State<WorkbenchScreen> createState() => _WorkbenchScreenState();
}

class _WorkbenchScreenState extends State<WorkbenchScreen> {
  List<CollectionDto> _collections = const [];
  List<EnvironmentDto> _environments = const [];
  String? _selectedEnvironment;
  String? _selectedRequestPath;

  RequestDraft _draft = const RequestDraft(
    method: 'GET',
    url: '{{BASE_URL}}/',
  );

  ResponseDto? _response;
  EngineClientException? _executeError;
  String? _workspaceError;
  bool _isLoadingWorkspace = true;
  bool _isSending = false;

  double _sidebarWidth = 280;
  double _editorRatio = 0.52;

  @override
  void initState() {
    super.initState();
    unawaited(_loadWorkspace());
  }

  Future<void> _loadWorkspace({bool reload = false}) async {
    setState(() {
      _isLoadingWorkspace = true;
      _workspaceError = null;
    });

    try {
      final result = reload
          ? await widget.client.reloadWorkspace()
          : await widget.client.workspace();
      if (!mounted) return;

      final collections = result.data?.collections ?? const <CollectionDto>[];
      final environments = _collectEnvironments(collections);
      final environmentNames = environments.map((e) => e.name).toSet();

      var nextEnv = _selectedEnvironment;
      if (nextEnv == null || !environmentNames.contains(nextEnv)) {
        nextEnv = environments.isNotEmpty ? environments.first.name : null;
      }

      final selectedNode = _selectedRequestPath == null
          ? null
          : _findNodeByPath(collections, _selectedRequestPath!);

      setState(() {
        _collections = collections;
        _environments = environments;
        _selectedEnvironment = nextEnv;
        _isLoadingWorkspace = false;
        if (selectedNode != null) {
          _draft = RequestDraft.fromWorkspaceNode(selectedNode);
        }
      });
    } on EngineClientException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingWorkspace = false;
        _workspaceError = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingWorkspace = false;
        _workspaceError = 'Failed to load workspace: $error';
      });
    }
  }

  List<EnvironmentDto> _collectEnvironments(List<CollectionDto> collections) {
    final seen = <String>{};
    final result = <EnvironmentDto>[];
    for (final collection in collections) {
      for (final env in collection.environments) {
        if (env.name.isNotEmpty && seen.add(env.name)) {
          result.add(env);
        }
      }
    }
    return result;
  }

  WorkspaceNodeDto? _findNodeByPath(
    List<CollectionDto> collections,
    String path,
  ) {
    WorkspaceNodeDto? search(List<WorkspaceNodeDto> nodes) {
      for (final node in nodes) {
        if (node.isRequest && node.path == path) return node;
        final found = search(node.children);
        if (found != null) return found;
      }
      return null;
    }

    for (final collection in collections) {
      final found = search(collection.requestTree);
      if (found != null) return found;
    }
    return null;
  }

  void _selectRequest(WorkspaceNodeDto node) {
    setState(() {
      _selectedRequestPath = node.path;
      _draft = RequestDraft.fromWorkspaceNode(node);
      _response = null;
      _executeError = null;
    });
  }

  void _startNewRequest() {
    setState(() {
      _selectedRequestPath = null;
      _draft = const RequestDraft(method: 'GET', url: '');
      _response = null;
      _executeError = null;
    });
  }

  Future<void> _sendRequest() async {
    if (_isSending || _draft.url.trim().isEmpty) return;

    setState(() {
      _isSending = true;
      _executeError = null;
    });

    try {
      final payload = ExecuteRequestDto(
        request: _draft.toRequestDto(),
        environment: _selectedEnvironment,
      );
      final result = await widget.client.execute(payload);
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _response = result.data;
        _executeError = null;
      });
    } on EngineClientException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _executeError = error;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _executeError = EngineClientException(
          type: EngineErrorType.network,
          message: 'Unexpected error executing request: $error',
          cause: error,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _sidebarWidth,
            child: WorkspacePanel(
              collections: _collections,
              environments: _environments,
              selectedEnvironment: _selectedEnvironment,
              selectedRequestPath: _selectedRequestPath,
              isLoading: _isLoadingWorkspace,
              errorMessage: _workspaceError,
              onEnvironmentChanged: (env) =>
                  setState(() => _selectedEnvironment = env),
              onReload: () => _loadWorkspace(reload: true),
              onSelectRequest: _selectRequest,
              onNewRequest: _startNewRequest,
            ),
          ),
          MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (details) {
                setState(() {
                  _sidebarWidth = (_sidebarWidth + details.delta.dx).clamp(
                    220.0,
                    440.0,
                  );
                });
              },
              child: VerticalDivider(
                width: 5,
                thickness: 1,
                color: theme.colorScheme.outlineVariant,
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalHeight = constraints.maxHeight;
                final dividerHeight = 6.0;
                final usableHeight = (totalHeight - dividerHeight).clamp(
                  200.0,
                  double.infinity,
                );
                final topHeight = (usableHeight * _editorRatio).clamp(
                  180.0,
                  (usableHeight - 160.0).clamp(180.0, usableHeight),
                );
                final bottomHeight = usableHeight - topHeight;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: topHeight,
                      child: RequestBuilderPanel(
                        draft: _draft,
                        activeEnvironment: _selectedEnvironment,
                        isSending: _isSending,
                        onChanged: (update) =>
                            setState(() => _draft = update(_draft)),
                        onSend: _sendRequest,
                      ),
                    ),
                    MouseRegion(
                      cursor: SystemMouseCursors.resizeRow,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onVerticalDragUpdate: (details) {
                          if (usableHeight <= 0) return;
                          setState(() {
                            _editorRatio =
                                (_editorRatio + details.delta.dy / usableHeight)
                                    .clamp(0.28, 0.72);
                          });
                        },
                        child: Container(
                          height: dividerHeight,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLow,
                            border: Border.symmetric(
                              horizontal: BorderSide(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 36,
                              height: 2,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.outlineVariant,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: bottomHeight,
                      child: ResponseViewerPanel(
                        response: _response,
                        isLoading: _isSending,
                        error: _executeError,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
