import 'package:flutter/material.dart';

import '../../shared/l10n/app_strings.dart';
import '../../shared/models/api_models.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/method_badge.dart';
import '../../shared/widgets/surface_panel.dart';
import '../environments/environment_selector.dart';
import 'execution_history.dart';

class WorkspacePanel extends StatefulWidget {
  const WorkspacePanel({
    super.key,
    required this.collections,
    required this.environments,
    required this.selectedEnvironment,
    required this.selectedRequestPath,
    required this.dirtyRequestPaths,
    required this.history,
    required this.selectedHistoryId,
    required this.isLoading,
    required this.errorMessage,
    required this.onEnvironmentChanged,
    required this.onEditEnvironment,
    this.onToggleTheme,
    required this.onReload,
    required this.onSelectRequest,
    required this.onNewRequest,
    required this.onSelectHistory,
    required this.onClearHistory,
  });

  final List<CollectionDto> collections;
  final List<EnvironmentDto> environments;
  final String? selectedEnvironment;
  final String? selectedRequestPath;
  final Set<String> dirtyRequestPaths;
  final List<ExecutionHistoryEntry> history;
  final String? selectedHistoryId;
  final bool isLoading;
  final String? errorMessage;
  final ValueChanged<String?> onEnvironmentChanged;
  final VoidCallback onEditEnvironment;
  final VoidCallback? onToggleTheme;
  final VoidCallback onReload;
  final ValueChanged<WorkspaceNodeDto> onSelectRequest;
  final VoidCallback onNewRequest;
  final ValueChanged<ExecutionHistoryEntry> onSelectHistory;
  final VoidCallback onClearHistory;

  @override
  State<WorkspacePanel> createState() => _WorkspacePanelState();
}

class _WorkspacePanelState extends State<WorkspacePanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final Set<String> _collapsedFolders = <String>{};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _toggleFolder(String path) {
    setState(() {
      if (_collapsedFolders.contains(path)) {
        _collapsedFolders.remove(path);
      } else {
        _collapsedFolders.add(path);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final clay = context.clay;
    final l10n = context.l10n;
    final historyLabel = widget.history.isEmpty
        ? l10n.historyTab
        : '${l10n.historyTab} (${widget.history.length})';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnvironmentSelector(
          environments: widget.environments,
          selectedEnvironment: widget.selectedEnvironment,
          onChanged: widget.onEnvironmentChanged,
          onEditEnvironment: widget.onEditEnvironment,
          onToggleTheme: widget.onToggleTheme,
          onReload: widget.onReload,
          isLoading: widget.isLoading,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
          child: NeuInsetBox(
            borderRadius: 12,
            padding: const EdgeInsets.all(3),
            child: AnimatedBuilder(
              animation: _tabController,
              builder: (context, _) {
                final activeIndex = _tabController.index;
                return Row(
                  children: [
                    Expanded(
                      child: _SegmentedSidebarTab(
                        key: const Key('sidebar-collections-tab'),
                        label: l10n.collectionsTab,
                        isSelected: activeIndex == 0,
                        onTap: () => _tabController.animateTo(0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _SegmentedSidebarTab(
                        key: const Key('sidebar-history-tab'),
                        label: historyLabel,
                        isSelected: activeIndex == 1,
                        onTap: () => _tabController.animateTo(1),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildBody(context)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                    child: NeuButton(
                      key: const Key('new-request-button'),
                      height: 36,
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      onPressed: widget.onNewRequest,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add, size: 16, color: clay.royalBlue),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              l10n.newRequestButton,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: clay.royalBlue,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              _buildHistoryTab(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    if (widget.history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            l10n.noHistoryYet,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
          child: Row(
            children: [
              Text(
                l10n.recentCallsHeader,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              TextButton(
                key: const Key('clear-history-button'),
                onPressed: widget.onClearHistory,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                ),
                child: Text(l10n.clearButton),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            itemCount: widget.history.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, index) {
              final entry = widget.history[index];
              final isSelected = widget.selectedHistoryId == entry.id;
              return _HistoryTile(
                entry: entry,
                isSelected: isSelected,
                onTap: () => widget.onSelectHistory(entry),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);

    if (widget.isLoading && widget.collections.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(strokeWidth: 2.5),
              SizedBox(height: 12),
              Text('Loading workspace...'),
            ],
          ),
        ),
      );
    }

    if (widget.errorMessage != null && widget.collections.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                color: theme.colorScheme.error,
                size: 28,
              ),
              const SizedBox(height: 8),
              Text(
                widget.errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: widget.onReload,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.collections.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No collections found in workspace.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.errorMessage != null)
          Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              widget.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
            children: [
              for (final collection in widget.collections) ...[
                _CollectionHeader(collection: collection),
                if (collection.requestTree.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Text(
                      'No requests in this collection.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  for (final node in collection.requestTree)
                    ..._buildTreeNodes(context, node, depth: 0),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildTreeNodes(
    BuildContext context,
    WorkspaceNodeDto node, {
    required int depth,
  }) {
    if (node.isFolder) {
      final isExpanded = !_collapsedFolders.contains(node.path);
      return [
        _FolderTile(
          node: node,
          depth: depth,
          isExpanded: isExpanded,
          onTap: () => _toggleFolder(node.path),
        ),
        if (isExpanded)
          for (final child in node.children)
            ..._buildTreeNodes(context, child, depth: depth + 1),
      ];
    }

    final isSelected = widget.selectedRequestPath == node.path;
    final isDirty = widget.dirtyRequestPaths.contains(node.path);
    return [
      _RequestTile(
        node: node,
        depth: depth,
        isSelected: isSelected,
        isDirty: isDirty,
        onTap: () => widget.onSelectRequest(node),
      ),
    ];
  }
}

class _CollectionHeader extends StatelessWidget {
  const _CollectionHeader({required this.collection});

  final CollectionDto collection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.folder_special_outlined,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  collection.name.isEmpty
                      ? 'Untitled Collection'
                      : collection.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (collection.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 2),
              child: Text(
                collection.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}

class _FolderTile extends StatefulWidget {
  const _FolderTile({
    required this.node,
    required this.depth,
    required this.isExpanded,
    required this.onTap,
  });

  final WorkspaceNodeDto node;
  final int depth;
  final bool isExpanded;
  final VoidCallback onTap;

  @override
  State<_FolderTile> createState() => _FolderTileState();
}

class _FolderTileState extends State<_FolderTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clay = context.clay;
    final isDark = theme.brightness == Brightness.dark;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: _hovered
              ? clay.royalBlue.withValues(alpha: isDark ? 0.14 : 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.transparent,
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(6.0 + widget.depth * 14, 6, 8, 6),
            child: Row(
              children: [
                Icon(
                  widget.isExpanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_right,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 2),
                Icon(
                  widget.isExpanded
                      ? Icons.folder_open_outlined
                      : Icons.folder_outlined,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.node.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RequestTile extends StatefulWidget {
  const _RequestTile({
    required this.node,
    required this.depth,
    required this.isSelected,
    required this.isDirty,
    required this.onTap,
  });

  final WorkspaceNodeDto node;
  final int depth;
  final bool isSelected;
  final bool isDirty;
  final VoidCallback onTap;

  @override
  State<_RequestTile> createState() => _RequestTileState();
}

class _RequestTileState extends State<_RequestTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clay = context.clay;
    final isDark = theme.brightness == Brightness.dark;
    final method = widget.node.method ?? widget.node.request?.method ?? 'GET';

    final bgColor = widget.isSelected
        ? clay.panelElevated
        : _hovered
        ? clay.royalBlue.withValues(alpha: isDark ? 0.12 : 0.07)
        : Colors.transparent;
    final borderColor = widget.isSelected
        ? clay.royalBlue.withValues(alpha: _hovered ? 0.72 : 0.50)
        : (_hovered
              ? clay.royalBlue.withValues(alpha: 0.24)
              : Colors.transparent);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        margin: const EdgeInsets.symmetric(vertical: 1.5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: borderColor,
            width: widget.isSelected ? 1.2 : 1.0,
          ),
          boxShadow: widget.isSelected
              ? [
                  BoxShadow(
                    color: clay.neuLightShadow,
                    offset: const Offset(-2, -2),
                    blurRadius: 6,
                  ),
                  BoxShadow(
                    color: clay.clayShadow,
                    offset: const Offset(3, 3),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          hoverColor: Colors.transparent,
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(10.0 + widget.depth * 14, 6, 10, 6),
            child: Row(
              children: [
                HttpMethodBadge(method: method, compact: true, plain: true),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.node.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: widget.isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: widget.isSelected
                          ? clay.royalBlue
                          : theme.colorScheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.isDirty)
                  Tooltip(
                    message: 'Unsaved changes',
                    child: Container(
                      key: Key('dirty-dot-${widget.node.path}'),
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(left: 6),
                      decoration: BoxDecoration(
                        color: clay.nitroOrange,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryTile extends StatefulWidget {
  const _HistoryTile({
    required this.entry,
    required this.isSelected,
    required this.onTap,
  });

  final ExecutionHistoryEntry entry;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_HistoryTile> createState() => _HistoryTileState();
}

class _HistoryTileState extends State<_HistoryTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clay = context.clay;
    final isDark = theme.brightness == Brightness.dark;
    final entry = widget.entry;
    final statusColor = _statusColor(entry.statusCode, theme.colorScheme, clay);
    final statusLabel = entry.statusCode != null ? '${entry.statusCode}' : 'ERR';
    final durationLabel = entry.durationMs == null
        ? '—'
        : entry.durationMs! < 1
        ? '${entry.durationMs!.toStringAsFixed(2)} ms'
        : '${entry.durationMs!.toStringAsFixed(1)} ms';

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('history-entry-${entry.id}'),
          borderRadius: BorderRadius.circular(12),
          hoverColor: Colors.transparent,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: widget.isSelected
                  ? clay.panelElevated
                  : _hovered
                  ? clay.royalBlue.withValues(alpha: isDark ? 0.14 : 0.08)
                  : clay.panelElevated.withValues(alpha: isDark ? 0.72 : 0.78),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.isSelected
                    ? clay.royalBlue.withValues(alpha: 0.65)
                    : _hovered
                    ? clay.royalBlue.withValues(alpha: 0.35)
                    : clay.panelBorder.withValues(alpha: 0.75),
                width: widget.isSelected ? 1.2 : 1.0,
              ),
              boxShadow: widget.isSelected
                  ? [
                      BoxShadow(
                        color: clay.neuLightShadow,
                        offset: const Offset(-2, -2),
                        blurRadius: 6,
                      ),
                      BoxShadow(
                        color: clay.clayShadow,
                        offset: const Offset(3, 3),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  HttpMethodBadge(method: entry.method, compact: true),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    entry.formattedTimestamp,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontFamily: 'monospace',
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Tooltip(
                message: entry.finalUrl,
                child: Text(
                  entry.finalUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    durationLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontFamily: 'monospace',
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (entry.environment != null &&
                      entry.environment!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.environment!,
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Color _statusColor(int? status, ColorScheme scheme, AppClayColors clay) {
    if (status == null) return scheme.error;
    return switch (status) {
      >= 200 && < 300 => clay.successInk,
      >= 300 && < 400 => clay.infoInk,
      >= 400 && < 500 => clay.warningInk,
      _ => scheme.error,
    };
  }
}

class _SegmentedSidebarTab extends StatelessWidget {
  const _SegmentedSidebarTab({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final clay = context.clay;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: isSelected ? clay.panelElevated : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        border: isSelected
            ? Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.white.withValues(alpha: 0.72),
              )
            : null,
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: clay.neuLightShadow,
                  offset: const Offset(-2, -2),
                  blurRadius: 5,
                ),
                BoxShadow(
                  color: clay.clayShadow,
                  offset: const Offset(2, 2),
                  blurRadius: 6,
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5.5, horizontal: 8),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? clay.royalBlue
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
