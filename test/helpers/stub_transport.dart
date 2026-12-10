import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:mocktail/mocktail.dart';

class _FakeAdapter extends Mock implements HttpClientAdapter {}

bool _fallbacksRegistered = false;

/// mocktail needs a dummy instance for non-nullable matcher types; registered
/// once so every suite using the transport gets it for free.
void _registerFallbacks() {
  if (_fallbacksRegistered) return;
  registerFallbackValue(RequestOptions(path: '/'));
  _fallbacksRegistered = true;
}

/// Records every outgoing request and replies from a scripted queue, so tests
/// assert on real Dio behaviour (headers, bodies, status handling) without a
/// network or a panel.
class StubTransport {
  StubTransport({Dio? dio}) {
    _registerFallbacks();
    _dio = dio ?? Dio();
    _dio.httpClientAdapter = adapter;
    when(() => adapter.fetch(any(), any(), any()))
        .thenAnswer((invocation) async {
          final options = invocation.positionalArguments[0] as RequestOptions;
          requests.add(options);
          if (failures.isNotEmpty) {
            throw failures.removeAt(0);
          }
          if (responses.isEmpty) {
            return _json(const {}, 200);
          }
          return responses.removeAt(0);
        });
    when(() => adapter.close(force: any(named: 'force'))).thenReturn(null);
  }

  final adapter = _FakeAdapter();
  final List<ResponseBody> responses = [];
  final List<DioException> failures = [];
  final List<RequestOptions> requests = [];

  late final Dio _dio;
  Dio get dio => _dio;

  static ResponseBody _json(Object body, int status) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  void enqueueJson(Object body, {int status = 200}) =>
      responses.add(_json(body, status));

  void enqueueEmpty(int status) =>
      responses.add(ResponseBody.fromBytes(const [], status, headers: {}));

  void enqueueFailure(DioException error) => failures.add(error);

  RequestOptions get last => requests.last;
}

/// Builds the failure a real adapter would raise for a non-2xx response, so the
/// production error mapping path is what gets exercised.
DioException dioFailure({
  required String path,
  required int status,
  Map<String, dynamic>? body,
}) {
  final options = RequestOptions(path: path);
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<Map<String, dynamic>>(
      requestOptions: options,
      statusCode: status,
      data: body,
    ),
  );
}

/// The panel's standard error envelope.
Map<String, dynamic> panelError(String detail, {String? code}) => {
  'errors': [
    {'code': code ?? '', 'detail': detail},
  ],
};
