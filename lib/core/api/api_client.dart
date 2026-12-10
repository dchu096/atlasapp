import 'package:dio/dio.dart';

import 'api_exception.dart';

/// Thin, error-normalising wrapper around Dio. Returns raw decoded JSON; each
/// repository decides how to unwrap the panel envelope.
class ApiClient {
  ApiClient(this._dio);

  final Dio _dio;

  Dio get raw => _dio;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) {
    return _send(
      () => _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      ),
    );
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) {
    return _send(
      () => _dio.post<Map<String, dynamic>>(
        path,
        data: body,
        queryParameters: query,
      ),
    );
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) {
    return _send(
      () => _dio.put<Map<String, dynamic>>(
        path,
        data: body,
        queryParameters: query,
      ),
    );
  }

  Future<Map<String, dynamic>> delete(String path, {Object? body}) {
    return _send(() => _dio.delete<Map<String, dynamic>>(path, data: body));
  }

  /// For endpoints that answer 204, such as the power signal route.
  Future<void> sendNoContent(
    String path, {
    required String method,
    Object? body,
  }) {
    return _sendVoid(
      () => _dio.request<void>(
        path,
        data: body,
        options: Options(method: method),
      ),
    );
  }

  Future<Map<String, dynamic>> _send(
    Future<Response<Map<String, dynamic>>> Function() request,
  ) async {
    try {
      final response = await request();
      return response.data ?? const {};
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> _sendVoid(Future<Response<void>> Function() request) async {
    try {
      await request();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
