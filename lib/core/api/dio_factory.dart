import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../config/atlas_env.dart';
import 'session_bridge.dart';

/// Attaches the bearer token, blocks a locally-expired one, and funnels every
/// 401 through [SessionBridge.handleUnauthorized] so no screen has to handle
/// token death itself.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._bridge);

  final SessionBridge _bridge;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _bridge.bearerToken();
    if (token == null || token.isEmpty) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          response: Response(requestOptions: options, statusCode: 401),
        ),
        true,
      );
      return;
    }
    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401) {
      await _bridge.handleUnauthorized();
    }
    handler.next(err);
  }
}

class DioFactory {
  const DioFactory._();

  /// Bare client for unauthenticated calls. Deliberately has no cookie jar: a
  /// session cookie makes the panel treat the request as stateful and skip its
  /// IP checks.
  static Dio base() {
    final dio = Dio(
      BaseOptions(
        baseUrl: AtlasEnv.baseUrl,
        connectTimeout: AtlasEnv.connectTimeout,
        receiveTimeout: AtlasEnv.receiveTimeout,
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
        validateStatus: (status) => status != null && status < 400,
        headers: const {'Accept': 'application/json'},
      ),
    );
    return dio;
  }

  static Dio authenticated(SessionBridge bridge) {
    final dio = base();
    dio.interceptors.add(AuthInterceptor(bridge));
    return dio;
  }

  /// v11's default Android constructor is already KeyStore-backed AES-GCM with
  /// RSA-OAEP key wrapping, so no legacy flag is needed here.
  static FlutterSecureStorage secureStorage() {
    return const FlutterSecureStorage(aOptions: AndroidOptions());
  }
}
