import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/engine_client.dart';
import '../../shared/models/api_models.dart';
import '../environments/environment_editor_dialog.dart';
import '../request_editor/request_builder_panel.dart';
import '../request_editor/request_draft.dart';
import '../response_viewer/response_viewer_panel.dart';
import 'workspace_panel.dart';

class WorkbenchScreen extends StatefulWidget {
  const WorkbenchScreen({
    super.key,
    required this.client,
    this.isEngineRecovering = false,
    this.onRestartEngine,
  });

  final EngineClient client;
  final bool isEngineRecovering;
  final VoidCallback? onRestartEngine;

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
  RequestDraft _baselineDraft = const RequestDraft(
    method: 'GET',
    url: '{{BASE_URL}}/',
  );
  final Map<String, RequestDraft> _dirtyDraftsByPath = {};

  ResponseDto? _response;
  EngineClientException? _executeError;
  String? _workspaceError;
  bool _isLoadingWorkspace = true;
  bool _isSending = false;
  bool _isSavingRequest = false;

  double _sidebarWidth = 280;
  double _editorRatio = 0.52;

  bool get _isCurrentDraftDirty =>
      _selectedRequestPath == null ? _draft.url.trim().isNotEmpty : _draft != _baselineDraft;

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

      _applyWorkspace(result.data, preserveDirtyEdits: true);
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

  void _applyWorkspace(
    WorkspaceDto? workspace, {
    String? selectRequestPath,
    String? selectEnvironment,
    bool preserveDirtyEdits = true,
  }) {
    final collections = workspace?.collections ?? const <CollectionDto>[];
    final environments = _collectEnvironments(collections);
    final environmentNames = environments.map((e) => e.name).toSet();

    var nextEnv = selectEnvironment ?? _selectedEnvironment;
    if (nextEnv == null || !environmentNames.contains(nextEnv)) {
      nextEnv = environments.isNotEmpty ? environments.first.name : null;
    }

    final targetPath = selectRequestPath ?? _selectedRequestPath;
    final selectedNode = targetPath == null
        ? null
        : _findNodeByPath(collections, targetPath);

    setState(() {
      _collections = collections;
      _environments = environments;
      _selectedEnvironment = nextEnv;
      _selectedRequestPath = selectedNode?.path;
      _isLoadingWorkspace = false;
      _workspaceError = null;

      if (selectedNode != null) {
        final savedDraft = RequestDraft.fromWorkspaceNode(selectedNode);
        _baselineDraft = savedDraft;
        if (preserveDirtyEdits &&
            _dirtyDraftsByPath.containsKey(selectedNode.path)) {
          _draft = _dirtyDraftsByPath[selectedNode.path]!;
        } else {
          _dirtyDraftsByPath.remove(selectedNode.path);
          _draft = savedDraft;
        }
      }
    });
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
    final savedDraft = RequestDraft.fromWorkspaceNode(node);
    final restored = _dirtyDraftsByPath[node.path] ?? savedDraft;
    setState(() {
      _selectedRequestPath = node.path;
      _baselineDraft = savedDraft;
      _draft = restored;
      _response = null;
      _executeError = null;
    });
  }

  void _startNewRequest() {
    const emptyDraft = RequestDraft(method: 'GET', url: '');
    setState(() {
      _selectedRequestPath = null;
      _baselineDraft = emptyDraft;
      _draft = emptyDraft;
      _response = null;
      _executeError = null;
    });
  }

  void _updateDraft(RequestDraft Function(RequestDraft) update) {
    setState(() {
      _draft = update(_draft);
      final path = _selectedRequestPath;
      if (path != null) {
        if (_draft == _baselineDraft) {
          _dirtyDraftsByPath.remove(path);
        } else {
          _dirtyDraftsByPath[path] = _draft;
        }
      }
    });
  }

  Future<void> _saveCurrentRequest() async {
    if (_isSavingRequest || _draft.url.trim().isEmpty) return;

    setState(() => _isSavingRequest = true);
    try {
      final payload = SaveRequestPayloadDto(
        path: _selectedRequestPath,
        request: _draft.toRequestDto(),
      );
      final response = await widget.client.saveRequest(payload);
      if (!mounted) return;
      final saved = response.data!;
      _dirtyDraftsByPath.remove(saved.path);
      _applyWorkspace(
        saved.workspace,
        selectRequestPath: saved.path,
        preserveDirtyEdits: false,
      );
      setState(() => _isSavingRequest = false);
      _showSnackBar('Saved request to ${saved.path}');
    } on EngineClientException catch (error) {
      if (!mounted) return;
      setState(() => _isSavingRequest = false);
      _showSnackBar(error.message, isError: true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingRequest = false);
      _showSnackBar('Failed to save request: $error', isError: true);
    }
  }

  Future<void> _openEnvironmentEditor() async {
    EnvironmentDto initialEnv;
    final isNew = _selectedEnvironment == null;

    if (isNew) {
      initialEnv = const EnvironmentDto(name: '', schemaVersion: '1');
    } else {
      try {
        final response = await widget.client.environment(_selectedEnvironment!);
        if (!mounted) return;
        initialEnv = response.data!;
      } on EngineClientException catch (error) {
        if (!mounted) return;
        _showSnackBar(error.message, isError: true);
        return;
      }
    }

    if (!mounted) return;
    final saved = await showDialog<SaveEnvironmentResponseDto>(
      context: context,
      builder: (context) => EnvironmentEditorDialog(
        initialEnvironment: initialEnv,
        isNew: isNew,
        onSave: (payload) async {
          final response = await widget.client.saveEnvironment(payload);
          return response.data!;
        },
      ),
    );

    if (!mounted || saved == null) return;
    _applyWorkspace(
      saved.workspace,
      selectEnvironment: saved.environment.name,
      preserveDirtyEdits: true,
    );
    _showSnackBar('Saved environment to ${saved.path}');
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

  void _showSnackBar(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final scheme = Theme.of(context).colorScheme;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: isError ? TextStyle(color: scheme.onErrorContainer) : null,
        ),
        backgroundColor: isError ? scheme.errorContainer : null,
      ),
    );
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
              dirtyRequestPaths: _dirtyDraftsByPath.keys.toSet(),
              isLoading: _isLoadingWorkspace,
              errorMessage: _workspaceError,
              onEnvironmentChanged: (env) =>
                  setState(() => _selectedEnvironment = env),
              onEditEnvironment: _openEnvironmentEditor,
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
                const dividerHeight = 6.0;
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
                        isDirty: _isCurrentDraftDirty,
                        isSaving: _isSavingRequest,
                        onChanged: _updateDraft,
                        onSend: _sendRequest,
                        onSave: _saveCurrentRequest,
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
                        isEngineRecovering: widget.isEngineRecovering,
                        onRetry: _draft.url.trim().isEmpty
                            ? null
                            : _sendRequest,
                        onRestartEngine: widget.onRestartEngine,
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
