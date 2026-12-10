import 'package:atlasdart/core/storage/token_vault.dart';
import 'package:atlasdart/data/models/account.dart';
import 'package:atlasdart/data/repositories/auth_repository.dart';
import 'package:atlasdart/data/services/mobile_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _AuthService extends Mock implements MobileAuthService {}

class _AccountService extends Mock implements AccountService {}

/// A real backing store rather than a mock: "the token was cleared" only means
/// something if a subsequent read actually returns nothing.
class _FakeVault implements TokenVault {
  StoredToken? stored;
  int clearCount = 0;
  int writeCount = 0;

  @override
  Future<StoredToken?> read() async => stored;

  @override
  Future<void> write(StoredToken token) async {
    stored = token;
    writeCount++;
  }

  @override
  Future<void> clear() async {
    stored = null;
    clearCount++;
  }
}

void main() {
  const account = Account(
    id: 1,
    username: 'daniel',
    isAdmin: false,
    isMaintainer: false,
  );

  late _AuthService authService;
  late _AccountService accountService;
  late _FakeVault vault;
  late AuthRepository repo;
  late int unauthorizedCalls;

  setUpAll(() {
    registerFallbackValue(const StoredToken(value: ''));
  });

  setUp(() {
    authService = _AuthService();
    accountService = _AccountService();
    vault = _FakeVault();
    repo = AuthRepository(
      authService: authService,
      accountService: accountService,
      vault: vault,
    );
    unauthorizedCalls = 0;
    repo.onUnauthorized = () => unauthorizedCalls++;
    when(() => accountService.me()).thenAnswer((_) async => account);
  });

  group('adoption', () {
    test('refuses to store an empty token', () {
      expect(
        () => repo.adoptFrom(const LoginOutcome.token(token: '')),
        throwsA(isA<StateError>()),
      );
      expect(vault.writeCount, 0);
    });

    test(
      'stores the issued token with its expiry and resolves the account',
      () async {
        final adopted = await repo.adoptFrom(
          LoginOutcome.token(
            token: 'ptlc_live',
            expiresAt: DateTime.utc(2026, 12, 20),
          ),
        );

        expect(adopted.username, 'daniel');
        expect(vault.stored?.value, 'ptlc_live');
        expect(vault.stored?.expiresAt, DateTime.utc(2026, 12, 20));
      },
    );

    test(
      'a challenge outcome is adopted the same way as a direct login',
      () async {
        when(
          () => authService.completeChallenge(
            challengeToken: any(named: 'challengeToken'),
            code: any(named: 'code'),
            recoveryToken: any(named: 'recoveryToken'),
          ),
        ).thenAnswer(
          (_) async => LoginOutcome.token(
            token: 'ptlc_after_2fa',
            expiresAt: DateTime.utc(2026, 12, 21),
          ),
        );

        final adopted = await repo.completeChallenge(
          challengeToken: 'chal',
          code: '123456',
        );

        expect(adopted.username, 'daniel');
        expect(vault.stored?.value, 'ptlc_after_2fa');
      },
    );
  });

  group('token death', () {
    test('an expired stored token is never presented to the panel', () async {
      vault.stored = StoredToken(
        value: 'ptlc_dead',
        expiresAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
      );

      expect(await repo.bearerToken(), isNull);
      expect(unauthorizedCalls, 1);
      expect(vault.stored, isNull);
    });

    test(
      'a token expiring inside the safety margin counts as expired',
      () async {
        vault.stored = StoredToken(
          value: 'ptlc_soon',
          expiresAt: DateTime.now().toUtc().add(const Duration(seconds: 30)),
        );

        expect(await repo.bearerToken(), isNull);
      },
    );

    test('a live token is returned unchanged', () async {
      vault.stored = StoredToken(
        value: 'ptlc_good',
        expiresAt: DateTime.now().toUtc().add(const Duration(days: 3)),
      );

      expect(await repo.bearerToken(), 'ptlc_good');
      expect(unauthorizedCalls, 0);
    });

    test('a 401 clears storage and notifies the session', () async {
      vault.stored = const StoredToken(value: 'ptlc_revoked');

      await repo.handleUnauthorized();

      expect(unauthorizedCalls, 1);
      expect(vault.stored, isNull);
      expect(await repo.bearerToken(), isNull);
    });
  });

  group('session restore', () {
    test(
      'returns null with no stored token, without calling the panel',
      () async {
        expect(await repo.restoreSession(), isNull);
        verifyNever(() => accountService.me());
      },
    );

    test('an expired token is dropped without a network call', () async {
      vault.stored = StoredToken(
        value: 'ptlc_dead',
        expiresAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      );

      expect(await repo.restoreSession(), isNull);
      verifyNever(() => accountService.me());
    });

    test(
      'a revoked token ends signed out instead of stranding the user',
      () async {
        vault.stored = const StoredToken(value: 'ptlc_revoked');
        when(() => accountService.me()).thenThrow(Exception('401'));

        expect(await repo.restoreSession(), isNull);
        expect(vault.stored, isNull);
      },
    );

    test('a valid token restores the account', () async {
      vault.stored = const StoredToken(value: 'ptlc_good');

      expect((await repo.restoreSession())?.username, 'daniel');
    });
  });

  group('logout', () {
    test('revokes remotely then wipes locally', () async {
      vault.stored = const StoredToken(value: 'ptlc_good');
      when(() => authService.logout()).thenAnswer((_) async {});

      await repo.logout();

      verify(() => authService.logout()).called(1);
      expect(vault.stored, isNull);
      expect(vault.clearCount, greaterThan(0));
    });

    test('still wipes local state when the network is dead', () async {
      when(() => authService.logout()).thenThrow(Exception('offline'));

      await repo.logout();

      expect(vault.stored, isNull);
    });
  });
}
