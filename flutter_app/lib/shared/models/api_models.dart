typedef JsonMap = Map<String, dynamic>;

JsonMap _asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('Expected a JSON object');
}

double _asDouble(Object? value) => (value as num?)?.toDouble() ?? 0;

List<T> _decodeList<T>(Object? value, T Function(JsonMap) decode) {
  if (value == null) return const [];
  return (value as List<dynamic>)
      .map((item) => decode(_asJsonMap(item)))
      .toList();
}

class ExecuteRequestDto {
  const ExecuteRequestDto({this.request, this.requestId, this.environment});

  final RequestDto? request;
  final String? requestId;
  final String? environment;

  JsonMap toJson() => {
    if (request != null) 'request': request!.toJson(),
    if (requestId != null) 'request_id': requestId,
    if (environment != null) 'environment': environment,
  };
}

class RequestDto {
  const RequestDto({
    this.id,
    this.name,
    required this.method,
    required this.url,
    this.params = const [],
    this.headers = const [],
    this.body = const RequestBodyDto(),
    this.options = const ExecutionOptionsDto(),
  });

  final String? id;
  final String? name;
  final String method;
  final String url;
  final List<KeyValueDto> params;
  final List<KeyValueDto> headers;
  final RequestBodyDto body;
  final ExecutionOptionsDto options;

  JsonMap toJson() => {
    if (id != null) 'id': id,
    if (name != null) 'name': name,
    'method': method,
    'url': url,
    if (params.isNotEmpty)
      'params': params.map((item) => item.toJson()).toList(),
    if (headers.isNotEmpty)
      'headers': headers.map((item) => item.toJson()).toList(),
    'body': body.toJson(),
    'options': options.toJson(),
  };
}

class KeyValueDto {
  const KeyValueDto({required this.key, required this.value});

  final String key;
  final String value;

  JsonMap toJson() => {'key': key, 'value': value};
}

class RequestBodyDto {
  const RequestBodyDto({this.type = '', this.mode = '', this.raw = ''});

  final String type;
  final String mode;
  final String raw;

  JsonMap toJson() => {
    if (type.isNotEmpty) 'type': type,
    if (mode.isNotEmpty) 'mode': mode,
    if (raw.isNotEmpty) 'raw': raw,
  };
}

class ExecutionOptionsDto {
  const ExecutionOptionsDto({
    this.timeout = '',
    this.followRedirects = false,
    this.insecureSkipVerify = false,
  });

  final String timeout;
  final bool followRedirects;
  final bool insecureSkipVerify;

  JsonMap toJson() => {
    if (timeout.isNotEmpty) 'timeout': timeout,
    if (followRedirects) 'follow_redirects': followRedirects,
    if (insecureSkipVerify) 'insecure_skip_verify': insecureSkipVerify,
  };
}

class ApiResponseDto<T> {
  const ApiResponseDto({required this.success, this.data, this.error});

  final bool success;
  final T? data;
  final ApiErrorDto? error;

  factory ApiResponseDto.fromJson(
    JsonMap json,
    T Function(JsonMap) decodeData,
  ) {
    final data = json['data'];
    final error = json['error'];
    return ApiResponseDto(
      success: json['success'] as bool? ?? false,
      data: data == null ? null : decodeData(_asJsonMap(data)),
      error: error == null ? null : ApiErrorDto.fromJson(_asJsonMap(error)),
    );
  }
}

class ApiErrorDto {
  const ApiErrorDto({required this.code, required this.message});

  final String code;
  final String message;

  factory ApiErrorDto.fromJson(JsonMap json) => ApiErrorDto(
    code: json['code'] as String? ?? '',
    message: json['message'] as String? ?? '',
  );
}

class HealthResponseDto {
  const HealthResponseDto({
    required this.status,
    required this.version,
    this.workspace,
  });

  final String status;
  final String version;
  final String? workspace;

  factory HealthResponseDto.fromJson(JsonMap json) => HealthResponseDto(
    status: json['status'] as String? ?? '',
    version: json['version'] as String? ?? '',
    workspace: json['workspace'] as String?,
  );
}

class ResponseDto {
  const ResponseDto({
    required this.status,
    required this.statusText,
    required this.headers,
    required this.body,
    required this.bodySizeBytes,
    required this.timingMetrics,
  });

  final int status;
  final String statusText;
  final Map<String, List<String>> headers;
  final String body;
  final int bodySizeBytes;
  final TimingMetricsDto timingMetrics;

  factory ResponseDto.fromJson(JsonMap json) {
    final rawHeaders = json['headers'] as Map<String, dynamic>? ?? const {};
    return ResponseDto(
      status: json['status'] as int? ?? 0,
      statusText: json['status_text'] as String? ?? '',
      headers: rawHeaders.map(
        (key, value) => MapEntry(
          key,
          (value as List<dynamic>).map((item) => item as String).toList(),
        ),
      ),
      body: json['body'] as String? ?? '',
      bodySizeBytes: (json['body_size_bytes'] as num?)?.toInt() ?? 0,
      timingMetrics: TimingMetricsDto.fromJson(
        _asJsonMap(json['timing_metrics']),
      ),
    );
  }
}

class TimingMetricsDto {
  const TimingMetricsDto({
    required this.totalMs,
    required this.dnsLookupMs,
    required this.tcpConnectionMs,
    required this.tlsHandshakeMs,
    required this.ttfbMs,
    required this.serverProcessingMs,
    required this.contentTransferMs,
  });

  final double totalMs;
  final double dnsLookupMs;
  final double tcpConnectionMs;
  final double tlsHandshakeMs;
  final double ttfbMs;
  final double serverProcessingMs;
  final double contentTransferMs;

  factory TimingMetricsDto.fromJson(JsonMap json) => TimingMetricsDto(
    totalMs: _asDouble(json['total_ms']),
    dnsLookupMs: _asDouble(json['dns_lookup_ms']),
    tcpConnectionMs: _asDouble(json['tcp_connection_ms']),
    tlsHandshakeMs: _asDouble(json['tls_handshake_ms']),
    ttfbMs: _asDouble(json['ttfb_ms']),
    serverProcessingMs: _asDouble(json['server_processing_ms']),
    contentTransferMs: _asDouble(json['content_transfer_ms']),
  );
}

class WorkspaceDto {
  const WorkspaceDto({required this.collections});

  final List<CollectionDto> collections;

  factory WorkspaceDto.fromJson(JsonMap json) => WorkspaceDto(
    collections: _decodeList(json['collections'], CollectionDto.fromJson),
  );
}

class CollectionDto {
  const CollectionDto({
    required this.name,
    required this.description,
    required this.schemaVersion,
    required this.requestTree,
    required this.environments,
  });

  final String name;
  final String description;
  final String schemaVersion;
  final List<WorkspaceNodeDto> requestTree;
  final List<EnvironmentDto> environments;

  factory CollectionDto.fromJson(JsonMap json) => CollectionDto(
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    schemaVersion: json['schema_version'] as String? ?? '',
    requestTree: _decodeList(json['request_tree'], WorkspaceNodeDto.fromJson),
    environments: _decodeList(json['environments'], EnvironmentDto.fromJson),
  );
}

class EnvironmentDto {
  const EnvironmentDto({required this.name, required this.schemaVersion});

  final String name;
  final String schemaVersion;

  factory EnvironmentDto.fromJson(JsonMap json) => EnvironmentDto(
    name: json['name'] as String? ?? '',
    schemaVersion: json['schema_version'] as String? ?? '',
  );
}

class WorkspaceNodeDto {
  const WorkspaceNodeDto({
    required this.type,
    required this.name,
    required this.path,
    required this.requestId,
    required this.method,
    required this.children,
  });

  final String type;
  final String name;
  final String path;
  final String? requestId;
  final String? method;
  final List<WorkspaceNodeDto> children;

  factory WorkspaceNodeDto.fromJson(JsonMap json) => WorkspaceNodeDto(
    type: json['type'] as String? ?? '',
    name: json['name'] as String? ?? '',
    path: json['path'] as String? ?? '',
    requestId: json['request_id'] as String?,
    method: json['method'] as String?,
    children: _decodeList(json['children'], WorkspaceNodeDto.fromJson),
  );
}
