import 'package:atlasdart/core/api/api_client.dart';
import 'package:atlasdart/core/api/api_exception.dart';
import 'package:atlasdart/data/services/mobile_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/stub_transport.dart';

/// Pins the client side of the contract in BACKEND_CONTRACT.md §1. If the
/// backend agent changes a field name, one of these fails.
void main() {
  late StubTransport transport;
  late MobileAuthService service;

  setUp(() {
    transport = StubTransport();
    service = MobileAuthService(ApiClient(transport.dio));
  });

  test('login posts credentials, the device label and the platform', () async {
    transport.enqueueJson({
      'data': {'complete': false, 'challenge_token': 'chal', 'expires_in': 300},
    });

    final outcome = await service.login(
      user: 'daniel@example.com',
      password: 'hunter2',
      deviceName: 'Pixel 8',
    );

    expect(transport.last.method, 'POST');
    expect(transport.last.path, '/api/mobile/auth/login');
    expect(transport.last.data, {
      'user': 'daniel@example.com',
      'password': 'hunter2',
      'device_name': 'Pixel 8',
      'platform': 'android',
    });
    expect(outcome.needsSecondFactor, isTrue);
    expect(outcome.challengeToken, 'chal');
    expect(outcome.expiresIn, const Duration(seconds: 300));
  });

  test('a complete login yields the assembled bearer token', () async {
    transport.enqueueJson({
      'data': {
        'complete': true,
        'token': 'ptlc_0123456789abcdef0123456789abcdef0123456789',
        'expires_at': '2026-12-20T09:00:00Z',
      },
    });

    final outcome = await service.login(
      user: 'u',
      password: 'p',
      deviceName: 'd',
    );

    expect(outcome.needsSecondFactor, isFalse);
    expect(outcome.token, startsWith('ptlc_'));
    expect(outcome.expiresAt, DateTime.utc(2026, 12, 20, 9));
  });

  test('challenge sends exactly one credential field', () async {
    transport.enqueueJson({
      'data': {'complete': true, 'token': 'ptlc_x'},
    });

    await service.completeChallenge(challengeToken: 'chal', code: '123456');

    expect(transport.last.path, '/api/mobile/auth/challenge');
    expect(transport.last.data, {
      'challenge_token': 'chal',
      'authentication_code': '123456',
    });
  });

  test('a recovery code is sent under its own key', () async {
    transport.enqueueJson({
      'data': {'complete': true, 'token': 'ptlc_x'},
    });

    await service.completeChallenge(
      challengeToken: 'chal',
      recoveryToken: 'aaaa-bbbb',
    );

    expect(transport.last.data, {
      'challenge_token': 'chal',
      'recovery_token': 'aaaa-bbbb',
    });
  });

  test('logout targets the dedicated endpoint', () async {
    transport.enqueueEmpty(204);

    await service.logout();

    expect(transport.last.path, '/api/mobile/auth/logout');
  });

  test(
    'suspended accounts surface as a suspension failure, not a retry',
    () async {
      transport.enqueueJson(
        panelError(
          'This account is suspended.',
          code: 'AccountSuspendedException',
        ),
        status: 423,
      );

      await expectLater(
        service.login(user: 'u', password: 'duress-pin', deviceName: 'd'),
        throwsA(isA<ApiException>()),
      );
    },
  );
}
