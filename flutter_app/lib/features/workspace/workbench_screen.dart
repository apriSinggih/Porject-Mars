import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/engine_client.dart';
import '../../shared/l10n/app_strings.dart';
import '../../shared/models/api_models.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/surface_panel.dart';
import '../environments/environment_editor_dialog.dart';
import '../request_editor/request_builder_panel.dart';
import '../request_editor/request_draft.dart';
import '../response_viewer/response_viewer_panel.dart';
import 'execution_history.dart';
import 'workspace_panel.dart';

class WorkbenchScreen extends StatefulWidget {
  const WorkbenchScreen({
    super.key,
    required this.client,
    this.isEngineRecovering = false,
    this.onRestartEngine,
    this.onToggleTheme,
    this.initialLanguage = AppLanguage.en,
  });

  final EngineClient client;
  final bool isEngineRecovering;
  final VoidCallback? onRestartEngine;
  final VoidCallback? onToggleTheme;
  final AppLanguage initialLanguage;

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
  final List<ExecutionHistoryEntry> _history = [];
  String? _selectedHistoryId;
  int _historyCounter = 0;

  static const int _maxHistoryEntries = 50;

  ResponseDto? _response;
  EngineClientException? _executeError;
  String? _workspaceError;
  bool _isLoadingWorkspace = true;
  bool _isSending = false;
  bool _isSavingRequest = false;

  double _sidebarWidth = 280;
  double _editorRatio = 0.52;
  late AppLanguage _language;

  bool get _isCurrentDraftDirty =>
      _selectedRequestPath == null ? _draft.url.trim().isNotEmpty : _draft != _baselineDraft;

  @override
  void initState() {
    super.initState();
    _language = widget.initialLanguage;
    unawaited(_loadWorkspace());
  }

  void _toggleLanguage() {
    setState(() {
      _language =
          _language == AppLanguage.id ? AppLanguage.en : AppLanguage.id;
    });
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
      if (reload) {
        _showSnackBar('Workspace reloaded from disk');
      }
    } on EngineClientException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingWorkspace = false;
        _workspaceError = error.message;
      });
      if (reload) {
        _showSnackBar('Reload failed: ${error.message}', isError: true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingWorkspace = false;
        _workspaceError = 'Failed to load workspace: $error';
      });
      if (reload) {
        _showSnackBar('Reload failed: $error', isError: true);
      }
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

      // Drop dirty drafts for request files that no longer exist (e.g. after switching Git branch).
      final existingPaths = _collectRequestPaths(collections);
      _dirtyDraftsByPath.removeWhere((path, _) => !existingPaths.contains(path));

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

  Set<String> _collectRequestPaths(List<CollectionDto> collections) {
    final paths = <String>{};
    void visit(List<WorkspaceNodeDto> nodes) {
      for (final node in nodes) {
        if (node.isRequest) {
          paths.add(node.path);
        }
        visit(node.children);
      }
    }

    for (final collection in collections) {
      visit(collection.requestTree);
    }
    return paths;
  }

  void _selectRequest(WorkspaceNodeDto node) {
    final savedDraft = RequestDraft.fromWorkspaceNode(node);
    final restored = _dirtyDraftsByPath[node.path] ?? savedDraft;
    setState(() {
      _selectedRequestPath = node.path;
      _selectedHistoryId = null;
      _baselineDraft = savedDraft;
      _draft = restored;
      _response = null;
      _executeError = null;
    });
  }

  void _selectHistoryEntry(ExecutionHistoryEntry entry) {
    setState(() {
      _selectedHistoryId = entry.id;
      _selectedRequestPath = entry.requestPath;
      _draft = entry.draft;
      _baselineDraft = entry.draft;
      _response = entry.response;
      _executeError = entry.error;
    });
  }

  void _clearHistory() {
    setState(() {
      _history.clear();
      _selectedHistoryId = null;
    });
  }

  void _recordHistory({
    required RequestDraft draft,
    required String? environment,
    required String? requestPath,
    required DateTime timestamp,
    ResponseDto? response,
    EngineClientException? error,
    double? elapsedMs,
  }) {
    final id = 'exec-${++_historyCounter}';
    final resolvedUrl =
        response?.finalUrl != null && response!.finalUrl!.isNotEmpty
        ? response.finalUrl!
        : draft.url.trim();
    final entry = ExecutionHistoryEntry(
      id: id,
      timestamp: timestamp,
      method: draft.method,
      finalUrl: resolvedUrl,
      draft: draft,
      environment: environment,
      requestPath: requestPath,
      statusCode: response?.status,
      statusText: response?.statusText,
      durationMs: response?.timingMetrics.totalMs ?? elapsedMs,
      response: response,
      error: error,
    );
    _history.insert(0, entry);
    if (_history.length > _maxHistoryEntries) {
      _history.removeRange(_maxHistoryEntries, _history.length);
    }
    _selectedHistoryId = id;
  }

  void _startNewRequest() {
    const emptyDraft = RequestDraft(method: 'GET', url: '');
    setState(() {
      _selectedRequestPath = null;
      _selectedHistoryId = null;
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

    final requestSnapshot = _draft;
    final environmentSnapshot = _selectedEnvironment;
    final pathSnapshot = _selectedRequestPath;
    final startedAt = DateTime.now();
    final stopwatch = Stopwatch()..start();

    setState(() {
      _isSending = true;
      _executeError = null;
    });

    try {
      final payload = ExecuteRequestDto(
        request: requestSnapshot.toRequestDto(),
        environment: environmentSnapshot,
      );
      final result = await widget.client.execute(payload);
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _response = result.data;
        _executeError = null;
        _recordHistory(
          draft: requestSnapshot,
          environment: environmentSnapshot,
          requestPath: pathSnapshot,
          timestamp: startedAt,
          response: result.data,
          elapsedMs: stopwatch.elapsedMicroseconds / 1000.0,
        );
      });
    } on EngineClientException catch (error) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _response = null;
        _executeError = error;
        _recordHistory(
          draft: requestSnapshot,
          environment: environmentSnapshot,
          requestPath: pathSnapshot,
          timestamp: startedAt,
          error: error,
          elapsedMs: stopwatch.elapsedMicroseconds / 1000.0,
        );
      });
    } catch (error) {
      stopwatch.stop();
      if (!mounted) return;
      final wrapped = EngineClientException(
        type: EngineErrorType.network,
        message: 'Unexpected error executing request: $error',
        cause: error,
      );
      setState(() {
        _isSending = false;
        _response = null;
        _executeError = wrapped;
        _recordHistory(
          draft: requestSnapshot,
          environment: environmentSnapshot,
          requestPath: pathSnapshot,
          timestamp: startedAt,
          error: wrapped,
          elapsedMs: stopwatch.elapsedMicroseconds / 1000.0,
        );
      });
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final scheme = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final rightPaneLeft = 66 + _sidebarWidth + 32;
    final useRightPaneMargin = screenWidth > rightPaneLeft + 240;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: useRightPaneMargin
            ? EdgeInsets.fromLTRB(rightPaneLeft, 0, 24, 16)
            : null,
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
    return AppLanguageScope(
      language: _language,
      strings: AppStrings.of(_language),
      onToggleLanguage: _toggleLanguage,
      child: Scaffold(
        body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AppUtilityRail(onToggleTheme: widget.onToggleTheme),
            const SizedBox(width: 12),
            SizedBox(
              width: _sidebarWidth,
              child: SurfacePanel(
                child: WorkspacePanel(
                  collections: _collections,
                  environments: _environments,
                  selectedEnvironment: _selectedEnvironment,
                  selectedRequestPath: _selectedRequestPath,
                  dirtyRequestPaths: _dirtyDraftsByPath.keys.toSet(),
                  history: _history,
                  selectedHistoryId: _selectedHistoryId,
                  isLoading: _isLoadingWorkspace,
                  errorMessage: _workspaceError,
                  onEnvironmentChanged: (env) =>
                      setState(() => _selectedEnvironment = env),
                  onEditEnvironment: _openEnvironmentEditor,
                  onReload: () => _loadWorkspace(reload: true),
                  onSelectRequest: _selectRequest,
                  onNewRequest: _startNewRequest,
                  onSelectHistory: _selectHistoryEntry,
                  onClearHistory: _clearHistory,
                ),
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
                  child: SizedBox(
                    width: 16,
                    child: Center(
                      child: Container(
                        width: 4,
                        height: 36,
                        decoration: BoxDecoration(
                          color: context.clay.panelBorderStrong.withValues(
                            alpha: 0.65,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final totalHeight = constraints.maxHeight;
                    const dividerHeight = 16.0;
                    final usableHeight = (totalHeight - dividerHeight).clamp(
                      0.0,
                      double.infinity,
                    );
                    final minTop = usableHeight < 340
                        ? usableHeight * 0.45
                        : 160.0;
                    final minBottom = usableHeight < 340
                        ? usableHeight * 0.35
                        : 140.0;
                    final maxTop = (usableHeight - minBottom).clamp(
                      minTop,
                      usableHeight,
                    );
                    final topHeight = (usableHeight * _editorRatio).clamp(
                      minTop,
                      maxTop,
                    );
                    final bottomHeight = (usableHeight - topHeight).clamp(
                      0.0,
                      usableHeight,
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: topHeight,
                          child: SurfacePanel(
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
                        ),
                        MouseRegion(
                          cursor: SystemMouseCursors.resizeRow,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onVerticalDragUpdate: (details) {
                              if (usableHeight <= 0) return;
                              setState(() {
                                _editorRatio =
                                    (_editorRatio +
                                            details.delta.dy / usableHeight)
                                        .clamp(0.28, 0.72);
                              });
                            },
                            child: SizedBox(
                              height: dividerHeight,
                              child: Center(
                                child: Container(
                                  width: 42,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: context.clay.panelBorderStrong
                                        .withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: bottomHeight,
                          child: SurfacePanel(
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
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppUtilityRail extends StatelessWidget {
  const _AppUtilityRail({this.onToggleTheme});

  final VoidCallback? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clay = context.clay;
    final l10n = context.l10n;
    final toggleLang = context.onToggleLanguage;
    final isDark = theme.brightness == Brightness.dark;

    return SizedBox(
      width: 54,
      child: SurfacePanel(
        borderRadius: 18,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Tooltip(
              message: 'Mars',
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: clay.royalBlue,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: clay.royalBlue.withValues(alpha: 0.34),
                      offset: const Offset(0, 2),
                      blurRadius: 7,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Text(
                  'M',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            const Spacer(),
            if (toggleLang != null)
              Tooltip(
                message: l10n.switchLanguageTooltip,
                child: NeuButton(
                  key: const Key('toggle-language-button'),
                  width: 36,
                  height: 34,
                  borderRadius: 11,
                  padding: EdgeInsets.zero,
                  onPressed: toggleLang,
                  child: Text(
                    l10n.languageCode,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: clay.royalBlue,
                    ),
                  ),
                ),
              ),
            if (onToggleTheme != null) ...[
              if (toggleLang != null) const SizedBox(height: 10),
              Tooltip(
                message: isDark
                    ? l10n.switchToLightTooltip
                    : l10n.switchToDarkTooltip,
                child: NeuButton(
                  key: const Key('toggle-theme-button'),
                  width: 36,
                  height: 34,
                  borderRadius: 11,
                  padding: EdgeInsets.zero,
                  onPressed: onToggleTheme,
                  child: Icon(
                    isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 17,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
