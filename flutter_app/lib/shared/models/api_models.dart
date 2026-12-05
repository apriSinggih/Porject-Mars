typedef JsonMap = Map<String, dynamic>;

JsonMap _asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('Expected a JSON object');
}

double _asDouble(Object? value) => (value as num?)?.toDouble() ?? 0.0;

List<T> _decodeList<T>(Object? value, T Function(JsonMap) decode) {
  if (value == null) return const [];
  if (value is! List<dynamic>) {
    throw const FormatException('Expected a JSON array');
  }
  return value.map((item) => decode(_asJsonMap(item))).toList();
}

Map<String, String> _asStringMap(Object? value) {
  if (value == null) return const {};
  final map = _asJsonMap(value);
  return map.map((key, val) {
    if (val is! String) {
      throw FormatException('Expected a string value for "$key"');
    }
    return MapEntry(key, val);
  });
}

Map<String, List<String>> _asHeaderMap(Object? value) {
  if (value == null) return const {};
  final map = _asJsonMap(value);
  return map.map((key, rawValues) {
    if (rawValues == null) return MapEntry(key, const <String>[]);
    if (rawValues is! List<dynamic>) {
      throw FormatException('Expected a string list for header "$key"');
    }
    return MapEntry(
      key,
      rawValues.map((item) {
        if (item is! String) {
          throw FormatException('Expected string header values for "$key"');
        }
        return item;
      }).toList(),
    );
  });
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

bool _headerMapEquals(
  Map<String, List<String>> a,
  Map<String, List<String>> b,
) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    final other = b[entry.key];
    if (other == null || !_listEquals(entry.value, other)) return false;
  }
  return true;
}

class ExecuteRequestDto {
  const ExecuteRequestDto({this.request, this.requestId, this.environment});

  final RequestDto? request;
  final String? requestId;
  final String? environment;

  factory ExecuteRequestDto.fromJson(JsonMap json) => ExecuteRequestDto(
    request: json['request'] == null
        ? null
        : RequestDto.fromJson(_asJsonMap(json['request'])),
    requestId: json['request_id'] as String?,
    environment: json['environment'] as String?,
  );

  ExecuteRequestDto copyWith({
    RequestDto? request,
    String? requestId,
    String? environment,
  }) => ExecuteRequestDto(
    request: request ?? this.request,
    requestId: requestId ?? this.requestId,
    environment: environment ?? this.environment,
  );

  JsonMap toJson() => {
    if (request != null) 'request': request!.toJson(),
    if (requestId != null) 'request_id': requestId,
    if (environment != null) 'environment': environment,
  };

  @override
  bool operator ==(Object other) =>
      other is ExecuteRequestDto &&
      other.request == request &&
      other.requestId == requestId &&
      other.environment == environment;

  @override
  int get hashCode => Object.hash(request, requestId, environment);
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

  factory RequestDto.fromJson(JsonMap json) => RequestDto(
    id: json['id'] as String?,
    name: json['name'] as String?,
    method: json['method'] as String? ?? 'GET',
    url: json['url'] as String? ?? '',
    params: _decodeList(json['params'], KeyValueDto.fromJson),
    headers: _decodeList(json['headers'], KeyValueDto.fromJson),
    body: json['body'] == null
        ? const RequestBodyDto()
        : RequestBodyDto.fromJson(_asJsonMap(json['body'])),
    options: json['options'] == null
        ? const ExecutionOptionsDto()
        : ExecutionOptionsDto.fromJson(_asJsonMap(json['options'])),
  );

  RequestDto copyWith({
    String? id,
    String? name,
    String? method,
    String? url,
    List<KeyValueDto>? params,
    List<KeyValueDto>? headers,
    RequestBodyDto? body,
    ExecutionOptionsDto? options,
  }) => RequestDto(
    id: id ?? this.id,
    name: name ?? this.name,
    method: method ?? this.method,
    url: url ?? this.url,
    params: params ?? this.params,
    headers: headers ?? this.headers,
    body: body ?? this.body,
    options: options ?? this.options,
  );

  JsonMap toJson() {
    final activeParams = params.where((item) => item.enabled).toList();
    final activeHeaders = headers.where((item) => item.enabled).toList();
    return {
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      'method': method,
      'url': url,
      if (activeParams.isNotEmpty)
        'params': activeParams.map((item) => item.toJson()).toList(),
      if (activeHeaders.isNotEmpty)
        'headers': activeHeaders.map((item) => item.toJson()).toList(),
      'body': body.toJson(),
      'options': options.toJson(),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is RequestDto &&
      other.id == id &&
      other.name == name &&
      other.method == method &&
      other.url == url &&
      _listEquals(other.params, params) &&
      _listEquals(other.headers, headers) &&
      other.body == body &&
      other.options == options;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    method,
    url,
    Object.hashAll(params),
    Object.hashAll(headers),
    body,
    options,
  );
}

class KeyValueDto {
  const KeyValueDto({
    required this.key,
    required this.value,
    this.enabled = true,
  });

  final String key;
  final String value;
  final bool enabled;

  factory KeyValueDto.fromJson(JsonMap json) => KeyValueDto(
    key: json['key'] as String? ?? '',
    value: json['value'] as String? ?? '',
    enabled: json['enabled'] as bool? ?? true,
  );

  KeyValueDto copyWith({String? key, String? value, bool? enabled}) =>
      KeyValueDto(
        key: key ?? this.key,
        value: value ?? this.value,
        enabled: enabled ?? this.enabled,
      );

  // Only serialize fields accepted by Go's KeyValueDTO (DisallowUnknownFields).
  JsonMap toJson() => {'key': key, 'value': value};

  @override
  bool operator ==(Object other) =>
      other is KeyValueDto &&
      other.key == key &&
      other.value == value &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(key, value, enabled);
}

class RequestBodyDto {
  const RequestBodyDto({this.type = '', this.mode = '', this.raw = ''});

  final String type;
  final String mode;
  final String raw;

  factory RequestBodyDto.fromJson(JsonMap json) => RequestBodyDto(
    type: json['type'] as String? ?? '',
    mode: json['mode'] as String? ?? '',
    raw: json['raw'] as String? ?? '',
  );

  RequestBodyDto copyWith({String? type, String? mode, String? raw}) =>
      RequestBodyDto(
        type: type ?? this.type,
        mode: mode ?? this.mode,
        raw: raw ?? this.raw,
      );

  JsonMap toJson() => {
    if (type.isNotEmpty) 'type': type,
    if (mode.isNotEmpty) 'mode': mode,
    if (raw.isNotEmpty) 'raw': raw,
  };

  @override
  bool operator ==(Object other) =>
      other is RequestBodyDto &&
      other.type == type &&
      other.mode == mode &&
      other.raw == raw;

  @override
  int get hashCode => Object.hash(type, mode, raw);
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

  factory ExecutionOptionsDto.fromJson(JsonMap json) => ExecutionOptionsDto(
    timeout: json['timeout'] as String? ?? '',
    followRedirects: json['follow_redirects'] as bool? ?? false,
    insecureSkipVerify: json['insecure_skip_verify'] as bool? ?? false,
  );

  ExecutionOptionsDto copyWith({
    String? timeout,
    bool? followRedirects,
    bool? insecureSkipVerify,
  }) => ExecutionOptionsDto(
    timeout: timeout ?? this.timeout,
    followRedirects: followRedirects ?? this.followRedirects,
    insecureSkipVerify: insecureSkipVerify ?? this.insecureSkipVerify,
  );

  JsonMap toJson() => {
    if (timeout.isNotEmpty) 'timeout': timeout,
    if (followRedirects) 'follow_redirects': followRedirects,
    if (insecureSkipVerify) 'insecure_skip_verify': insecureSkipVerify,
  };

  @override
  bool operator ==(Object other) =>
      other is ExecutionOptionsDto &&
      other.timeout == timeout &&
      other.followRedirects == followRedirects &&
      other.insecureSkipVerify == insecureSkipVerify;

  @override
  int get hashCode => Object.hash(timeout, followRedirects, insecureSkipVerify);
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

  JsonMap toJson(JsonMap Function(T) encodeData) => {
    'success': success,
    if (data != null) 'data': encodeData(data as T),
    if (error != null) 'error': error!.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is ApiResponseDto<T> &&
      other.success == success &&
      other.data == data &&
      other.error == error;

  @override
  int get hashCode => Object.hash(success, data, error);
}

class ApiErrorDto {
  const ApiErrorDto({required this.code, required this.message});

  final String code;
  final String message;

  factory ApiErrorDto.fromJson(JsonMap json) => ApiErrorDto(
    code: json['code'] as String? ?? '',
    message: json['message'] as String? ?? '',
  );

  JsonMap toJson() => {'code': code, 'message': message};

  @override
  bool operator ==(Object other) =>
      other is ApiErrorDto && other.code == code && other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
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

  JsonMap toJson() => {
    'status': status,
    'version': version,
    if (workspace != null) 'workspace': workspace,
  };

  @override
  bool operator ==(Object other) =>
      other is HealthResponseDto &&
      other.status == status &&
      other.version == version &&
      other.workspace == workspace;

  @override
  int get hashCode => Object.hash(status, version, workspace);
}

class ResponseDto {
  const ResponseDto({
    required this.status,
    required this.statusText,
    this.finalUrl,
    required this.headers,
    required this.body,
    required this.bodySizeBytes,
    required this.timingMetrics,
  });

  final int status;
  final String statusText;
  final String? finalUrl;
  final Map<String, List<String>> headers;
  final String body;
  final int bodySizeBytes;
  final TimingMetricsDto timingMetrics;

  factory ResponseDto.fromJson(JsonMap json) => ResponseDto(
    status: (json['status'] as num?)?.toInt() ?? 0,
    statusText: json['status_text'] as String? ?? '',
    finalUrl: json['final_url'] as String?,
    headers: _asHeaderMap(json['headers']),
    body: json['body'] as String? ?? '',
    bodySizeBytes: (json['body_size_bytes'] as num?)?.toInt() ?? 0,
    timingMetrics: TimingMetricsDto.fromJson(
      _asJsonMap(json['timing_metrics']),
    ),
  );

  JsonMap toJson() => {
    'status': status,
    'status_text': statusText,
    if (finalUrl != null && finalUrl!.isNotEmpty) 'final_url': finalUrl,
    'headers': headers,
    'body': body,
    'body_size_bytes': bodySizeBytes,
    'timing_metrics': timingMetrics.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is ResponseDto &&
      other.status == status &&
      other.statusText == statusText &&
      other.finalUrl == finalUrl &&
      _headerMapEquals(other.headers, headers) &&
      other.body == body &&
      other.bodySizeBytes == bodySizeBytes &&
      other.timingMetrics == timingMetrics;

  @override
  int get hashCode => Object.hash(
    status,
    statusText,
    finalUrl,
    Object.hashAll(
      headers.entries.map((e) => Object.hash(e.key, Object.hashAll(e.value))),
    ),
    body,
    bodySizeBytes,
    timingMetrics,
  );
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
    dnsLookupMs: _asDouble(json['dns_lookup_ms'] ?? json['dns_ms']),
    tcpConnectionMs: _asDouble(json['tcp_connection_ms'] ?? json['tcp_ms']),
    tlsHandshakeMs: _asDouble(json['tls_handshake_ms'] ?? json['tls_ms']),
    ttfbMs: _asDouble(json['ttfb_ms']),
    serverProcessingMs: _asDouble(json['server_processing_ms']),
    contentTransferMs: _asDouble(json['content_transfer_ms']),
  );

  JsonMap toJson() => {
    'total_ms': totalMs,
    'dns_lookup_ms': dnsLookupMs,
    'tcp_connection_ms': tcpConnectionMs,
    'tls_handshake_ms': tlsHandshakeMs,
    'ttfb_ms': ttfbMs,
    'server_processing_ms': serverProcessingMs,
    'content_transfer_ms': contentTransferMs,
  };

  @override
  bool operator ==(Object other) =>
      other is TimingMetricsDto &&
      other.totalMs == totalMs &&
      other.dnsLookupMs == dnsLookupMs &&
      other.tcpConnectionMs == tcpConnectionMs &&
      other.tlsHandshakeMs == tlsHandshakeMs &&
      other.ttfbMs == ttfbMs &&
      other.serverProcessingMs == serverProcessingMs &&
      other.contentTransferMs == contentTransferMs;

  @override
  int get hashCode => Object.hash(
    totalMs,
    dnsLookupMs,
    tcpConnectionMs,
    tlsHandshakeMs,
    ttfbMs,
    serverProcessingMs,
    contentTransferMs,
  );
}

class WorkspaceDto {
  const WorkspaceDto({required this.collections});

  final List<CollectionDto> collections;

  factory WorkspaceDto.fromJson(JsonMap json) => WorkspaceDto(
    collections: _decodeList(json['collections'], CollectionDto.fromJson),
  );

  JsonMap toJson() => {
    'collections': collections.map((item) => item.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      other is WorkspaceDto && _listEquals(other.collections, collections);

  @override
  int get hashCode => Object.hashAll(collections);
}

class CollectionDto {
  const CollectionDto({
    this.id = '',
    required this.name,
    required this.description,
    required this.schemaVersion,
    required this.requestTree,
    required this.environments,
  });

  final String id;
  final String name;
  final String description;
  final String schemaVersion;
  final List<WorkspaceNodeDto> requestTree;
  final List<EnvironmentDto> environments;

  factory CollectionDto.fromJson(JsonMap json) => CollectionDto(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    schemaVersion: json['schema_version'] as String? ?? '',
    requestTree: _decodeList(json['request_tree'], WorkspaceNodeDto.fromJson),
    environments: _decodeList(json['environments'], EnvironmentDto.fromJson),
  );

  JsonMap toJson() => {
    if (id.isNotEmpty) 'id': id,
    'name': name,
    if (description.isNotEmpty) 'description': description,
    if (schemaVersion.isNotEmpty) 'schema_version': schemaVersion,
    'request_tree': requestTree.map((item) => item.toJson()).toList(),
    'environments': environments.map((item) => item.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      other is CollectionDto &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.schemaVersion == schemaVersion &&
      _listEquals(other.requestTree, requestTree) &&
      _listEquals(other.environments, environments);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    schemaVersion,
    Object.hashAll(requestTree),
    Object.hashAll(environments),
  );
}

class EnvironmentDto {
  const EnvironmentDto({
    required this.name,
    this.schemaVersion = '',
    this.variables = const {},
  });

  final String name;
  final String schemaVersion;
  final Map<String, String> variables;

  factory EnvironmentDto.fromJson(JsonMap json) => EnvironmentDto(
    name: json['name'] as String? ?? '',
    schemaVersion: json['schema_version'] as String? ?? '',
    variables: _asStringMap(json['variables']),
  );

  EnvironmentDto copyWith({
    String? name,
    String? schemaVersion,
    Map<String, String>? variables,
  }) => EnvironmentDto(
    name: name ?? this.name,
    schemaVersion: schemaVersion ?? this.schemaVersion,
    variables: variables ?? this.variables,
  );

  JsonMap toJson() => {
    'name': name,
    if (schemaVersion.isNotEmpty) 'schema_version': schemaVersion,
    if (variables.isNotEmpty) 'variables': variables,
  };

  @override
  bool operator ==(Object other) =>
      other is EnvironmentDto &&
      other.name == name &&
      other.schemaVersion == schemaVersion &&
      _mapEquals(other.variables, variables);

  @override
  int get hashCode => Object.hash(
    name,
    schemaVersion,
    Object.hashAll(
      variables.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );
}

class WorkspaceNodeDto {
  const WorkspaceNodeDto({
    required this.type,
    required this.name,
    required this.path,
    this.requestId,
    this.method,
    this.request,
    this.children = const [],
  });

  final String type;
  final String name;
  final String path;
  final String? requestId;
  final String? method;
  final RequestDto? request;
  final List<WorkspaceNodeDto> children;

  bool get isFolder => type == 'folder';
  bool get isRequest => type == 'request';

  factory WorkspaceNodeDto.fromJson(JsonMap json) => WorkspaceNodeDto(
    type: json['type'] as String? ?? '',
    name: json['name'] as String? ?? '',
    path: json['path'] as String? ?? '',
    requestId: json['request_id'] as String?,
    method: json['method'] as String?,
    request: json['request'] == null
        ? null
        : RequestDto.fromJson(_asJsonMap(json['request'])),
    children: _decodeList(json['children'], WorkspaceNodeDto.fromJson),
  );

  JsonMap toJson() => {
    'type': type,
    'name': name,
    'path': path,
    if (requestId != null) 'request_id': requestId,
    if (method != null) 'method': method,
    if (request != null) 'request': request!.toJson(),
    if (children.isNotEmpty)
      'children': children.map((item) => item.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      other is WorkspaceNodeDto &&
      other.type == type &&
      other.name == name &&
      other.path == path &&
      other.requestId == requestId &&
      other.method == method &&
      other.request == request &&
      _listEquals(other.children, children);

  @override
  int get hashCode => Object.hash(
    type,
    name,
    path,
    requestId,
    method,
    request,
    Object.hashAll(children),
  );
}

class SaveRequestPayloadDto {
  const SaveRequestPayloadDto({
    this.collectionId,
    this.folderPath,
    this.path,
    required this.request,
  });

  final String? collectionId;
  final String? folderPath;
  final String? path;
  final RequestDto request;

  JsonMap toJson() => {
    if (collectionId != null && collectionId!.isNotEmpty)
      'collection_id': collectionId,
    if (folderPath != null && folderPath!.isNotEmpty) 'folder_path': folderPath,
    if (path != null && path!.isNotEmpty) 'path': path,
    'request': request.toJson(),
  };
}

class SaveRequestResponseDto {
  const SaveRequestResponseDto({required this.path, required this.workspace});

  final String path;
  final WorkspaceDto workspace;

  factory SaveRequestResponseDto.fromJson(JsonMap json) =>
      SaveRequestResponseDto(
        path: json['path'] as String? ?? '',
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class DeleteRequestResponseDto {
  const DeleteRequestResponseDto({required this.path, required this.workspace});

  final String path;
  final WorkspaceDto workspace;

  factory DeleteRequestResponseDto.fromJson(JsonMap json) =>
      DeleteRequestResponseDto(
        path: json['path'] as String? ?? '',
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class CreateCollectionResponseDto {
  const CreateCollectionResponseDto({
    required this.collectionId,
    required this.workspace,
  });

  final String collectionId;
  final WorkspaceDto workspace;

  factory CreateCollectionResponseDto.fromJson(JsonMap json) =>
      CreateCollectionResponseDto(
        collectionId: json['collection_id'] as String? ?? '',
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class SaveCollectionPayloadDto {
  const SaveCollectionPayloadDto({
    this.id = '',
    required this.name,
    this.description = '',
    this.schemaVersion = '1',
  });

  final String id;
  final String name;
  final String description;
  final String schemaVersion;

  JsonMap toJson() => {
    if (id.isNotEmpty) 'id': id,
    'name': name,
    if (description.isNotEmpty) 'description': description,
    if (schemaVersion.isNotEmpty) 'schema_version': schemaVersion,
  };
}

class SaveCollectionResponseDto {
  const SaveCollectionResponseDto({required this.workspace});

  final WorkspaceDto workspace;

  factory SaveCollectionResponseDto.fromJson(JsonMap json) =>
      SaveCollectionResponseDto(
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class DeleteCollectionResponseDto {
  const DeleteCollectionResponseDto({required this.workspace});

  final WorkspaceDto workspace;

  factory DeleteCollectionResponseDto.fromJson(JsonMap json) =>
      DeleteCollectionResponseDto(
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class CreateFolderPayloadDto {
  const CreateFolderPayloadDto({
    this.collectionId = '',
    this.parentPath,
    required this.name,
  });

  final String collectionId;
  final String? parentPath;
  final String name;

  JsonMap toJson() => {
    if (collectionId.isNotEmpty) 'collection_id': collectionId,
    if (parentPath != null && parentPath!.isNotEmpty) 'parent_path': parentPath,
    'name': name,
  };
}

class CreateFolderResponseDto {
  const CreateFolderResponseDto({
    required this.path,
    required this.workspace,
  });

  final String path;
  final WorkspaceDto workspace;

  factory CreateFolderResponseDto.fromJson(JsonMap json) =>
      CreateFolderResponseDto(
        path: json['path'] as String? ?? '',
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class RenameFolderPayloadDto {
  const RenameFolderPayloadDto({
    required this.path,
    required this.newName,
  });

  final String path;
  final String newName;

  JsonMap toJson() => {
    'path': path,
    'new_name': newName,
  };
}

class RenameFolderResponseDto {
  const RenameFolderResponseDto({
    required this.oldPath,
    required this.path,
    required this.workspace,
  });

  final String oldPath;
  final String path;
  final WorkspaceDto workspace;

  factory RenameFolderResponseDto.fromJson(JsonMap json) =>
      RenameFolderResponseDto(
        oldPath: json['old_path'] as String? ?? '',
        path: json['path'] as String? ?? '',
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class DeleteFolderResponseDto {
  const DeleteFolderResponseDto({
    required this.path,
    required this.workspace,
  });

  final String path;
  final WorkspaceDto workspace;

  factory DeleteFolderResponseDto.fromJson(JsonMap json) =>
      DeleteFolderResponseDto(
        path: json['path'] as String? ?? '',
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}

class SaveEnvironmentPayloadDto {
  const SaveEnvironmentPayloadDto({
    required this.name,
    this.schemaVersion = '1',
    required this.variables,
  });

  final String name;
  final String schemaVersion;
  final Map<String, String> variables;

  JsonMap toJson() => {
    'name': name,
    if (schemaVersion.isNotEmpty) 'schema_version': schemaVersion,
    'variables': variables,
  };
}

class SaveEnvironmentResponseDto {
  const SaveEnvironmentResponseDto({
    required this.path,
    required this.environment,
    required this.workspace,
  });

  final String path;
  final EnvironmentDto environment;
  final WorkspaceDto workspace;

  factory SaveEnvironmentResponseDto.fromJson(JsonMap json) =>
      SaveEnvironmentResponseDto(
        path: json['path'] as String? ?? '',
        environment: EnvironmentDto.fromJson(_asJsonMap(json['environment'])),
        workspace: WorkspaceDto.fromJson(_asJsonMap(json['workspace'])),
      );
}
