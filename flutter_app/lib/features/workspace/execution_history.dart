import '../../core/engine_client.dart';
import '../../shared/models/api_models.dart';
import '../request_editor/request_draft.dart';

class ExecutionHistoryEntry {
  const ExecutionHistoryEntry({
    required this.id,
    required this.timestamp,
    required this.method,
    required this.finalUrl,
    required this.draft,
    this.environment,
    this.requestPath,
    this.statusCode,
    this.statusText,
    this.durationMs,
    this.response,
    this.error,
  });

  final String id;
  final DateTime timestamp;
  final String method;
  final String finalUrl;
  final RequestDraft draft;
  final String? environment;
  final String? requestPath;
  final int? statusCode;
  final String? statusText;
  final double? durationMs;
  final ResponseDto? response;
  final EngineClientException? error;

  bool get isError => error != null;

  String get formattedTimestamp {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}
