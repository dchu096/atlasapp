import 'package:atlasdart/core/api/api_exception.dart';
import 'package:atlasdart/data/models/account.dart';
import 'package:atlasdart/data/repositories/auth_repository.dart';
import 'package:atlasdart/data/services/mobile_auth_service.dart';
import 'package:atlasdart/ui/features/session/session_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _AuthRepo extends Mock implements AuthRepository {}

void main() {
  const account = Account(
    id: 1,
    username: 'daniel',
    isAdmin: false,
    isMaintainer: false,
  );

  late _AuthRepo repo;
  late SessionViewModel session;

  setUpAll(() {
    registerFallbackValue(const LoginOutcome.token(token: ''));
  });

  setUp(() {
    repo = _AuthRepo();
    when(() => repo.restoreSession()).thenAnswer((_) async => null);
    session = SessionViewModel(
      auth: repo,
      deviceName: () async => 'Test device',
    );
  });

  test('starts in booting so the router can show a splash', () {
    expect(session.status, SessionStatus.booting);
    expect(session.isAuthenticated, isFalse);
  });

  test('bootstrap with no stored session lands on login', () async {
    await session.bootstrap();

    expect(session.status, SessionStatus.signedOut);
    expect(session.isAuthenticated, isFalse);
  });

  test('bootstrap restores a live token', () async {
    when(() => repo.restoreSession()).thenAnswer((_) async => account);

    await session.bootstrap();

    expect(session.status, SessionStatus.signedIn);
    expect(session.account?.username, 'daniel');
  });

  test('a 2FA account moves to the challenge step, not signed in', () async {
    when(
      () => repo.login(
        user: any(named: 'user'),
        password: any(named: 'password'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer(
      (_) async => const LoginOutcome.challenge(challengeToken: 'chal'),
    );
    var notified = 0;
    session.addListener(() => notified++);

    final needsSecondFactor = await session.submitCredentials(
      user: 'daniel',
      password: 'hunter2',
    );

    expect(needsSecondFactor, isTrue);
    expect(session.status, SessionStatus.awaitingSecondFactor);
    expect(session.awaitingSecondFactor, isTrue);
    expect(session.isAuthenticated, isFalse);
    expect(notified, greaterThan(0));
  });

  test('a direct login signs the user in', () async {
    when(
      () => repo.login(
        user: any(named: 'user'),
        password: any(named: 'password'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer((_) async => const LoginOutcome.token(token: 'ptlc_x'));
    when(() => repo.adoptFrom(any())).thenAnswer((_) async => account);

    final needsSecondFactor = await session.submitCredentials(
      user: 'daniel',
      password: 'hunter2',
    );

    expect(needsSecondFactor, isFalse);
    expect(session.status, SessionStatus.signedIn);
  });

  test('a bad password reports the failure and stays signed out', () async {
    await session.bootstrap();
    when(
      () => repo.login(
        user: any(named: 'user'),
        password: any(named: 'password'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer(
      (_) async => throw const ApiException(
        ApiFailure.validation,
        'These credentials do not match our records.',
      ),
    );

    await expectLater(
      session.submitCredentials(user: 'daniel', password: 'wrong'),
      throwsA(isA<ApiException>()),
    );

    expect(session.notice, 'These credentials do not match our records.');
    expect(session.status, SessionStatus.signedOut);
    expect(session.isBusy, isFalse);
  });

  test('a wrong 2FA code keeps the user on the challenge screen', () async {
    when(
      () => repo.login(
        user: any(named: 'user'),
        password: any(named: 'password'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer(
      (_) async => const LoginOutcome.challenge(challengeToken: 'chal'),
    );
    when(
      () => repo.completeChallenge(
        challengeToken: any(named: 'challengeToken'),
        code: any(named: 'code'),
        recoveryToken: any(named: 'recoveryToken'),
      ),
    ).thenAnswer(
      (_) async =>
          throw const ApiException(ApiFailure.validation, 'Checkpoint failed.'),
    );

    await session.submitCredentials(user: 'daniel', password: 'hunter2');
    await expectLater(
      session.submitSecondFactor(code: '000000'),
      throwsA(isA<ApiException>()),
    );

    expect(session.status, SessionStatus.awaitingSecondFactor);
    expect(session.notice, 'Checkpoint failed.');
  });

  test('a valid 2FA code completes the sign-in', () async {
    when(
      () => repo.login(
        user: any(named: 'user'),
        password: any(named: 'password'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer(
      (_) async => const LoginOutcome.challenge(challengeToken: 'chal'),
    );
    when(
      () => repo.completeChallenge(
        challengeToken: any(named: 'challengeToken'),
        code: any(named: 'code'),
        recoveryToken: any(named: 'recoveryToken'),
      ),
    ).thenAnswer((_) async => account);

    await session.submitCredentials(user: 'daniel', password: 'hunter2');
    await session.submitSecondFactor(code: '123456');

    expect(session.status, SessionStatus.signedIn);
    verify(
      () => repo.completeChallenge(
        challengeToken: 'chal',
        code: '123456',
        recoveryToken: null,
      ),
    ).called(1);
  });

  test('token death drops the session and explains why', () async {
    when(
      () => repo.login(
        user: any(named: 'user'),
        password: any(named: 'password'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer((_) async => const LoginOutcome.token(token: 'ptlc_x'));
    when(() => repo.adoptFrom(any())).thenAnswer((_) async => account);
    await session.submitCredentials(user: 'daniel', password: 'hunter2');
    expect(session.isAuthenticated, isTrue);

    // This is exactly what AuthInterceptor calls when the panel answers 401;
    // auth_interceptor_test.dart covers that wiring.
    session.reportUnauthorized();

    expect(session.status, SessionStatus.signedOut);
    expect(session.account, isNull);
    expect(session.notice, SessionViewModel.expiredNotice);
  });

  test('sign-out clears everything and returns to login', () async {
    when(
      () => repo.login(
        user: any(named: 'user'),
        password: any(named: 'password'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer((_) async => const LoginOutcome.token(token: 'ptlc_x'));
    when(() => repo.adoptFrom(any())).thenAnswer((_) async => account);
    when(() => repo.logout()).thenAnswer((_) async {});
    await session.submitCredentials(user: 'daniel', password: 'hunter2');

    await session.signOut();

    expect(session.status, SessionStatus.signedOut);
    expect(session.account, isNull);
    verify(() => repo.logout()).called(1);
  });
}
