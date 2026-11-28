import 'package:flutter/material.dart';

import '../../shared/models/api_models.dart';

class EnvironmentSelector extends StatelessWidget {
  const EnvironmentSelector({
    super.key,
    required this.environments,
    required this.selectedEnvironment,
    required this.onChanged,
    required this.onReload,
    required this.onEditEnvironment,
    this.isLoading = false,
  });

  final List<EnvironmentDto> environments;
  final String? selectedEnvironment;
  final ValueChanged<String?> onChanged;
  final VoidCallback onReload;
  final VoidCallback onEditEnvironment;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = environments.map((env) => env.name).toList();
    final effectiveSelection =
        selectedEnvironment != null && names.contains(selectedEnvironment)
        ? selectedEnvironment
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.layers_outlined,
                size: 15,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'ENVIRONMENT',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                key: const Key('edit-environment-button'),
                tooltip: effectiveSelection == null
                    ? 'Create environment'
                    : 'Edit environment variables',
                onPressed: isLoading ? null : onEditEnvironment,
                visualDensity: VisualDensity.compact,
                iconSize: 17,
                icon: Icon(
                  effectiveSelection == null
                      ? Icons.add_circle_outline
                      : Icons.tune,
                ),
              ),
              IconButton(
                key: const Key('reload-workspace-button'),
                tooltip: 'Reload workspace',
                onPressed: isLoading ? null : onReload,
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                icon: isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String?>(
            key: const Key('environment-dropdown'),
            initialValue: effectiveSelection,
            isExpanded: true,
            isDense: true,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 9,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerLowest,
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('No Environment', overflow: TextOverflow.ellipsis),
              ),
              for (final env in environments)
                DropdownMenuItem<String?>(
                  value: env.name,
                  child: Text(env.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: isLoading ? null : onChanged,
          ),
        ],
      ),
    );
  }
}
