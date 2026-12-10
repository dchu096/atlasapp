import 'package:dio/dio.dart';

enum ApiFailure {
  unauthorized,
  forbidden,
  notFound,
  validation,
  throttled,
  suspended,

  /// 409 — the server is suspended, installing, transferring or its node is
  /// in maintenance, so the action cannot run right now.
  conflict,
  maintenance,
  network,
  timeout,
  cancelled,
  unknown,
}

/// Normalised transport/API error. UI renders these; it never sees DioException.
class ApiException implements Exception {
  const ApiException(
    this.failure,
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
  });

  final ApiFailure failure;
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  bool get requiresReauth => failure == ApiFailure.unauthorized;

  /// The panel's error envelope is `{errors: [{code, detail, meta}]}`.
  factory ApiException.fromDio(DioException error) {
    if (error.type == DioExceptionType.cancel) {
      return const ApiException(ApiFailure.cancelled, 'Request cancelled.');
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const ApiException(
        ApiFailure.timeout,
        'The panel took too long to respond.',
      );
    }
    if (error.type == DioExceptionType.connectionError) {
      return const ApiException(
        ApiFailure.network,
        'Cannot reach the panel. Check your connection and try again.',
      );
    }

    final status = error.response?.statusCode;
    final detail = _firstDetail(error.response?.data);

    return ApiException(
      _failureFor(status, detail?.code),
      detail?.detail ?? _fallbackMessage(status),
      statusCode: status,
      fieldErrors: _fieldErrors(error.response?.data),
    );
  }

  static ApiFailure _failureFor(int? status, String? code) {
    return switch (status) {
      401 => ApiFailure.unauthorized,
      403 => ApiFailure.forbidden,
      404 => ApiFailure.notFound,
      409 => ApiFailure.conflict,
      422 => ApiFailure.validation,
      423 => ApiFailure.suspended,
      429 => ApiFailure.throttled,
      503 => ApiFailure.maintenance,
      _ => switch (code) {
        'TwoFactorAuthRequiredException' => ApiFailure.unauthorized,
        'AccountSuspendedException' => ApiFailure.suspended,
        _ => ApiFailure.unknown,
      },
    };
  }

  static String _fallbackMessage(int? status) => switch (status) {
    401 => 'Your session has expired.',
    403 => 'You do not have permission to do that.',
    404 => 'Not found.',
    422 => 'Please check the details you entered.',
    429 => 'Too many attempts. Wait a moment and retry.',
    503 => 'The panel is under maintenance.',
    _ => 'The panel returned an unexpected error.',
  };

  static _PanelError? _firstDetail(Object? body) {
    if (body is! Map) return null;
    final errors = body['errors'];
    if (errors is List && errors.isNotEmpty && errors.first is Map) {
      final first = (errors.first as Map).cast<String, dynamic>();
      return _PanelError(
        code: first['code'] as String?,
        detail: first['detail'] as String?,
      );
    }
    final message = body['message'];
    return message is String ? _PanelError(detail: message) : null;
  }

  static Map<String, String> _fieldErrors(Object? body) {
    if (body is! Map) return const {};
    final errors = body['errors'];
    if (errors is! List) return const {};
    final out = <String, String>{};
    for (final entry in errors.whereType<Map>()) {
      final meta = entry['meta'];
      if (meta is! Map) continue;
      final source = meta['errors'];
      if (source is! Map) continue;
      source.forEach((field, messages) {
        if (messages is List && messages.isNotEmpty) {
          out['$field'] = messages.first.toString();
        }
      });
    }
    return out;
  }

  @override
  String toString() => 'ApiException(${failure.name}, $message)';
}

/// Human-readable reason for any failure, for banners and state views.
String describeFailure(Object error) {
  if (error is ApiException) return error.message;
  return 'Something went wrong. Please try again.';
}

class _PanelError {
  const _PanelError({this.code, this.detail});
  final String? code;
  final String? detail;
}
