import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/engine_client.dart';
import '../../shared/models/api_models.dart';

class ResponseViewerPanel extends StatefulWidget {
  const ResponseViewerPanel({
    super.key,
    required this.response,
    required this.isLoading,
    required this.error,
  });

  final ResponseDto? response;
  final bool isLoading;
  final EngineClientException? error;

  @override
  State<ResponseViewerPanel> createState() => _ResponseViewerPanelState();
}

class _ResponseViewerPanelState extends State<ResponseViewerPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _formatJson = true;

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
        ],
      );
    }

    if (widget.error != null) {
      final err = widget.error!;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            key: const Key('response-error-card'),
            color: theme.colorScheme.errorContainer,
            margin: const EdgeInsets.all(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: theme.colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorTitle(err),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    err.message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final response = widget.response;
    if (response == null) {
      return Center(
        child: Padding(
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
                'Send a request to view status, response headers, body, and network timing.',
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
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
                label: 'Total',
                value: _formatMs(response.timingMetrics.totalMs),
              ),
              _MetricSummaryChip(
                icon: Icons.data_usage_outlined,
                label: 'Size',
                value: _formatBytes(response.bodySizeBytes),
              ),
            ],
          ),
        ),
        _TimingBreakdownBar(metrics: response.timingMetrics),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: TabBar(
            controller: _tabController,
            tabAlignment: TabAlignment.start,
            isScrollable: true,
            tabs: [
              const Tab(text: 'Response Body'),
              Tab(text: 'Response Headers ($headerCount)'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildBodyTab(context, response.body),
              _buildHeadersTab(context, response.headers),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBodyTab(BuildContext context, String rawBody) {
    final theme = Theme.of(context);
    final formatted = _tryFormatJson(rawBody);
    final isJson = formatted != null;
    final displayed = _formatJson && formatted != null ? formatted : rawBody;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              SegmentedButton<bool>(
                key: const Key('response-body-format-toggle'),
                segments: [
                  ButtonSegment(
                    value: true,
                    label: Text(isJson ? 'Pretty JSON' : 'Formatted'),
                  ),
                  const ButtonSegment(value: false, label: Text('Raw')),
                ],
                selected: {_formatJson},
                onSelectionChanged: (selection) =>
                    setState(() => _formatJson = selection.first),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Copy response body',
                onPressed: displayed.isEmpty
                    ? null
                    : () => Clipboard.setData(ClipboardData(text: displayed)),
                icon: const Icon(Icons.copy, size: 18),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: displayed.isEmpty
                ? Center(
                    child: Text(
                      '(empty response body)',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    child: SelectableText(
                      displayed,
                      key: const Key('response-body-text'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        height: 1.45,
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

  String _errorTitle(EngineClientException error) {
    final codeSuffix = error.errorCode != null && error.errorCode!.isNotEmpty
        ? ' (${error.errorCode})'
        : '';
    return switch (error.type) {
      EngineErrorType.network => 'Connection Error',
      EngineErrorType.timeout => 'Request Timed Out',
      EngineErrorType.unauthorized => 'Authentication Failed$codeSuffix',
      EngineErrorType.clientError => 'Request Error ${error.statusCode ?? ''}$codeSuffix',
      EngineErrorType.serverError => 'Engine Error ${error.statusCode ?? ''}$codeSuffix',
      EngineErrorType.invalidResponse => 'Invalid Engine Response',
    };
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.statusText});

  final int status;
  final String statusText;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      >= 200 && < 300 => const Color(0xFF15803D),
      >= 300 && < 400 => const Color(0xFF1D4ED8),
      >= 400 && < 500 => const Color(0xFFB45309),
      _ => Theme.of(context).colorScheme.error,
    };

    final label = statusText.isEmpty ? '$status' : '$status $statusText';
    return Container(
      key: const Key('response-status-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const Key('timing-breakdown-bar'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          _TimingPhaseItem(label: 'DNS', value: _formatMs(metrics.dnsLookupMs)),
          _TimingPhaseItem(
            label: 'TCP',
            value: _formatMs(metrics.tcpConnectionMs),
          ),
          _TimingPhaseItem(
            label: 'TLS',
            value: _formatMs(metrics.tlsHandshakeMs),
          ),
          _TimingPhaseItem(label: 'TTFB', value: _formatMs(metrics.ttfbMs)),
          _TimingPhaseItem(
            label: 'Transfer',
            value: _formatMs(metrics.contentTransferMs),
          ),
          _TimingPhaseItem(
            label: 'Total',
            value: _formatMs(metrics.totalMs),
            emphasize: true,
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
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.labelSmall?.copyWith(
            fontFamily: 'monospace',
            fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
            color: emphasize
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface,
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
