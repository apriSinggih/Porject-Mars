import 'package:flutter/material.dart';

import '../../shared/l10n/app_strings.dart';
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
    final clay = context.clay;
    final l10n = context.l10n;
    final isDark = theme.brightness == Brightness.dark;
    final names = environments.map((env) => env.name).toList();
    final effectiveSelection =
        selectedEnvironment != null && names.contains(selectedEnvironment)
        ? selectedEnvironment
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.layers_outlined,
                size: 14,
                color: clay.royalBlue,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.environmentHeader,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                key: const Key('edit-environment-button'),
                tooltip: effectiveSelection == null
                    ? l10n.createEnvironmentTooltip
                    : l10n.editEnvironmentTooltip,
                onPressed: isLoading ? null : onEditEnvironment,
                constraints: const BoxConstraints.tightFor(
                  width: 26,
                  height: 26,
                ),
                padding: EdgeInsets.zero,
                iconSize: 16,
                icon: Icon(
                  effectiveSelection == null
                      ? Icons.add_circle_outline
                      : Icons.tune,
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                key: const Key('reload-workspace-button'),
                tooltip: l10n.reloadWorkspaceTooltip,
                onPressed: isLoading ? null : onReload,
                constraints: const BoxConstraints.tightFor(
                  width: 26,
                  height: 26,
                ),
                padding: EdgeInsets.zero,
                iconSize: 17,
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
          const SizedBox(height: 4),
          Container(
            decoration: BoxDecoration(
              color: clay.panelElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.white.withValues(alpha: 0.65),
              ),
              boxShadow: [
                BoxShadow(
                  color: clay.neuLightShadow,
                  offset: const Offset(-3, -3),
                  blurRadius: 7,
                ),
                BoxShadow(
                  color: clay.clayShadow,
                  offset: const Offset(3, 3),
                  blurRadius: 8,
                ),
              ],
            ),
            child: DropdownButtonFormField<String?>(
              key: const Key('environment-dropdown'),
              initialValue: effectiveSelection,
              isExpanded: true,
              isDense: true,
              borderRadius: BorderRadius.circular(14),
              dropdownColor: clay.dropdownSurface,
              elevation: 6,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              decoration: const InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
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
                      Expanded(
                        child: Text(
                          l10n.noEnvironment,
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
                          decoration: BoxDecoration(
                            color: clay.royalBlue,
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
          ),
        ],
      ),
    );
  }
}
