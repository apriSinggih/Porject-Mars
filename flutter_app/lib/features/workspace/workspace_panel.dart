import 'package:flutter/material.dart';

import '../../shared/models/api_models.dart';
import '../../shared/widgets/method_badge.dart';
import '../environments/environment_selector.dart';

class WorkspacePanel extends StatefulWidget {
  const WorkspacePanel({
    super.key,
    required this.collections,
    required this.environments,
    required this.selectedEnvironment,
    required this.selectedRequestPath,
    required this.dirtyRequestPaths,
    required this.isLoading,
    required this.errorMessage,
    required this.onEnvironmentChanged,
    required this.onEditEnvironment,
    required this.onReload,
    required this.onSelectRequest,
    required this.onNewRequest,
  });

  final List<CollectionDto> collections;
  final List<EnvironmentDto> environments;
  final String? selectedEnvironment;
  final String? selectedRequestPath;
  final Set<String> dirtyRequestPaths;
  final bool isLoading;
  final String? errorMessage;
  final ValueChanged<String?> onEnvironmentChanged;
  final VoidCallback onEditEnvironment;
  final VoidCallback onReload;
  final ValueChanged<WorkspaceNodeDto> onSelectRequest;
  final VoidCallback onNewRequest;

  @override
  State<WorkspacePanel> createState() => _WorkspacePanelState();
}

class _WorkspacePanelState extends State<WorkspacePanel> {
  final Set<String> _collapsedFolders = <String>{};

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
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnvironmentSelector(
            environments: widget.environments,
            selectedEnvironment: widget.selectedEnvironment,
            onChanged: widget.onEnvironmentChanged,
            onEditEnvironment: widget.onEditEnvironment,
            onReload: widget.onReload,
            isLoading: widget.isLoading,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
            child: Row(
              children: [
                Text(
                  'WORKSPACE',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  key: const Key('new-request-button'),
                  onPressed: widget.onNewRequest,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('New'),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(context)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);

    if (widget.isLoading && widget.collections.isEmpty) {
      return const Center(
        child: Padding(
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
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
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
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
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

class _FolderTile extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(6.0 + depth * 14, 6, 8, 6),
        child: Row(
          children: [
            Icon(
              isExpanded
                  ? Icons.keyboard_arrow_down
                  : Icons.keyboard_arrow_right,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 2),
            Icon(
              isExpanded ? Icons.folder_open_outlined : Icons.folder_outlined,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                node.name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final method = node.method ?? node.request?.method ?? 'GET';

    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.65)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(10.0 + depth * 14, 6, 8, 6),
          child: Row(
            children: [
              HttpMethodBadge(method: method, compact: true),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  node.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurface,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isDirty)
                Tooltip(
                  message: 'Unsaved changes',
                  child: Container(
                    key: Key('dirty-dot-${node.path}'),
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(left: 6),
                    decoration: const BoxDecoration(
                      color: Color(0xFFB45309),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
