import 'package:atlasdart/core/api/api_client.dart';
import 'package:atlasdart/core/api/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/stub_transport.dart';

void main() {
  group('ApiClient error mapping', () {
    late StubTransport transport;
    late ApiClient client;

    setUp(() {
      transport = StubTransport();
      client = ApiClient(transport.dio);
    });

    test('returns the decoded body on success', () async {
      transport.enqueueJson({
        'object': 'user',
        'attributes': {'id': 7},
      });

      final body = await client.get('/api/client/account');

      expect(body['attributes']['id'], 7);
      expect(transport.last.path, '/api/client/account');
    });

    test('maps 401 to unauthorized', () async {
      transport.enqueueJson(panelError('Session expired'), status: 401);

      final error = await client
          .get('/api/client')
          .then<ApiException?>((_) => null)
          .catchError((Object e) => e as ApiException);

      expect(error, isNotNull);
      expect(error!.failure, ApiFailure.unauthorized);
      expect(error.requiresReauth, isTrue);
      expect(error.message, 'Session expired');
    });

    test('maps 403 to forbidden', () async {
      transport.enqueueJson(panelError('No permission'), status: 403);
      expect(
        () => client.get('/api/client'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.failure,
            'failure',
            ApiFailure.forbidden,
          ),
        ),
      );
    });

    test(
      'maps 404 to notFound, which is how cross-customer access appears',
      () async {
        // AuthenticateServerAccess throws NotFoundHttpException for another
        // owner's server, so the app must not render it as a generic error.
        transport.enqueueJson(panelError('Not found'), status: 404);
        expect(
          () => client.get('/api/client/servers/another-users-uuid'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.failure,
              'failure',
              ApiFailure.notFound,
            ),
          ),
        );
      },
    );

    test('maps 409 to conflict, distinct from a permissions failure', () async {
      transport.enqueueJson(panelError('Server is suspended'), status: 409);
      expect(
        () => client.post(
          '/api/client/servers/abc/power',
          body: {'signal': 'start'},
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.failure,
            'failure',
            ApiFailure.conflict,
          ),
        ),
      );
    });

    test('captures per-field validation messages', () async {
      transport.enqueueJson({
        'errors': [
          {
            'code': 'ValidationException',
            'detail': 'validation failed',
            'meta': {
              'errors': {
                'user': ['The user field is required.'],
              },
            },
          },
        ],
      }, status: 422);

      final error = await client
          .post('/api/mobile/auth/login', body: {'user': ''})
          .then<ApiException?>((_) => null)
          .catchError((Object e) => e as ApiException);

      expect(error!.failure, ApiFailure.validation);
      expect(error.fieldErrors['user'], 'The user field is required.');
    });

    test('maps 429 to throttled', () async {
      transport.enqueueJson(panelError('Too many'), status: 429);
      expect(
        () => client.get('/api/client'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.failure,
            'failure',
            ApiFailure.throttled,
          ),
        ),
      );
    });

    test('204 answers without a body for power signals', () async {
      transport.enqueueEmpty(204);
      await expectLater(
        client.sendNoContent(
          '/api/client/servers/abc/power',
          method: 'POST',
          body: const {'signal': 'start'},
        ),
        completes,
      );
    });
  });

  group('transport hygiene', () {
    test(
      'never attaches a cookie, which would make the request stateful',
      () async {
        final transport = StubTransport();
        final client = ApiClient(transport.dio);
        transport.enqueueJson({'object': 'user'});

        await client.get('/api/client/account');

        // EnsureStatefulRequests treats a session cookie as a logged-in browser
        // and AuthenticateIPAccess then skips its checks entirely.
        expect(transport.last.headers.containsKey('Cookie'), isFalse);
      },
    );
  });
}
