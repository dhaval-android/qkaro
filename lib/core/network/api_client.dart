import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../error/app_exception.dart';

/// Shared HTTP client wrapper built on [Dio] supporting QKaro JSON-RPC 2.0 POST APIs.
class ApiClient {
  static const JsonEncoder _prettyJsonEncoder = JsonEncoder.withIndent('  ');

  /// Creates an [ApiClient] configured with [AppConfig] defaults or a custom [dio].
  ApiClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: AppConfig.connectTimeout,
                receiveTimeout: AppConfig.receiveTimeout,
                headers: const <String, dynamic>{
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _onRequest,
        onResponse: _onResponse,
        onError: _onError,
      ),
    );
  }

  final Dio _dio;

  /// Attaches standard request metadata and logs outbound JSON requests in debug mode.
  void _onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      _logPayloadBlock(
        '[API] --> ${options.method} ${options.uri}',
        options.data,
        label: 'Request JSON:',
      );
    }
    handler.next(options);
  }

  /// Logs inbound HTTP JSON responses in debug mode for console and Android Logcat.
  void _onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      _logPayloadBlock(
        '[API] <-- ${response.statusCode ?? ''} ${response.requestOptions.uri}',
        response.data,
        label: 'Response JSON:',
      );
    }
    handler.next(response);
  }

  /// Logs HTTP errors and server error JSON payloads in debug mode before mapping.
  void _onError(DioException error, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      _logPayloadBlock(
        '[API] <-- ERROR ${error.response?.statusCode ?? '-'} ${error.requestOptions.uri}: ${error.message ?? error.type.name}',
        error.response?.data,
        label: 'Error Response:',
      );
    }
    handler.next(error);
  }

  /// Formats [payload] as pretty-printed JSON when valid, preserving raw strings
  /// otherwise, and emits line-by-line chunks safe for Android Logcat limits.
  void _logPayloadBlock(
    String header,
    dynamic payload, {
    required String label,
  }) {
    debugPrint(header);
    if (payload == null) return;
    debugPrint(label);
    final formatted = formatPayloadForLog(payload);
    for (final line in formatted.split('\n')) {
      if (line.length <= 800) {
        debugPrint(line);
      } else {
        for (var i = 0; i < line.length; i += 800) {
          final end = (i + 800 < line.length) ? i + 800 : line.length;
          debugPrint(line.substring(i, end));
        }
      }
    }
  }

  /// Formats [payload] as indented JSON when [payload] is JSON-encodable or a
  /// valid JSON string; otherwise returns its raw string representation.
  @visibleForTesting
  static String formatPayloadForLog(dynamic payload) {
    if (payload == null) return '';
    try {
      if (payload is String) {
        final trimmed = payload.trim();
        if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
          final decoded = jsonDecode(trimmed);
          return _prettyJsonEncoder.convert(decoded);
        }
        return payload;
      }
      if (payload is Map || payload is List) {
        return _prettyJsonEncoder.convert(payload);
      }
      return payload.toString();
    } catch (_) {
      return payload.toString();
    }
  }

  /// Executes an Odoo-style JSON-RPC 2.0 `POST` request to [path] with [params].
  ///
  /// Wraps [params] inside `{"jsonrpc": "2.0", "params": ...}` (including
  /// `"method": method` when supplied), unwraps `result[0]` / `result` map / bool,
  /// validates success flags, and throws a typed [AppException] on errors.
  Future<Map<String, dynamic>> postJsonRpc(
    String path, {
    required Map<String, dynamic> params,
    String? method,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: <String, dynamic>{
          'jsonrpc': '2.0',
          'method': ?method,
          'params': params,
        },
      );

      final raw = response.data ?? <String, dynamic>{};

      // Handle top-level JSON-RPC error object returned with HTTP 200.
      if (raw['error'] is Map<String, dynamic>) {
        final rpcError = raw['error'] as Map<String, dynamic>;
        final dataMap = rpcError['data'] as Map<String, dynamic>?;
        final message = (dataMap?['message'] as String?) ??
            (rpcError['message'] as String?) ??
            'Server returned a JSON-RPC error.';
        throw NetworkException(message, code: 'JSONRPC_ERROR');
      }

      dynamic node = raw['result'];
      for (var depth = 0; depth < 4; depth++) {
        if (node is List && node.isNotEmpty) {
          node = node.first;
          continue;
        }
        if (node is Map<String, dynamic> &&
            (node['result'] is List || node['result'] is Map)) {
          node = node['result'];
          continue;
        }
        break;
      }

      Map<String, dynamic>? payload;
      if (node is Map<String, dynamic>) {
        payload = node;
      } else if (node is bool) {
        if (!node) {
          throw const NotFoundException(
            'Request returned false from QKaro server.',
            code: 'API_RESULT_FAILED',
          );
        }
        payload = const <String, dynamic>{'result': 'success'};
      }

      if (payload == null) {
        throw const NotFoundException(
          'Unexpected empty response from QKaro server.',
          code: 'EMPTY_RESULT',
        );
      }

      final status =
          (payload['result'] ?? payload['status'])?.toString().toLowerCase();
      final bool explicitlyFailed = payload['success'] == false ||
          (status != null &&
              status != 'success' &&
              status != 'true' &&
              status != 'ok' &&
              status != '200');
      final String? inlineError =
          payload['error'] is String ? payload['error'] as String : null;
      if (explicitlyFailed ||
          (inlineError != null && inlineError.trim().isNotEmpty)) {
        final msg =
            (payload['message'] ?? payload['error'] ?? payload['msg'])
                ?.toString();
        final resolvedMessage = (msg != null && msg.trim().isNotEmpty)
            ? msg.trim()
            : 'Request failed with status "${status ?? 'error'}".';
        throw _classifyRpcFailure(resolvedMessage);
      }

      return payload;
    } on AppException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  /// Classifies a backend `"result": "unsuccess"` error message into a typed [AppException].
  AppException _classifyRpcFailure(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('login or password') ||
        lower.contains('access denied') ||
        lower.contains('invalid user token') ||
        lower.contains('invalid token') ||
        lower.contains('unauthorized') ||
        lower.contains('token expired')) {
      return AuthException(message, code: 'AUTH_FAILED');
    }
    if (lower.contains('duplicate') ||
        lower.contains('already exists') ||
        lower.contains('already registered') ||
        lower.contains('missing parameter') ||
        lower.contains('required') ||
        lower.contains('mismatch') ||
        lower.contains('do not match') ||
        lower.contains('invalid')) {
      return ValidationException(message, code: 'VALIDATION_ERROR');
    }
    return NotFoundException(message, code: 'API_RESULT_FAILED');
  }

  /// Converts a [DioException] into a domain-friendly [AppException].
  AppException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final serverMessage = _extractServerMessage(error.response?.data);

    if (statusCode == 401 || statusCode == 403) {
      return AuthException(
        serverMessage ?? 'Session expired or unauthorized. Please sign in again.',
        code: 'UNAUTHORIZED',
        cause: error,
      );
    }

    if (statusCode == 404) {
      return NotFoundException(
        serverMessage ?? 'The requested salon or token could not be found.',
        code: 'NOT_FOUND',
        cause: error,
      );
    }

    if (statusCode == 400 || statusCode == 422) {
      return ValidationException(
        serverMessage ?? 'Please check the submitted details and try again.',
        code: 'VALIDATION_ERROR',
        cause: error,
      );
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return NetworkException(
        'Connection timed out. Please check your internet connection.',
        code: 'TIMEOUT',
        statusCode: statusCode,
        cause: error,
      );
    }

    return NetworkException(
      serverMessage ?? 'Unable to reach QKaro servers. Please try again.',
      code: 'NETWORK_ERROR',
      statusCode: statusCode,
      cause: error,
    );
  }

  /// Extracts a human-readable error message from a dynamic API error payload.
  String? _extractServerMessage(dynamic data) {
    if (data is Map<String, dynamic>) {
      final message = data['message'] ?? data['error'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
    }
    return null;
  }
}
