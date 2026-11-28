import '../../shared/models/api_models.dart';
import '../../shared/widgets/method_badge.dart';

enum RequestBodyMode { none, text, json }

class RequestDraft {
  const RequestDraft({
    this.id,
    this.name,
    this.method = 'GET',
    this.url = '',
    this.params = const [],
    this.headers = const [],
    this.bodyMode = RequestBodyMode.none,
    this.bodyRaw = '',
    this.timeout = '',
    this.followRedirects = false,
    this.insecureSkipVerify = false,
  });

  final String? id;
  final String? name;
  final String method;
  final String url;
  final List<KeyValueDto> params;
  final List<KeyValueDto> headers;
  final RequestBodyMode bodyMode;
  final String bodyRaw;
  final String timeout;
  final bool followRedirects;
  final bool insecureSkipVerify;

  factory RequestDraft.fromDto(RequestDto dto) {
    final normalizedMethod = dto.method.trim().toUpperCase();
    return RequestDraft(
      id: dto.id,
      name: dto.name,
      method: kSupportedHttpMethods.contains(normalizedMethod)
          ? normalizedMethod
          : 'GET',
      url: dto.url,
      params: dto.params,
      headers: dto.headers,
      bodyMode: _inferBodyMode(dto.body),
      bodyRaw: dto.body.raw,
      timeout: dto.options.timeout,
      followRedirects: dto.options.followRedirects,
      insecureSkipVerify: dto.options.insecureSkipVerify,
    );
  }

  factory RequestDraft.fromWorkspaceNode(WorkspaceNodeDto node) {
    if (node.request != null) {
      return RequestDraft.fromDto(node.request!);
    }
    final normalizedMethod = (node.method ?? 'GET').trim().toUpperCase();
    return RequestDraft(
      id: node.requestId,
      name: node.name,
      method: kSupportedHttpMethods.contains(normalizedMethod)
          ? normalizedMethod
          : 'GET',
    );
  }

  static RequestBodyMode _inferBodyMode(RequestBodyDto body) {
    final type = body.type.trim().toLowerCase();
    final mode = body.mode.trim().toLowerCase();
    if (type == 'none' || mode == 'none') {
      return RequestBodyMode.none;
    }
    if (type == 'json' || mode == 'json') {
      return RequestBodyMode.json;
    }
    if (body.raw.isNotEmpty || type == 'text' || mode == 'raw') {
      return RequestBodyMode.text;
    }
    return RequestBodyMode.none;
  }

  RequestDraft copyWith({
    String? id,
    String? name,
    String? method,
    String? url,
    List<KeyValueDto>? params,
    List<KeyValueDto>? headers,
    RequestBodyMode? bodyMode,
    String? bodyRaw,
    String? timeout,
    bool? followRedirects,
    bool? insecureSkipVerify,
  }) {
    return RequestDraft(
      id: id ?? this.id,
      name: name ?? this.name,
      method: method ?? this.method,
      url: url ?? this.url,
      params: params ?? this.params,
      headers: headers ?? this.headers,
      bodyMode: bodyMode ?? this.bodyMode,
      bodyRaw: bodyRaw ?? this.bodyRaw,
      timeout: timeout ?? this.timeout,
      followRedirects: followRedirects ?? this.followRedirects,
      insecureSkipVerify: insecureSkipVerify ?? this.insecureSkipVerify,
    );
  }

  RequestDto toRequestDto() {
    final cleanedParams = params
        .where((item) => item.key.trim().isNotEmpty || item.value.isNotEmpty)
        .toList();
    final cleanedHeaders = headers
        .where((item) => item.key.trim().isNotEmpty || item.value.isNotEmpty)
        .toList();

    final body = switch (bodyMode) {
      RequestBodyMode.none => const RequestBodyDto(type: 'none', mode: 'none'),
      RequestBodyMode.text => RequestBodyDto(
        type: 'text',
        mode: 'raw',
        raw: bodyRaw,
      ),
      RequestBodyMode.json => RequestBodyDto(
        type: 'json',
        mode: 'raw',
        raw: bodyRaw,
      ),
    };

    return RequestDto(
      id: id,
      name: name,
      method: method,
      url: url.trim(),
      params: cleanedParams,
      headers: cleanedHeaders,
      body: body,
      options: ExecutionOptionsDto(
        timeout: timeout.trim(),
        followRedirects: followRedirects,
        insecureSkipVerify: insecureSkipVerify,
      ),
    );
  }

  static final RegExp _variablePattern = RegExp(r'\{\{\s*([^{}]+?)\s*\}\}');

  static List<String> extractVariables(String input) {
    final seen = <String>{};
    final result = <String>[];
    for (final match in _variablePattern.allMatches(input)) {
      final name = match.group(1)?.trim() ?? '';
      if (name.isNotEmpty && seen.add(name)) {
        result.add(name);
      }
    }
    return result;
  }

  List<String> get urlVariables => extractVariables(url);

  int get activeParamCount =>
      params.where((item) => item.enabled && item.key.trim().isNotEmpty).length;

  int get activeHeaderCount => headers
      .where((item) => item.enabled && item.key.trim().isNotEmpty)
      .length;

  @override
  bool operator ==(Object other) =>
      other is RequestDraft &&
      other.id == id &&
      other.name == name &&
      other.method == method &&
      other.url == url &&
      _kvListEquals(other.params, params) &&
      _kvListEquals(other.headers, headers) &&
      other.bodyMode == bodyMode &&
      other.bodyRaw == bodyRaw &&
      other.timeout == timeout &&
      other.followRedirects == followRedirects &&
      other.insecureSkipVerify == insecureSkipVerify;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    method,
    url,
    Object.hashAll(params),
    Object.hashAll(headers),
    bodyMode,
    bodyRaw,
    timeout,
    followRedirects,
    insecureSkipVerify,
  );
}

bool _kvListEquals(List<KeyValueDto> a, List<KeyValueDto> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
