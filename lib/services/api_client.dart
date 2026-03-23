import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => 'ApiException(statusCode: $statusCode, message: $message)';
}

class ApiResponse<T> {
  final bool success;
  final String errorMessage;
  final T? data;

  const ApiResponse({required this.success, required this.errorMessage, required this.data});

  static ApiResponse<R> fromJson<R>(
    Map<String, dynamic> json, {
    required R Function(Object? raw) parseData,
  }) {
    return ApiResponse<R>(
      success: (json['success'] ?? false) as bool,
      errorMessage: (json['errorMessage'] ?? '') as String,
      data: json.containsKey('data') ? parseData(json['data']) : null,
    );
  }
}

class ApiClient {
  final String baseUrl;
  final int empresaId;
  final http.Client _client;
  String? _bearerToken;
  final Future<void> Function(int statusCode)? _onUnauthorized;

  ApiClient({
    required this.baseUrl,
    required this.empresaId,
    Future<void> Function(int statusCode)? onUnauthorized,
    http.Client? client,
  })  : _client = client ?? http.Client(),
        _onUnauthorized = onUnauthorized;

  void _handleAuthFailureIfNeeded(http.Response res, Uri uri) {
    if (res.statusCode == 401 || res.statusCode == 403) {
      debugPrint('ApiClient auth failure (HTTP ${res.statusCode}) for $uri -> triggering logout');
      final cb = _onUnauthorized;
      if (cb != null) unawaited(cb(res.statusCode));
    }
  }

  /// Sets the access token to be sent on every request as:
  /// Authorization: Bearer <token>
  ///
  /// Pass null/empty to remove the header.
  void setBearerToken(String? token) {
    final trimmed = token?.trim();
    _bearerToken = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  Uri _uri(String path) {
    final normalizedBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$normalizedBase$normalizedPath');
  }

  ApiResponse<R> _decodeAndValidate<R>(
    http.Response res,
    Uri uri, {
    required R Function(Object? raw) parseData,
  }) {
    final decodedBody = utf8.decode(res.bodyBytes);
    final bodyTrimmed = decodedBody.trim();

    if (bodyTrimmed.isEmpty) {
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ApiException('Erro HTTP ${res.statusCode}.', statusCode: res.statusCode);
      }
      return ApiResponse<R>(success: true, errorMessage: '', data: parseData(null));
    }

    Map<String, dynamic>? decodedMap;
    try {
      final decoded = jsonDecode(bodyTrimmed);
      if (decoded is Map<String, dynamic>) decodedMap = decoded;
    } catch (_) {
      // Some backends return plain text/HTML on errors. Keep it readable.
      final preview = bodyTrimmed.length > 280 ? '${bodyTrimmed.substring(0, 280)}…' : bodyTrimmed;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ApiException('Erro HTTP ${res.statusCode}: $preview', statusCode: res.statusCode);
      }
      return ApiResponse<R>(success: true, errorMessage: '', data: parseData(null));
    }

    if (decodedMap == null) {
      throw ApiException('Resposta inválida do servidor.', statusCode: res.statusCode);
    }

    final apiRes = ApiResponse.fromJson<R>(decodedMap, parseData: parseData);

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(apiRes.errorMessage.isNotEmpty ? apiRes.errorMessage : 'Erro HTTP ${res.statusCode}.', statusCode: res.statusCode);
    }

    if (!apiRes.success) {
      throw ApiException(apiRes.errorMessage.isNotEmpty ? apiRes.errorMessage : 'Falha na requisição.', statusCode: res.statusCode);
    }

    return apiRes;
  }

  Future<ApiResponse<Map<String, dynamic>>> postJson(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
  }) async {
    final uri = _uri(path);
    try {
      final res = await _client.post(
        uri,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
        body: jsonEncode(body),
      );

      debugPrint('ApiClient POST $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Map<String, dynamic>>(res, uri, parseData: (raw) => raw is Map<String, dynamic> ? raw : <String, dynamic>{});
    } catch (e) {
      debugPrint('ApiClient POST $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  /// POST com body JSON, retornando `data` como qualquer tipo (Map/List/null).
  /// Útil para endpoints onde `data` não é um objeto.
  Future<ApiResponse<Object?>> postAny(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
  }) async {
    final uri = _uri(path);
    try {
      final res = await _client.post(
        uri,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
        body: jsonEncode(body),
      );

      debugPrint('ApiClient POST(any) $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Object?>(res, uri, parseData: (raw) => raw);
    } catch (e) {
      debugPrint('ApiClient POST(any) $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  /// POST sem body (Content-Length: 0). Útil para endpoints como `/validartoken`.
  Future<ApiResponse<Map<String, dynamic>>> postEmpty(
    String path, {
    Map<String, String>? headers,
  }) async {
    final uri = _uri(path);
    try {
      final res = await _client.post(
        uri,
        headers: {
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
      );

      debugPrint('ApiClient POST(empty) $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Map<String, dynamic>>(res, uri, parseData: (raw) => raw is Map<String, dynamic> ? raw : <String, dynamic>{});
    } catch (e) {
      debugPrint('ApiClient POST(empty) $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> putJson(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) async {
    final baseUri = _uri(path);
    final uri = queryParameters == null ? baseUri : baseUri.replace(queryParameters: queryParameters);
    try {
      final res = await _client.put(
        uri,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
        body: body == null ? null : jsonEncode(body),
      );

      debugPrint('ApiClient PUT $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Map<String, dynamic>>(res, uri, parseData: (raw) => raw is Map<String, dynamic> ? raw : <String, dynamic>{});
    } catch (e) {
      debugPrint('ApiClient PUT $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  /// PUT com body JSON opcional, retornando `data` como qualquer tipo (Map/List/null).
  Future<ApiResponse<Object?>> putAny(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) async {
    final baseUri = _uri(path);
    final uri = queryParameters == null ? baseUri : baseUri.replace(queryParameters: queryParameters);
    try {
      final res = await _client.put(
        uri,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
        body: body == null ? null : jsonEncode(body),
      );

      debugPrint('ApiClient PUT(any) $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Object?>(res, uri, parseData: (raw) => raw);
    } catch (e) {
      debugPrint('ApiClient PUT(any) $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  /// DELETE com body JSON opcional, retornando `data` como qualquer tipo (Map/List/null).
  Future<ApiResponse<Object?>> deleteAny(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) async {
    final baseUri = _uri(path);
    final uri = queryParameters == null ? baseUri : baseUri.replace(queryParameters: queryParameters);
    try {
      final res = await _client.delete(
        uri,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
        body: body == null ? null : jsonEncode(body),
      );

      debugPrint('ApiClient DELETE(any) $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Object?>(res, uri, parseData: (raw) => raw);
    } catch (e) {
      debugPrint('ApiClient DELETE(any) $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> getJson(
    String path, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) async {
    final baseUri = _uri(path);
    final uri = queryParameters == null ? baseUri : baseUri.replace(queryParameters: queryParameters);
    try {
      final res = await _client.get(
        uri,
        headers: {
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
      );

      debugPrint('ApiClient GET $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Map<String, dynamic>>(res, uri, parseData: (raw) => raw is Map<String, dynamic> ? raw : <String, dynamic>{});
    } catch (e) {
      debugPrint('ApiClient GET $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  Future<ApiResponse<Object?>> getAny(
    String path, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) async {
    final baseUri = _uri(path);
    final uri = queryParameters == null ? baseUri : baseUri.replace(queryParameters: queryParameters);
    try {
      final res = await _client.get(
        uri,
        headers: {
          'accept': 'application/json',
          'empresaId': empresaId.toString(),
          if (_bearerToken != null) 'Authorization': 'Bearer $_bearerToken',
          ...?headers,
        },
      );

      debugPrint('ApiClient GET $uri -> HTTP ${res.statusCode}');
      _handleAuthFailureIfNeeded(res, uri);
      return _decodeAndValidate<Object?>(res, uri, parseData: (raw) => raw);
    } catch (e) {
      debugPrint('ApiClient GET $uri failed: $e');
      if (e is ApiException) rethrow;
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  void dispose() => _client.close();
}
