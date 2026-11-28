import 'dart:convert';
import 'dart:io';

import '../shared/models/api_models.dart';

class EngineClient {
  // Keep the bearer token private while exposing a named constructor argument.
  EngineClient({
    required int port,
    required String sessionToken,
    HttpClient? httpClient,
  })
    : _baseUri = Uri(scheme: 'http', host: '127.0.0.1', port: port),
      _token = sessionToken,
      _client = httpClient ?? HttpClient();

  final Uri _baseUri;
  final String _token;
  final HttpClient _client;

  Future<HealthResponseDto> health() async {
    final json = await _request('GET', '/health');
    return HealthResponseDto.fromJson(json);
  }

  Future<ApiResponseDto<WorkspaceDto>> workspace() async {
    final json = await _request('GET', '/api/workspace', authenticate: true);
    return ApiResponseDto.fromJson(json, WorkspaceDto.fromJson);
  }

  Future<ApiResponseDto<WorkspaceDto>> reloadWorkspace() async {
    final json = await _request(
      'POST',
      '/api/workspace/reload',
      authenticate: true,
    );
    return ApiResponseDto.fromJson(json, WorkspaceDto.fromJson);
  }

  Future<ApiResponseDto<ResponseDto>> execute(ExecuteRequestDto payload) async {
    final json = await _request(
      'POST',
      '/api/execute',
      body: payload.toJson(),
      authenticate: true,
    );
    return ApiResponseDto.fromJson(json, ResponseDto.fromJson);
  }

  void close({bool force = false}) {
    _client.close(force: force);
  }

  Future<JsonMap> _request(
    String method,
    String path, {
    Object? body,
    bool authenticate = false,
  }) async {
    final request = await _client.openUrl(method, _baseUri.resolve(path));
    request.headers.contentType = ContentType.json;
    if (authenticate) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    }
    if (body != null) {
      request.write(jsonEncode(body));
    }

    final response = await request.close();
    final responseText = await response.transform(utf8.decoder).join();
    final decoded = jsonDecode(responseText);
    if (decoded is! JsonMap) {
      throw const FormatException('Expected an API response JSON object');
    }
    return decoded;
  }
}
