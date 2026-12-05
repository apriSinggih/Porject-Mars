import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../shared/models/api_models.dart';

enum EngineErrorType {
  network,
  timeout,
  unauthorized,
  clientError,
  serverError,
  invalidResponse,
}

class EngineClientException implements Exception {
  const EngineClientException({
    required this.type,
    required this.message,
    this.statusCode,
    this.errorCode,
    this.cause,
  });

  final EngineErrorType type;
  final String message;
  final int? statusCode;
  final String? errorCode;
  final Object? cause;

  bool get isTransient =>
      type == EngineErrorType.network || type == EngineErrorType.timeout;

  @override
  String toString() {
    final buffer = StringBuffer('EngineClientException(${type.name}');
    if (statusCode != null) {
      buffer.write(', status=$statusCode');
    }
    if (errorCode != null && errorCode!.isNotEmpty) {
      buffer.write(', code=$errorCode');
    }
    buffer.write('): $message');
    return buffer.toString();
  }
}

class EngineClient {
  // Keep the bearer token private while exposing a named constructor argument.
  EngineClient({
    required int port,
    required String sessionToken,
    HttpClient? httpClient,
    this.requestTimeout = const Duration(seconds: 30),
  }) : _baseUri = _buildBaseUri(port),
       _token = sessionToken.trim(),
       _client = httpClient ?? HttpClient();

  final Uri _baseUri;
  final String _token;
  final HttpClient _client;
  final Duration requestTimeout;

  static Uri _buildBaseUri(int port) {
    if (port < 1 || port > 65535) {
      throw RangeError.range(port, 1, 65535, 'port');
    }
    return Uri(scheme: 'http', host: '127.0.0.1', port: port);
  }

  Future<HealthResponseDto> health({Duration? timeout}) async {
    final json = await _request('GET', '/health', timeout: timeout);
    return _decodeModel(json, HealthResponseDto.fromJson);
  }

  Future<ApiResponseDto<WorkspaceDto>> workspace({Duration? timeout}) async {
    final json = await _request('GET', '/api/workspace', timeout: timeout);
    return _decodeEnvelope(json, WorkspaceDto.fromJson);
  }

  Future<ApiResponseDto<WorkspaceDto>> reloadWorkspace({
    Duration? timeout,
  }) async {
    final json = await _request(
      'POST',
      '/api/workspace/reload',
      timeout: timeout,
    );
    return _decodeEnvelope(json, WorkspaceDto.fromJson);
  }

  Future<ApiResponseDto<ResponseDto>> execute(
    ExecuteRequestDto payload, {
    Duration? timeout,
  }) async {
    final json = await _request(
      'POST',
      '/api/execute',
      body: payload.toJson(),
      timeout: timeout,
    );
    return _decodeEnvelope(json, ResponseDto.fromJson);
  }

  Future<ApiResponseDto<SaveRequestResponseDto>> saveRequest(
    SaveRequestPayloadDto payload, {
    Duration? timeout,
  }) async {
    final json = await _request(
      'PUT',
      '/api/requests',
      body: payload.toJson(),
      timeout: timeout,
    );
    return _decodeEnvelope(json, SaveRequestResponseDto.fromJson);
  }

  Future<ApiResponseDto<DeleteRequestResponseDto>> deleteRequest(
    String path, {
    Duration? timeout,
  }) async {
    final encodedPath = Uri.encodeQueryComponent(path);
    final json = await _request(
      'DELETE',
      '/api/requests?path=$encodedPath',
      timeout: timeout,
    );
    return _decodeEnvelope(json, DeleteRequestResponseDto.fromJson);
  }

  Future<ApiResponseDto<CreateCollectionResponseDto>> createCollection(
    SaveCollectionPayloadDto payload, {
    Duration? timeout,
  }) async {
    final json = await _request(
      'POST',
      '/api/collections',
      body: payload.toJson(),
      timeout: timeout,
    );
    return _decodeEnvelope(json, CreateCollectionResponseDto.fromJson);
  }

  Future<ApiResponseDto<SaveCollectionResponseDto>> saveCollection(
    SaveCollectionPayloadDto payload, {
    Duration? timeout,
  }) async {
    final json = await _request(
      'PUT',
      '/api/collection',
      body: payload.toJson(),
      timeout: timeout,
    );
    return _decodeEnvelope(json, SaveCollectionResponseDto.fromJson);
  }

  Future<ApiResponseDto<DeleteCollectionResponseDto>> deleteCollection({
    String? id,
    Duration? timeout,
  }) async {
    final path = id != null && id.isNotEmpty
        ? '/api/collection?id=${Uri.encodeQueryComponent(id)}'
        : '/api/collection';
    final json = await _request(
      'DELETE',
      path,
      timeout: timeout,
    );
    return _decodeEnvelope(json, DeleteCollectionResponseDto.fromJson);
  }

  Future<ApiResponseDto<CreateFolderResponseDto>> createFolder(
    CreateFolderPayloadDto payload, {
    Duration? timeout,
  }) async {
    final json = await _request(
      'POST',
      '/api/folders',
      body: payload.toJson(),
      timeout: timeout,
    );
    return _decodeEnvelope(json, CreateFolderResponseDto.fromJson);
  }

  Future<ApiResponseDto<RenameFolderResponseDto>> renameFolder(
    RenameFolderPayloadDto payload, {
    Duration? timeout,
  }) async {
    final json = await _request(
      'PUT',
      '/api/folders',
      body: payload.toJson(),
      timeout: timeout,
    );
    return _decodeEnvelope(json, RenameFolderResponseDto.fromJson);
  }

  Future<ApiResponseDto<DeleteFolderResponseDto>> deleteFolder(
    String path, {
    Duration? timeout,
  }) async {
    final encodedPath = Uri.encodeQueryComponent(path);
    final json = await _request(
      'DELETE',
      '/api/folders?path=$encodedPath',
      timeout: timeout,
    );
    return _decodeEnvelope(json, DeleteFolderResponseDto.fromJson);
  }

  Future<ApiResponseDto<EnvironmentDto>> environment(
    String name, {
    Duration? timeout,
  }) async {
    final encodedName = Uri.encodeComponent(name);
    final json = await _request(
      'GET',
      '/api/environments/$encodedName',
      timeout: timeout,
    );
    return _decodeEnvelope(json, EnvironmentDto.fromJson);
  }

  Future<ApiResponseDto<SaveEnvironmentResponseDto>> saveEnvironment(
    SaveEnvironmentPayloadDto payload, {
    Duration? timeout,
  }) async {
    final json = await _request(
      'PUT',
      '/api/environments',
      body: payload.toJson(),
      timeout: timeout,
    );
    return _decodeEnvelope(json, SaveEnvironmentResponseDto.fromJson);
  }

  void close({bool force = false}) {
    _client.close(force: force);
  }

  Future<JsonMap> _request(
    String method,
    String path, {
    Object? body,
    Duration? timeout,
  }) async {
    final requiresAuth = path.startsWith('/api/');
    if (requiresAuth && _token.isEmpty) {
      throw const EngineClientException(
        type: EngineErrorType.unauthorized,
        statusCode: HttpStatus.unauthorized,
        errorCode: 'missing_token',
        message:
            'Session token is missing. Restart the Go engine to establish a new session.',
      );
    }

    final effectiveTimeout = timeout ?? requestTimeout;

    try {
      return await _sendRequest(
        method,
        path,
        body: body,
        requiresAuth: requiresAuth,
      ).timeout(effectiveTimeout);
    } on EngineClientException {
      rethrow;
    } on TimeoutException catch (error) {
      throw EngineClientException(
        type: EngineErrorType.timeout,
        message:
            'Request to local Go engine timed out after ${effectiveTimeout.inMilliseconds}ms.',
        cause: error,
      );
    } on SocketException catch (error) {
      throw EngineClientException(
        type: EngineErrorType.network,
        message:
            'Cannot connect to local Go engine at ${_baseUri.host}:${_baseUri.port}. Ensure the engine is running.',
        cause: error,
      );
    } on HttpException catch (error) {
      throw EngineClientException(
        type: EngineErrorType.network,
        message: 'HTTP communication error with local Go engine: ${error.message}',
        cause: error,
      );
    } on HandshakeException catch (error) {
      throw EngineClientException(
        type: EngineErrorType.network,
        message: 'Connection error with local Go engine: ${error.message}',
        cause: error,
      );
    }
  }

  Future<JsonMap> _sendRequest(
    String method,
    String path, {
    required bool requiresAuth,
    Object? body,
  }) async {
    final request = await _client.openUrl(method, _baseUri.resolve(path));
    request.headers.set(HttpHeaders.acceptHeader, ContentType.json.mimeType);
    if (requiresAuth) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    }
    if (body != null) {
      final encoded = utf8.encode(jsonEncode(body));
      request.headers.contentType = ContentType.json;
      request.headers.contentLength = encoded.length;
      request.add(encoded);
    }

    final response = await request.close();
    final responseText = await response
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    final statusCode = response.statusCode;

    JsonMap? decoded;
    Object? parseError;
    final trimmed = responseText.trim();
    if (trimmed.isNotEmpty) {
      try {
        final raw = jsonDecode(trimmed);
        if (raw is JsonMap) {
          decoded = raw;
        } else {
          parseError = const FormatException(
            'Expected an API response JSON object',
          );
        }
      } on FormatException catch (error) {
        parseError = error;
      }
    }

    if (statusCode >= 400) {
      throw _buildHttpError(
        statusCode: statusCode,
        reasonPhrase: response.reasonPhrase,
        decoded: decoded,
        rawBody: trimmed,
      );
    }

    if (statusCode < 200 || statusCode >= 300) {
      throw EngineClientException(
        type: EngineErrorType.invalidResponse,
        statusCode: statusCode,
        message: 'Unexpected HTTP status $statusCode from local Go engine.',
      );
    }

    if (decoded == null) {
      throw EngineClientException(
        type: EngineErrorType.invalidResponse,
        statusCode: statusCode,
        message: 'Local Go engine returned an invalid JSON response.',
        cause: parseError,
      );
    }

    return decoded;
  }

  EngineClientException _buildHttpError({
    required int statusCode,
    required String reasonPhrase,
    required JsonMap? decoded,
    required String rawBody,
  }) {
    final type = switch (statusCode) {
      HttpStatus.unauthorized => EngineErrorType.unauthorized,
      >= 400 && < 500 => EngineErrorType.clientError,
      _ => EngineErrorType.serverError,
    };

    ApiErrorDto? apiError;
    final rawError = decoded?['error'];
    if (rawError is JsonMap) {
      apiError = ApiErrorDto.fromJson(rawError);
    }

    final message = switch (apiError) {
      final err? when err.message.trim().isNotEmpty => err.message.trim(),
      _ when rawBody.isNotEmpty =>
        'Engine returned HTTP $statusCode: ${_truncate(rawBody, 240)}',
      _ =>
        'Engine returned HTTP $statusCode'
            '${reasonPhrase.isEmpty ? '.' : ' ($reasonPhrase).'}',
    };

    return EngineClientException(
      type: type,
      statusCode: statusCode,
      errorCode: apiError?.code.isNotEmpty == true ? apiError!.code : null,
      message: message,
    );
  }

  ApiResponseDto<T> _decodeEnvelope<T>(
    JsonMap json,
    T Function(JsonMap) decodeData,
  ) {
    final envelope = _decodeModel(
      json,
      (map) => ApiResponseDto.fromJson(map, decodeData),
    );
    if (!envelope.success) {
      final error = envelope.error;
      throw EngineClientException(
        type: EngineErrorType.serverError,
        errorCode: error?.code.isNotEmpty == true ? error!.code : null,
        message: error != null && error.message.trim().isNotEmpty
            ? error.message.trim()
            : 'Local Go engine reported an unsuccessful response.',
      );
    }
    if (envelope.data == null) {
      throw const EngineClientException(
        type: EngineErrorType.invalidResponse,
        message: 'Local Go engine returned an empty response payload.',
      );
    }
    return envelope;
  }

  T _decodeModel<T>(JsonMap json, T Function(JsonMap) decode) {
    try {
      return decode(json);
    } on FormatException catch (error) {
      throw EngineClientException(
        type: EngineErrorType.invalidResponse,
        message: 'Failed to parse local Go engine response: ${error.message}',
        cause: error,
      );
    } on TypeError catch (error) {
      throw EngineClientException(
        type: EngineErrorType.invalidResponse,
        message: 'Local Go engine response did not match the expected schema.',
        cause: error,
      );
    }
  }

  String _truncate(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    return '${text.substring(0, maxLength)}...';
  }
}
