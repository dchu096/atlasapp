import 'package:atlasdart/core/api/api_client.dart';
import 'package:atlasdart/core/api/api_exception.dart';
import 'package:atlasdart/core/api/dio_factory.dart';
import 'package:atlasdart/core/api/session_bridge.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/stub_transport.dart';

class _Bridge extends Mock implements SessionBridge {}

void main() {
  setUpAll(() {
    registerFallbackValue(RequestOptions(path: '/'));
  });

  late _Bridge bridge;
  late StubTransport transport;
  late ApiClient client;

  setUp(() {
    bridge = _Bridge();
    transport = StubTransport(dio: DioFactory.authenticated(bridge));
    client = ApiClient(transport.dio);
    when(() => bridge.handleUnauthorized()).thenAnswer((_) async {});
  });

  test('attaches the bearer token to every client API call', () async {
    when(() => bridge.bearerToken()).thenAnswer((_) async => 'ptlc_secret');
    transport.enqueueJson({
      'object': 'user',
      'attributes': {'id': 1},
    });

    await client.get('/api/client/account');

    expect(transport.last.headers['Authorization'], 'Bearer ptlc_secret');
  });

  test('sends no cookie header alongside the token', () async {
    when(() => bridge.bearerToken()).thenAnswer((_) async => 'ptlc_secret');
    transport.enqueueJson({'object': 'user'});

    await client.get('/api/client');

    expect(transport.last.headers.containsKey('Cookie'), isFalse);
  });

  test('a signed-out client is rejected before the request leaves', () async {
    when(() => bridge.bearerToken()).thenAnswer((_) async => null);

    await expectLater(client.get('/api/client'), throwsA(isA<ApiException>()));
    expect(transport.requests, isEmpty);
  });

  test('a 401 reports unauthorized to the session exactly once', () async {
    when(() => bridge.bearerToken()).thenAnswer((_) async => 'ptlc_dead');
    transport.enqueueJson(panelError('Unauthenticated'), status: 401);

    await expectLater(client.get('/api/client'), throwsA(isA<ApiException>()));

    verify(() => bridge.handleUnauthorized()).called(1);
  });

  test('a 403 does not sign the user out', () async {
    when(() => bridge.bearerToken()).thenAnswer((_) async => 'ptlc_live');
    transport.enqueueJson(panelError('Forbidden'), status: 403);

    await expectLater(
      client.get('/api/client/servers/not-yours'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.failure,
          'failure',
          ApiFailure.forbidden,
        ),
      ),
    );

    verifyNever(() => bridge.handleUnauthorized());
  });

  test('a 500 does not sign the user out', () async {
    when(() => bridge.bearerToken()).thenAnswer((_) async => 'ptlc_live');
    transport.enqueueJson(panelError('Boom'), status: 500);

    await expectLater(client.get('/api/client'), throwsA(isA<ApiException>()));

    verifyNever(() => bridge.handleUnauthorized());
  });
}
