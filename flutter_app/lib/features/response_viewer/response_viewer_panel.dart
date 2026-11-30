import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/engine_client.dart';
import '../../shared/l10n/app_strings.dart';
import '../../shared/models/api_models.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/surface_panel.dart';

class ResponseViewerPanel extends StatefulWidget {
  const ResponseViewerPanel({
    super.key,
    required this.response,
    required this.isLoading,
    required this.error,
    this.isEngineRecovering = false,
    this.onRetry,
    this.onRestartEngine,
    this.prettyPrintLimitBytes = 256 * 1024,
    this.previewLimitBytes = 512 * 1024,
  });

  final ResponseDto? response;
  final bool isLoading;
  final EngineClientException? error;
  final bool isEngineRecovering;
  final VoidCallback? onRetry;
  final VoidCallback? onRestartEngine;
  final int prettyPrintLimitBytes;
  final int previewLimitBytes;

  @override
  State<ResponseViewerPanel> createState() => _ResponseViewerPanelState();
}

class _ResponseViewerPanelState extends State<ResponseViewerPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  bool _preferFormatted = true;
  bool _forcePrettyPrint = false;
  bool _showFullBody = false;

  String? _cachedFormattedJson;
  bool _isJsonBody = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _recomputeBodyCache(resetOverrides: true);
  }

  @override
  void didUpdateWidget(covariant ResponseViewerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.response != widget.response ||
        oldWidget.prettyPrintLimitBytes != widget.prettyPrintLimitBytes ||
        oldWidget.previewLimitBytes != widget.previewLimitBytes) {
      _recomputeBodyCache(resetOverrides: true);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int _effectiveBodySize(ResponseDto response) {
    return response.bodySizeBytes > 0
        ? response.bodySizeBytes
        : response.body.length;
  }

  void _recomputeBodyCache({required bool resetOverrides}) {
    if (resetOverrides) {
      _forcePrettyPrint = false;
      _showFullBody = false;
    }

    final response = widget.response;
    if (response == null) {
      _cachedFormattedJson = null;
      _isJsonBody = false;
      return;
    }

    final size = _effectiveBodySize(response);
    final tooLargeForAutoFormat = size > widget.prettyPrintLimitBytes;

    if (tooLargeForAutoFormat && !_forcePrettyPrint) {
      _cachedFormattedJson = null;
      _isJsonBody = _looksLikeJson(response.body);
      if (resetOverrides) {
        _preferFormatted = false;
      }
      return;
    }

    final formatted = _tryFormatJson(response.body);
    _cachedFormattedJson = formatted;
    _isJsonBody = formatted != null;
    if (resetOverrides) {
      _preferFormatted = _isJsonBody;
    }
  }

  bool _looksLikeJson(String raw) {
    final trimmed = raw.trimLeft();
    return trimmed.startsWith('{') || trimmed.startsWith('[');
  }

  Future<void> _copyToClipboard(String text, String confirmation) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(confirmation),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _buildSummaryText(ResponseDto response) {
    final m = response.timingMetrics;
    final statusLabel = response.statusText.isEmpty
        ? '${response.status}'
        : '${response.status} ${response.statusText}';
    return 'Status: $statusLabel\n'
        'Size: ${_formatBytes(_effectiveBodySize(response))}\n'
        'Timing: Total ${_formatMs(m.totalMs)} '
        '(DNS ${_formatMs(m.dnsLookupMs)}, '
        'TCP ${_formatMs(m.tcpConnectionMs)}, '
        'TLS ${_formatMs(m.tlsHandshakeMs)}, '
        'TTFB ${_formatMs(m.ttfbMs)}, '
        'Transfer ${_formatMs(m.contentTransferMs)})';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (widget.isLoading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(key: Key('response-loading-indicator')),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(
                      'Executing request via Go engine...',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (widget.isEngineRecovering) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(
            key: Key('engine-recovering-indicator'),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sync,
                      size: 32,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Local Go engine is recovering...',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Please wait a moment before sending requests.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (widget.error != null) {
      final feedback = _describeError(widget.error!);
      return Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Card(
              key: const Key('response-error-card'),
              color: theme.colorScheme.errorContainer.withValues(alpha: 0.72),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: theme.colorScheme.error.withValues(alpha: 0.35),
                ),
              ),
              margin: const EdgeInsets.all(20),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          key: const Key('error-category-badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.error.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            feedback.category,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            feedback.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      feedback.actionHint,
                      key: const Key('error-action-hint'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: SelectableText(
                        widget.error!.message,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (widget.onRetry != null ||
                        (feedback.suggestRestartEngine &&
                            widget.onRestartEngine != null)) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (widget.onRetry != null)
                            FilledButton.tonalIcon(
                              key: const Key('error-retry-button'),
                              onPressed: widget.onRetry,
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Retry Request'),
                            ),
                          if (feedback.suggestRestartEngine &&
                              widget.onRestartEngine != null)
                            OutlinedButton.icon(
                              key: const Key('error-restart-engine-button'),
                              onPressed: widget.onRestartEngine,
                              icon: const Icon(Icons.restart_alt, size: 16),
                              label: const Text('Restart Engine'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final response = widget.response;
    final l10n = context.l10n;
    if (response == null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bolt_outlined,
                size: 36,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.emptyResponsePrompt,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final headerCount = response.headers.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );
    final bodySize = _effectiveBodySize(response);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compactHeight = constraints.maxHeight < 290;
        final tabSection = TabBarView(
          controller: _tabController,
          children: [
            _buildBodyTab(context, response),
            _buildHeadersTab(context, response.headers),
          ],
        );

        final content = Column(
          mainAxisSize: compactHeight ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _StatusBadge(
                          status: response.status,
                          statusText: response.statusText,
                        ),
                        _MetricSummaryChip(
                          icon: Icons.timer_outlined,
                          label: l10n.totalLabel,
                          value: _formatMs(response.timingMetrics.totalMs),
                        ),
                        _MetricSummaryChip(
                          icon: Icons.data_usage_outlined,
                          label: l10n.sizeLabel,
                          value: _formatBytes(bodySize),
                        ),
                      ],
                    ),
                  ),
                  NeuButton(
                    key: const Key('copy-response-summary-button'),
                    borderRadius: 10,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    onPressed: () => _copyToClipboard(
                      _buildSummaryText(response),
                      l10n.summaryCopiedMessage,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.copy_all_outlined, size: 15),
                        const SizedBox(width: 6),
                        Text(l10n.copySummaryButton),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _TimingBreakdownBar(metrics: response.timingMetrics),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TabBar(
                controller: _tabController,
                tabAlignment: TabAlignment.start,
                isScrollable: true,
                indicator: UnderlineTabIndicator(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(
                    color: context.clay.royalBlue,
                    width: 3,
                  ),
                ),
                tabs: [
                  Tab(text: l10n.responseBodyTab),
                  Tab(text: '${l10n.responseHeadersTab} ($headerCount)'),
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

  Widget _buildBodyTab(BuildContext context, ResponseDto response) {
    final theme = Theme.of(context);
    final rawBody = response.body;
    final bodySize = _effectiveBodySize(response);
    final isLargeForPretty = bodySize > widget.prettyPrintLimitBytes;
    final isLargeForPreview = rawBody.length > widget.previewLimitBytes;

    final fullDisplayText =
        _preferFormatted && _cachedFormattedJson != null
        ? _cachedFormattedJson!
        : rawBody;
    final isTruncated =
        !_showFullBody && fullDisplayText.length > widget.previewLimitBytes;
    final visibleText = isTruncated
        ? fullDisplayText.substring(0, widget.previewLimitBytes)
        : fullDisplayText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<bool>(
                    key: const Key('response-body-format-toggle'),
                    segments: [
                      ButtonSegment(
                        value: true,
                        enabled: _cachedFormattedJson != null || _isJsonBody,
                        label: const Text('Pretty JSON'),
                      ),
                      const ButtonSegment(value: false, label: Text('Raw')),
                    ],
                    selected: {_preferFormatted && _cachedFormattedJson != null},
                    onSelectionChanged: (selection) {
                      final wantPretty = selection.first;
                      setState(() {
                        if (wantPretty &&
                            _cachedFormattedJson == null &&
                            isLargeForPretty) {
                          _forcePrettyPrint = true;
                          _recomputeBodyCache(resetOverrides: false);
                        }
                        _preferFormatted = wantPretty;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      _isJsonBody ? 'JSON' : 'TEXT',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              NeuButton(
                key: const Key('copy-response-body-button'),
                borderRadius: 10,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                onPressed: fullDisplayText.isEmpty
                    ? null
                    : () => _copyToClipboard(
                        fullDisplayText,
                        'Response body copied to clipboard',
                      ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.copy, size: 14),
                    const SizedBox(width: 6),
                    Text(isTruncated ? 'Copy Full Body' : 'Copy Body'),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (isTruncated || (isLargeForPretty && !_forcePrettyPrint && _isJsonBody))
          _LargeResponseBanner(
            key: const Key('large-response-warning'),
            bodySizeBytes: bodySize,
            previewLimitBytes: widget.previewLimitBytes,
            isTruncated: isTruncated,
            prettyPrintSkipped:
                isLargeForPretty && !_forcePrettyPrint && _isJsonBody,
            onShowFull: isTruncated
                ? () => setState(() => _showFullBody = true)
                : null,
            onFormatAnyway:
                isLargeForPretty && !_forcePrettyPrint && _isJsonBody
                ? () => setState(() {
                    _forcePrettyPrint = true;
                    _recomputeBodyCache(resetOverrides: false);
                    _preferFormatted = _cachedFormattedJson != null;
                  })
                : null,
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: NeuInsetBox(
              borderRadius: 14,
              padding: const EdgeInsets.all(14),
              child: visibleText.isEmpty
                  ? Center(
                      child: Text(
                        '(empty response body)',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SelectableText(
                            visibleText,
                            key: const Key('response-body-text'),
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              height: 1.5,
                              color: theme.brightness == Brightness.dark
                                  ? (_isJsonBody
                                        ? const Color(0xFF7EE787)
                                        : const Color(0xFFE6EDF3))
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          if (isTruncated && isLargeForPreview)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                '… truncated (${_formatBytes(fullDisplayText.length - visibleText.length)} more)',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontFamily: 'monospace',
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeadersTab(
    BuildContext context,
    Map<String, List<String>> headers,
  ) {
    final theme = Theme.of(context);
    if (headers.isEmpty) {
      return Center(
        child: Text(
          'No response headers.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final entries = <MapEntry<String, String>>[];
    final keys = headers.keys.toList()..sort();
    for (final key in keys) {
      for (final value in headers[key]!) {
        entries.add(MapEntry(key, value));
      }
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: SelectableText(
                  entry.key,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: SelectableText(
                  entry.value,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String? _tryFormatJson(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } on FormatException {
      return null;
    }
  }

  _ErrorFeedback _describeError(EngineClientException error) {
    return switch (error.errorCode) {
      'connection_refused' => const _ErrorFeedback(
        category: 'NETWORK ERROR',
        title: 'Connection Refused',
        actionHint:
            'Target server refused the connection. Verify that the service is running and listening on the expected port.',
      ),
      'request_timeout' => const _ErrorFeedback(
        category: 'TIMEOUT',
        title: 'Request Timed Out',
        actionHint:
            'The target server did not respond in time. Try increasing the timeout in the Options tab or check server health.',
      ),
      'invalid_url' => const _ErrorFeedback(
        category: 'INVALID REQUEST',
        title: 'Invalid Request URL',
        actionHint:
            'Ensure the URL includes http:// or https:// and that any {{VAR}} placeholders are defined in the active environment.',
      ),
      'invalid_timeout' => const _ErrorFeedback(
        category: 'INVALID REQUEST',
        title: 'Invalid Timeout Format',
        actionHint:
            'Use a valid Go duration in Options (for example: 500ms, 5s, or 1m).',
      ),
      'dns_lookup_failed' => const _ErrorFeedback(
        category: 'NETWORK ERROR',
        title: 'DNS Lookup Failed',
        actionHint:
            'Could not resolve the hostname. Check the URL spelling and your network connection.',
      ),
      'tls_error' => const _ErrorFeedback(
        category: 'TLS ERROR',
        title: 'TLS / Certificate Error',
        actionHint:
            'TLS handshake failed. For local self-signed certificates, enable "Skip TLS Verification" in the Options tab.',
      ),
      'environment_not_found' => const _ErrorFeedback(
        category: 'INVALID REQUEST',
        title: 'Environment Not Found',
        actionHint:
            'Select a valid environment from the left panel or reload the workspace.',
      ),
      'workspace_unavailable' => const _ErrorFeedback(
        category: 'ENGINE ERROR',
        title: 'Workspace Unavailable',
        actionHint:
            'Reload the workspace or verify that collection.yaml is readable.',
        suggestRestartEngine: true,
      ),
      _ => switch (error.type) {
        EngineErrorType.network => const _ErrorFeedback(
          category: 'ENGINE RECOVERING',
          title: 'Local Go Engine Unreachable',
          actionHint:
              'Could not reach the local Go sidecar. Wait if it is recovering, retry the request, or restart the engine.',
          suggestRestartEngine: true,
        ),
        EngineErrorType.timeout => const _ErrorFeedback(
          category: 'TIMEOUT',
          title: 'Request Timed Out',
          actionHint:
              'No response was received before the timeout deadline. Increase the timeout or retry.',
        ),
        EngineErrorType.unauthorized => const _ErrorFeedback(
          category: 'AUTH ERROR',
          title: 'Engine Session Expired',
          actionHint:
              'The local session token was rejected. Restart the Go engine to establish a fresh session.',
          suggestRestartEngine: true,
        ),
        EngineErrorType.clientError => _ErrorFeedback(
          category: 'INVALID REQUEST',
          title: 'Request Rejected (${error.statusCode ?? 400})',
          actionHint:
              'Review your request URL, headers, body, and selected environment before retrying.',
        ),
        EngineErrorType.serverError => _ErrorFeedback(
          category: 'EXECUTION ERROR',
          title: 'Request Execution Failed',
          actionHint:
              'The request could not be completed due to a network or engine error. Check the details below and retry.',
        ),
        EngineErrorType.invalidResponse => const _ErrorFeedback(
          category: 'ENGINE ERROR',
          title: 'Unexpected Engine Response',
          actionHint:
              'The local engine returned an unreadable payload. Try retrying or restarting the engine.',
          suggestRestartEngine: true,
        ),
      },
    };
  }
}

class _ErrorFeedback {
  const _ErrorFeedback({
    required this.category,
    required this.title,
    required this.actionHint,
    this.suggestRestartEngine = false,
  });

  final String category;
  final String title;
  final String actionHint;
  final bool suggestRestartEngine;
}

class _LargeResponseBanner extends StatelessWidget {
  const _LargeResponseBanner({
    super.key,
    required this.bodySizeBytes,
    required this.previewLimitBytes,
    required this.isTruncated,
    required this.prettyPrintSkipped,
    this.onShowFull,
    this.onFormatAnyway,
  });

  final int bodySizeBytes;
  final int previewLimitBytes;
  final bool isTruncated;
  final bool prettyPrintSkipped;
  final VoidCallback? onShowFull;
  final VoidCallback? onFormatAnyway;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parts = <String>[
      if (isTruncated)
        'Large response (${_formatBytes(bodySizeBytes)}) — showing first ${_formatBytes(previewLimitBytes)} to keep UI responsive.',
      if (prettyPrintSkipped)
        'Auto JSON pretty-print paused for large payload.',
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppPalette.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppPalette.warning.withValues(alpha: 0.35),
        ),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: AppPalette.warning,
          ),
          Text(
            parts.join(' '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (onFormatAnyway != null)
            TextButton(
              key: const Key('format-large-json-button'),
              onPressed: onFormatAnyway,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: const Text('Format Anyway'),
            ),
          if (onShowFull != null)
            TextButton(
              key: const Key('show-full-body-button'),
              onPressed: onShowFull,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: const Text('Show Full Body'),
            ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.statusText});

  final int status;
  final String statusText;

  @override
  Widget build(BuildContext context) {
    final clay = context.clay;
    final color = switch (status) {
      >= 200 && < 300 => clay.successInk,
      >= 300 && < 400 => clay.infoInk,
      >= 400 && < 500 => clay.warningInk,
      _ => Theme.of(context).colorScheme.error,
    };

    final label = statusText.isEmpty ? '$status' : '$status $statusText';
    return Container(
      key: const Key('response-status-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontFamily: 'monospace',
          fontSize: 12.5,
        ),
      ),
    );
  }
}

class _MetricSummaryChip extends StatelessWidget {
  const _MetricSummaryChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clay = context.clay;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: clay.panelInset,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            '$label: ',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.labelSmall?.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimingBreakdownBar extends StatelessWidget {
  const _TimingBreakdownBar({required this.metrics});

  final TimingMetricsDto metrics;

  static const _dnsColor = AppPalette.royalBlue;
  static const _tcpColor = Color(0xFF6366F1);
  static const _tlsColor = Color(0xFFEC4899);
  static const _waitColor = AppPalette.nitroOrange;
  static const _transferColor = Color(0xFF16A34A);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final waitMs = (metrics.ttfbMs -
            metrics.dnsLookupMs -
            metrics.tcpConnectionMs -
            metrics.tlsHandshakeMs)
        .clamp(0.0, double.infinity);

    final segments = [
      (label: 'DNS', ms: metrics.dnsLookupMs, color: _dnsColor),
      (label: 'TCP', ms: metrics.tcpConnectionMs, color: _tcpColor),
      (label: 'TLS', ms: metrics.tlsHandshakeMs, color: _tlsColor),
      (label: 'Wait', ms: waitMs, color: _waitColor),
      (label: 'Transfer', ms: metrics.contentTransferMs, color: _transferColor),
    ].where((s) => s.ms > 0).toList();

    final clay = context.clay;
    return Container(
      key: const Key('timing-breakdown-bar'),
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: clay.panelElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.white.withValues(alpha: 0.65),
        ),
        boxShadow: [
          BoxShadow(
            color: clay.neuLightShadow,
            offset: const Offset(-4, -4),
            blurRadius: 10,
          ),
          BoxShadow(
            color: clay.clayShadow,
            offset: const Offset(4, 4),
            blurRadius: 12,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (segments.isNotEmpty) ...[
            SizedBox(
              key: const Key('timing-visual-bar'),
              height: 8,
              child: Row(
                children: [
                  for (var i = 0; i < segments.length; i++)
                    Expanded(
                      flex: (segments[i].ms * 100).round().clamp(1, 1000000),
                      child: Tooltip(
                        message:
                            '${segments[i].label}: ${_formatMs(segments[i].ms)}',
                        child: Container(
                          margin: EdgeInsets.only(
                            right: i == segments.length - 1 ? 0 : 2,
                          ),
                          decoration: BoxDecoration(
                            color: segments[i].color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _TimingPhaseItem(
                label: 'DNS',
                value: _formatMs(metrics.dnsLookupMs),
                color: _dnsColor,
              ),
              _TimingPhaseItem(
                label: 'TCP',
                value: _formatMs(metrics.tcpConnectionMs),
                color: _tcpColor,
              ),
              _TimingPhaseItem(
                label: 'TLS',
                value: _formatMs(metrics.tlsHandshakeMs),
                color: _tlsColor,
              ),
              _TimingPhaseItem(
                label: 'TTFB',
                value: _formatMs(metrics.ttfbMs),
                color: _waitColor,
              ),
              _TimingPhaseItem(
                label: 'Transfer',
                value: _formatMs(metrics.contentTransferMs),
                color: _transferColor,
              ),
              _TimingPhaseItem(
                label: 'Total',
                value: _formatMs(metrics.totalMs),
                emphasize: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimingPhaseItem extends StatelessWidget {
  const _TimingPhaseItem({
    required this.label,
    required this.value,
    this.color,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelColor = emphasize
        ? theme.colorScheme.onSurface
        : (color ?? theme.colorScheme.onSurfaceVariant);
    final valueColor = emphasize
        ? theme.colorScheme.onSurface
        : (color ?? theme.colorScheme.onSurface);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (color != null) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
        ],
        Text(
          '$label ',
          style: theme.textTheme.labelSmall?.copyWith(
            color: labelColor,
            fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.labelSmall?.copyWith(
            fontFamily: 'monospace',
            fontWeight: emphasize ? FontWeight.w800 : FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

String _formatMs(double ms) {
  if (ms == 0) return '0 ms';
  if (ms < 1) return '${ms.toStringAsFixed(2)} ms';
  return '${ms.toStringAsFixed(1)} ms';
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}
