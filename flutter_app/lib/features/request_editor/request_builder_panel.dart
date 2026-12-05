import 'dart:convert';

import 'package:flutter/material.dart';

import '../../shared/l10n/app_strings.dart';
import '../../shared/models/api_models.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/method_badge.dart';
import '../../shared/widgets/surface_panel.dart';
import 'request_draft.dart';

class RequestBuilderPanel extends StatefulWidget {
  const RequestBuilderPanel({
    super.key,
    required this.draft,
    required this.activeEnvironment,
    required this.isSending,
    required this.isDirty,
    required this.isSaving,
    required this.onChanged,
    required this.onSend,
    required this.onSave,
    this.onRename,
  });

  final RequestDraft draft;
  final String? activeEnvironment;
  final bool isSending;
  final bool isDirty;
  final bool isSaving;
  final ValueChanged<RequestDraft Function(RequestDraft)> onChanged;
  final VoidCallback onSend;
  final VoidCallback onSave;
  final VoidCallback? onRename;

  @override
  State<RequestBuilderPanel> createState() => _RequestBuilderPanelState();
}

class _RequestBuilderPanelState extends State<RequestBuilderPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final TextEditingController _urlController;
  late final TextEditingController _bodyController;
  late final TextEditingController _timeoutController;
  String? _jsonError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _urlController = TextEditingController(text: widget.draft.url);
    _bodyController = TextEditingController(text: widget.draft.bodyRaw);
    _timeoutController = TextEditingController(text: widget.draft.timeout);
  }

  @override
  void didUpdateWidget(covariant RequestBuilderPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_urlController.text != widget.draft.url) {
      _urlController.text = widget.draft.url;
    }
    if (_bodyController.text != widget.draft.bodyRaw) {
      _bodyController.text = widget.draft.bodyRaw;
      _jsonError = null;
    }
    if (_timeoutController.text != widget.draft.timeout) {
      _timeoutController.text = widget.draft.timeout;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlController.dispose();
    _bodyController.dispose();
    _timeoutController.dispose();
    super.dispose();
  }

  void _updateKeyValueRow(
    List<KeyValueDto> Function(RequestDraft) select,
    int index,
    KeyValueDto updated,
    RequestDraft Function(RequestDraft, List<KeyValueDto>) apply,
  ) {
    widget.onChanged((draft) {
      final next = List<KeyValueDto>.from(select(draft));
      next[index] = updated;
      return apply(draft, next);
    });
  }

  void _removeKeyValueRow(
    List<KeyValueDto> Function(RequestDraft) select,
    int index,
    RequestDraft Function(RequestDraft, List<KeyValueDto>) apply,
  ) {
    widget.onChanged((draft) {
      final next = List<KeyValueDto>.from(select(draft))..removeAt(index);
      return apply(draft, next);
    });
  }

  void _addKeyValueRow(
    List<KeyValueDto> Function(RequestDraft) select,
    RequestDraft Function(RequestDraft, List<KeyValueDto>) apply,
  ) {
    widget.onChanged(
      (draft) =>
          apply(draft, [...select(draft), const KeyValueDto(key: '', value: '')]),
    );
  }

  void _onBodyModeChanged(RequestBodyMode mode) {
    setState(() => _jsonError = null);
    widget.onChanged((draft) {
      var nextHeaders = draft.headers;
      if (mode == RequestBodyMode.json || mode == RequestBodyMode.text) {
        final hasContentType = nextHeaders.any(
          (header) =>
              header.enabled &&
              header.key.trim().toLowerCase() == 'content-type',
        );
        if (!hasContentType) {
          nextHeaders = [
            ...nextHeaders,
            KeyValueDto(
              key: 'Content-Type',
              value: mode == RequestBodyMode.json
                  ? 'application/json'
                  : 'text/plain',
            ),
          ];
        }
      }
      return draft.copyWith(bodyMode: mode, headers: nextHeaders);
    });
  }

  void _formatJsonBody() {
    final raw = _bodyController.text.trim();
    if (raw.isEmpty) {
      setState(() => _jsonError = null);
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      final formatted = const JsonEncoder.withIndent('  ').convert(decoded);
      _bodyController.text = formatted;
      setState(() => _jsonError = null);
      widget.onChanged((draft) => draft.copyWith(bodyRaw: formatted));
    } on FormatException catch (error) {
      setState(() => _jsonError = 'Invalid JSON: ${error.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final draft = widget.draft;
    final urlVariables = draft.urlVariables;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compactHeight = constraints.maxHeight < 290;
        final tabSection = TabBarView(
          controller: _tabController,
          children: [
            _KeyValueEditorTab(
              rows: draft.params,
              emptyMessage: l10n.noQueryParams,
              addLabel: l10n.addParamButton,
              keyHint: l10n.paramKeyHint,
              valueHint: l10n.paramValueHint,
              rowKeyPrefix: 'param',
              onAdd: () => _addKeyValueRow(
                (d) => d.params,
                (d, next) => d.copyWith(params: next),
              ),
              onUpdate: (index, item) => _updateKeyValueRow(
                (d) => d.params,
                index,
                item,
                (d, next) => d.copyWith(params: next),
              ),
              onRemove: (index) => _removeKeyValueRow(
                (d) => d.params,
                index,
                (d, next) => d.copyWith(params: next),
              ),
            ),
            _KeyValueEditorTab(
              rows: draft.headers,
              emptyMessage: l10n.noCustomHeaders,
              addLabel: l10n.addHeaderButton,
              keyHint: l10n.headerNameHint,
              valueHint: l10n.headerValueHint,
              rowKeyPrefix: 'header',
              onAdd: () => _addKeyValueRow(
                (d) => d.headers,
                (d, next) => d.copyWith(headers: next),
              ),
              onUpdate: (index, item) => _updateKeyValueRow(
                (d) => d.headers,
                index,
                item,
                (d, next) => d.copyWith(headers: next),
              ),
              onRemove: (index) => _removeKeyValueRow(
                (d) => d.headers,
                index,
                (d, next) => d.copyWith(headers: next),
              ),
            ),
            _buildBodyTab(context),
            _buildOptionsTab(context),
          ],
        );

        final clay = context.clay;
        final isDark = theme.brightness == Brightness.dark;
        final content = Column(
          mainAxisSize: compactHeight ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  draft.name != null &&
                                          draft.name!.trim().isNotEmpty
                                      ? draft.name!
                                      : l10n.untitledRequest,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                              if (widget.onRename != null) ...[
                                const SizedBox(width: 4),
                                IconButton(
                                  key: const Key('rename-request-header-button'),
                                  tooltip: l10n.renameRequestTooltip,
                                  onPressed:
                                      widget.isSending ? null : widget.onRename,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 28,
                                    height: 28,
                                  ),
                                  padding: EdgeInsets.zero,
                                  iconSize: 16,
                                  icon: Icon(
                                    Icons.drive_file_rename_outline,
                                    size: 16,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              if (draft.id != null && draft.id!.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: clay.panelInset,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    draft.id!,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontFamily: 'monospace',
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                              if (widget.isDirty) ...[
                                const SizedBox(width: 8),
                                Container(
                                  key: const Key('request-dirty-badge'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: clay.nitroOrange.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: clay.nitroOrange.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 7,
                                        color: clay.nitroOrange,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        l10n.unsavedBadge,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: clay.nitroOrange,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        NeuButton(
                          key: const Key('save-request-button'),
                          borderRadius: 10,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          onPressed:
                              widget.isSaving ||
                                  draft.url.trim().isEmpty ||
                                  !widget.isDirty
                              ? null
                              : widget.onSave,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.isSaving)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                const Icon(Icons.save_outlined, size: 15),
                              const SizedBox(width: 6),
                              Text(
                                widget.isSaving
                                    ? l10n.savingButton
                                    : l10n.saveButton,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 112,
                        height: 44,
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
                        child: Center(
                          child: DropdownButtonFormField<String>(
                            key: const Key('method-dropdown'),
                            initialValue: draft.method,
                            isExpanded: true,
                            isDense: true,
                            borderRadius: BorderRadius.circular(14),
                            dropdownColor: clay.dropdownSurface,
                            elevation: 6,
                            icon: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 19,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            decoration: const InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                            items: [
                              for (final method in kSupportedHttpMethods)
                                DropdownMenuItem<String>(
                                  value: method,
                                  child: Text(
                                    method,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w800,
                                      color: httpMethodColor(
                                        method,
                                        theme.colorScheme,
                                        clay: clay,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                            onChanged: widget.isSending
                                ? null
                                : (value) {
                                    if (value != null) {
                                      widget.onChanged(
                                        (d) => d.copyWith(method: value),
                                      );
                                    }
                                  },
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: NeuInsetBox(
                          borderRadius: 12,
                          height: 44,
                          child: Center(
                            child: TextField(
                              key: const Key('url-input'),
                              controller: _urlController,
                              enabled: !widget.isSending,
                              onSubmitted: (_) => widget.onSend(),
                              onChanged: (value) =>
                                  widget.onChanged((d) => d.copyWith(url: value)),
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13.5,
                              ),
                              decoration: InputDecoration(
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                hintText: l10n.urlHint,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                suffixIcon: Tooltip(
                                  message: l10n.varPlaceholderTooltip,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 7,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: clay.royalBlue.withValues(
                                          alpha: isDark ? 0.22 : 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '{{VAR}}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              fontFamily: 'monospace',
                                              fontWeight: FontWeight.w700,
                                              fontSize: 10.5,
                                              color: urlVariables.isNotEmpty
                                                  ? clay.royalBlue
                                                  : theme.colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      NeuButton(
                        key: const Key('send-button'),
                        height: 44,
                        borderRadius: 12,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        isPrimaryNitro: true,
                        onPressed: widget.isSending || draft.url.trim().isEmpty
                            ? null
                            : widget.onSend,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.isSending) ...[
                              const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              widget.isSending
                                  ? l10n.sendingButton
                                  : l10n.sendButton,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            if (!widget.isSending) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.play_arrow_rounded,
                                size: 17,
                                color: Colors.white,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _VariableHintBar(
                    variables: urlVariables,
                    activeEnvironment: widget.activeEnvironment,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TabBar(
                controller: _tabController,
                tabAlignment: TabAlignment.start,
                isScrollable: true,
                indicator: UnderlineTabIndicator(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(
                    color: clay.nitroOrange,
                    width: 3,
                  ),
                ),
                tabs: [
                  Tab(
                    text: draft.activeParamCount > 0
                        ? '${l10n.paramsTab} (${draft.activeParamCount})'
                        : l10n.paramsTab,
                  ),
                  Tab(
                    text: draft.activeHeaderCount > 0
                        ? '${l10n.headersTab} (${draft.activeHeaderCount})'
                        : l10n.headersTab,
                  ),
                  Tab(
                    text: draft.bodyMode == RequestBodyMode.none
                        ? l10n.bodyTab
                        : '${l10n.bodyTab} (${draft.bodyMode.name})',
                  ),
                  Tab(text: l10n.optionsTab),
                ],
              ),
            ),
            if (compactHeight)
              SizedBox(height: 180, child: tabSection)
            else
              Expanded(child: tabSection),
          ],
        );

        if (compactHeight) {
          return SingleChildScrollView(child: content);
        }
        return content;
      },
    );
  }

  Widget _buildBodyTab(BuildContext context) {
    final theme = Theme.of(context);
    final mode = widget.draft.bodyMode;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SegmentedButton<RequestBodyMode>(
                key: const Key('body-mode-selector'),
                segments: const [
                  ButtonSegment(
                    value: RequestBodyMode.none,
                    label: Text('none'),
                  ),
                  ButtonSegment(
                    value: RequestBodyMode.text,
                    label: Text('text'),
                  ),
                  ButtonSegment(
                    value: RequestBodyMode.json,
                    label: Text('json'),
                  ),
                ],
                selected: {mode},
                onSelectionChanged: (selection) =>
                    _onBodyModeChanged(selection.first),
              ),
              const Spacer(),
              if (mode == RequestBodyMode.json)
                NeuButton(
                  key: const Key('format-json-button'),
                  borderRadius: 10,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  onPressed: _formatJsonBody,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_fix_high, size: 15),
                      SizedBox(width: 6),
                      Text('Format JSON'),
                    ],
                  ),
                ),
            ],
          ),
          if (_jsonError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _jsonError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: mode == RequestBodyMode.none
                ? Center(
                    child: Text(
                      'This request does not send a body.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : NeuInsetBox(
                    borderRadius: 12,
                    padding: const EdgeInsets.all(10),
                    child: TextField(
                      key: const Key('body-raw-input'),
                      controller: _bodyController,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      onChanged: (value) {
                        if (_jsonError != null) {
                          setState(() => _jsonError = null);
                        }
                        widget.onChanged((d) => d.copyWith(bodyRaw: value));
                      },
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: mode == RequestBodyMode.json
                            ? '{\n  "key": "value"\n}'
                            : 'Enter plain text request body...',
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionsTab(BuildContext context) {
    final draft = widget.draft;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: NeuInsetBox(
            borderRadius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: TextField(
              key: const Key('options-timeout-input'),
              controller: _timeoutController,
              onChanged: (value) =>
                  widget.onChanged((d) => d.copyWith(timeout: value)),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13.5),
              decoration: const InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                labelText: 'Request Timeout',
                hintText: 'e.g. 5s, 1500ms',
                helperText:
                    'Uses Go duration syntax (ms, s, m). Leave empty for default.',
                contentPadding: EdgeInsets.symmetric(vertical: 4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          key: const Key('options-follow-redirects-switch'),
          dense: true,
          visualDensity: VisualDensity.compact,
          contentPadding: EdgeInsets.zero,
          title: const Text('Follow Redirects'),
          subtitle: const Text(
            'Automatically follow HTTP 3xx redirect responses.',
          ),
          value: draft.followRedirects,
          onChanged: (value) =>
              widget.onChanged((d) => d.copyWith(followRedirects: value)),
        ),
        SwitchListTile(
          key: const Key('options-skip-tls-switch'),
          dense: true,
          visualDensity: VisualDensity.compact,
          contentPadding: EdgeInsets.zero,
          title: const Text('Skip TLS Verification'),
          subtitle: const Text(
            'Allow self-signed or untrusted TLS certificates (for local testing only).',
          ),
          value: draft.insecureSkipVerify,
          onChanged: (value) =>
              widget.onChanged((d) => d.copyWith(insecureSkipVerify: value)),
        ),
      ],
    );
  }
}

class _VariableHintBar extends StatelessWidget {
  const _VariableHintBar({
    required this.variables,
    required this.activeEnvironment,
  });

  final List<String> variables;
  final String? activeEnvironment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (variables.isEmpty) {
      return Text(
        activeEnvironment == null
            ? 'Tip: Wrap placeholders in {{VAR}} and choose an environment on the left.'
            : 'Active environment: $activeEnvironment — use {{VAR}} in URL, params, headers, or body.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    final missingEnv = activeEnvironment == null;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(
          missingEnv ? Icons.warning_amber_rounded : Icons.data_object,
          size: 15,
          color: missingEnv
              ? theme.colorScheme.error
              : theme.colorScheme.primary,
        ),
        Text(
          missingEnv
              ? 'Variables detected (select an environment):'
              : 'Variables ($activeEnvironment):',
          style: theme.textTheme.bodySmall?.copyWith(
            color: missingEnv
                ? theme.colorScheme.error
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        for (final variable in variables)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: missingEnv
                  ? theme.colorScheme.errorContainer
                  : theme.colorScheme.primaryContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              '{{$variable}}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                color: missingEnv
                    ? theme.colorScheme.onErrorContainer
                    : theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
      ],
    );
  }
}

class _KeyValueEditorTab extends StatefulWidget {
  const _KeyValueEditorTab({
    required this.rows,
    required this.emptyMessage,
    required this.addLabel,
    required this.keyHint,
    required this.valueHint,
    required this.rowKeyPrefix,
    required this.onAdd,
    required this.onUpdate,
    required this.onRemove,
  });

  final List<KeyValueDto> rows;
  final String emptyMessage;
  final String addLabel;
  final String keyHint;
  final String valueHint;
  final String rowKeyPrefix;
  final VoidCallback onAdd;
  final void Function(int index, KeyValueDto updated) onUpdate;
  final void Function(int index) onRemove;

  @override
  State<_KeyValueEditorTab> createState() => _KeyValueEditorTabState();
}

class _KeyValueEditorTabState extends State<_KeyValueEditorTab> {
  final List<({TextEditingController key, TextEditingController value})>
  _controllers = [];

  @override
  void initState() {
    super.initState();
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant _KeyValueEditorTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncControllers();
  }

  void _syncControllers() {
    while (_controllers.length < widget.rows.length) {
      final index = _controllers.length;
      _controllers.add((
        key: TextEditingController(text: widget.rows[index].key),
        value: TextEditingController(text: widget.rows[index].value),
      ));
    }
    while (_controllers.length > widget.rows.length) {
      final removed = _controllers.removeLast();
      removed.key.dispose();
      removed.value.dispose();
    }
    for (var i = 0; i < widget.rows.length; i++) {
      if (_controllers[i].key.text != widget.rows[i].key) {
        _controllers[i].key.text = widget.rows[i].key;
      }
      if (_controllers[i].value.text != widget.rows[i].value) {
        _controllers[i].value.text = widget.rows[i].value;
      }
    }
  }

  @override
  void dispose() {
    for (final pair in _controllers) {
      pair.key.dispose();
      pair.value.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NeuButton(
                key: Key('add-${widget.rowKeyPrefix}-button'),
                borderRadius: 10,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                onPressed: widget.onAdd,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add, size: 15),
                    const SizedBox(width: 5),
                    Text(widget.addLabel),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: widget.rows.isEmpty
                ? Center(
                    child: Text(
                      widget.emptyMessage,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: widget.rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final row = widget.rows[index];
                      final controllers = _controllers[index];
                      return Row(
                        children: [
                          Checkbox(
                            value: row.enabled,
                            onChanged: (checked) => widget.onUpdate(
                              index,
                              row.copyWith(enabled: checked ?? true),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            flex: 2,
                            child: NeuInsetBox(
                              borderRadius: 10,
                              child: TextField(
                                key: Key('${widget.rowKeyPrefix}-key-$index'),
                                controller: controllers.key,
                                onChanged: (value) => widget.onUpdate(
                                  index,
                                  row.copyWith(key: value),
                                ),
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  hintText: widget.keyHint,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: NeuInsetBox(
                              borderRadius: 10,
                              child: TextField(
                                key: Key('${widget.rowKeyPrefix}-value-$index'),
                                controller: controllers.value,
                                onChanged: (value) => widget.onUpdate(
                                  index,
                                  row.copyWith(value: value),
                                ),
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  hintText: widget.valueHint,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Remove row',
                            onPressed: () => widget.onRemove(index),
                            icon: const Icon(Icons.delete_outline, size: 18),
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
