import 'package:flutter/material.dart';

import '../../shared/models/api_models.dart';
import '../../shared/theme/app_theme.dart';

class EnvironmentSelector extends StatelessWidget {
  const EnvironmentSelector({
    super.key,
    required this.environments,
    required this.selectedEnvironment,
    required this.onChanged,
    required this.onReload,
    required this.onEditEnvironment,
    this.onToggleTheme,
    this.isLoading = false,
  });

  final List<EnvironmentDto> environments;
  final String? selectedEnvironment;
  final ValueChanged<String?> onChanged;
  final VoidCallback onReload;
  final VoidCallback onEditEnvironment;
  final VoidCallback? onToggleTheme;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clay = context.clay;
    final isDark = theme.brightness == Brightness.dark;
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
              if (onToggleTheme != null)
                IconButton(
                  key: const Key('toggle-theme-button'),
                  tooltip: isDark
                      ? 'Switch to Light Mode'
                      : 'Switch to Dark Mode',
                  onPressed: onToggleTheme,
                  visualDensity: VisualDensity.compact,
                  iconSize: 17,
                  icon: Icon(
                    isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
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
            borderRadius: BorderRadius.circular(16),
            dropdownColor: clay.dropdownSurface,
            elevation: 6,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Row(
                  children: [
                    Icon(
                      Icons.layers_clear_outlined,
                      size: 15,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'No Environment',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              for (final env in environments)
                DropdownMenuItem<String?>(
                  value: env.name,
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppPalette.mint,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(env.name, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
            ],
            onChanged: isLoading ? null : onChanged,
          ),
        ],
      ),
    );
  }
}
