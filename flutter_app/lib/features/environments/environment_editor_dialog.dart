import 'package:flutter/material.dart';

import '../../core/engine_client.dart';
import '../../shared/models/api_models.dart';
import '../../shared/theme/app_theme.dart';

class EnvironmentEditorDialog extends StatefulWidget {
  const EnvironmentEditorDialog({
    super.key,
    required this.initialEnvironment,
    required this.isNew,
    required this.onSave,
  });

  final EnvironmentDto initialEnvironment;
  final bool isNew;
  final Future<SaveEnvironmentResponseDto> Function(
    SaveEnvironmentPayloadDto payload,
  )
  onSave;

  @override
  State<EnvironmentEditorDialog> createState() =>
      _EnvironmentEditorDialogState();
}

class _EnvironmentEditorDialogState extends State<EnvironmentEditorDialog> {
  late final TextEditingController _nameController;
  late final List<({TextEditingController key, TextEditingController value})>
  _rows;
  late final Map<String, String> _initialVars;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialEnvironment.name,
    );
    _initialVars = Map<String, String>.from(
      widget.initialEnvironment.variables,
    );
    final keys = _initialVars.keys.toList()..sort();
    _rows = [
      for (final key in keys)
        (
          key: TextEditingController(text: key),
          value: TextEditingController(text: _initialVars[key] ?? ''),
        ),
    ];
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final row in _rows) {
      row.key.dispose();
      row.value.dispose();
    }
    super.dispose();
  }

  Map<String, String> _currentVariables() {
    final vars = <String, String>{};
    for (final row in _rows) {
      final key = row.key.text.trim();
      final value = row.value.text;
      if (key.isEmpty && value.isEmpty) continue;
      vars[key] = value;
    }
    return vars;
  }

  bool get _isDirty {
    if (_nameController.text.trim() != widget.initialEnvironment.name.trim()) {
      return true;
    }
    final current = _currentVariables();
    if (current.length != _initialVars.length) return true;
    for (final entry in current.entries) {
      if (!_initialVars.containsKey(entry.key) ||
          _initialVars[entry.key] != entry.value) {
        return true;
      }
    }
    return false;
  }

  void _addRow() {
    setState(() {
      _rows.add((key: TextEditingController(), value: TextEditingController()));
      _errorMessage = null;
    });
  }

  void _removeRow(int index) {
    setState(() {
      final removed = _rows.removeAt(index);
      removed.key.dispose();
      removed.value.dispose();
      _errorMessage = null;
    });
  }

  Future<void> _handleSave() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = 'Environment name is required.');
      return;
    }

    final variables = <String, String>{};
    for (final row in _rows) {
      final key = row.key.text.trim();
      final value = row.value.text;
      if (key.isEmpty && value.isEmpty) continue;
      if (key.isEmpty) {
        setState(
          () => _errorMessage = 'Variable key cannot be empty when value is set.',
        );
        return;
      }
      variables[key] = value;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final saved = await widget.onSave(
        SaveEnvironmentPayloadDto(
          name: name,
          schemaVersion: widget.initialEnvironment.schemaVersion.isEmpty
              ? '1'
              : widget.initialEnvironment.schemaVersion,
          variables: variables,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on EngineClientException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Failed to save environment: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dirty = _isDirty;

    return AlertDialog(
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.isNew ? 'New Environment' : 'Edit Environment',
            ),
          ),
          if (dirty)
            Container(
              key: const Key('env-dirty-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: context.clay.warningInk.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Unsaved',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.clay.warningInk,
                ),
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('env-name-input'),
              controller: _nameController,
              enabled: widget.isNew && !_isSaving,
              onChanged: (_) => setState(() => _errorMessage = null),
              decoration: InputDecoration(
                labelText: 'Environment Name',
                hintText: 'e.g. local, staging',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Variables',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  key: const Key('add-env-var-button'),
                  onPressed: _isSaving ? null : _addRow,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Variable'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: _rows.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'No variables defined yet.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: _rows.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final row = _rows[index];
                        return Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                key: Key('env-var-key-$index'),
                                controller: row.key,
                                enabled: !_isSaving,
                                onChanged: (_) =>
                                    setState(() => _errorMessage = null),
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: 'KEY',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                key: Key('env-var-value-$index'),
                                controller: row.value,
                                enabled: !_isSaving,
                                onChanged: (_) =>
                                    setState(() => _errorMessage = null),
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: 'value',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove variable',
                              onPressed: _isSaving
                                  ? null
                                  : () => _removeRow(index),
                              icon: const Icon(Icons.delete_outline, size: 18),
                            ),
                          ],
                        );
                      },
                    ),
            ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const Key('save-env-button'),
          onPressed: _isSaving || (!dirty && !widget.isNew)
              ? null
              : _handleSave,
          icon: _isSaving
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.colorScheme.onPrimary,
                  ),
                )
              : const Icon(Icons.save_outlined, size: 16),
          label: Text(_isSaving ? 'Saving...' : 'Save YAML'),
        ),
      ],
    );
  }
}
