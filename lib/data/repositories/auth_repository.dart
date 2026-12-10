import '../../core/api/session_bridge.dart';
import '../../core/storage/token_vault.dart';
import '../models/account.dart';
import '../services/mobile_auth_service.dart';

/// Owns the credential lifecycle: exchange credentials for a token, persist it
/// securely, restore it, and revoke it. Also the [SessionBridge] the API layer
/// reads, so token state and token-death handling live in exactly one place.
class AuthRepository implements SessionBridge {
  AuthRepository({
    required this._authService,
    required this._accountService,
    required this._vault,
  });

  final MobileAuthService _authService;
  final AccountService _accountService;
  final TokenVault _vault;

  StoredToken? _current;

  /// Set by the session view model; invoked on expiry or revocation, from
  /// inside the interceptor path, so no widget has to notice a 401 itself.
  void Function()? onUnauthorized;

  @override
  Future<String?> bearerToken() async {
    final token = _current ??= await _vault.read();
    if (token == null) return null;
    if (token.isExpired()) {
      await _drop();
      return null;
    }
    return token.value;
  }

  @override
  Future<void> handleUnauthorized() async {
    await _drop();
  }

  Future<LoginOutcome> login({
    required String user,
    required String password,
    required String deviceName,
  }) {
    return _authService.login(
      user: user,
      password: password,
      deviceName: deviceName,
    );
  }

  Future<Account> completeChallenge({
    required String challengeToken,
    String? code,
    String? recoveryToken,
  }) async {
    final outcome = await _authService.completeChallenge(
      challengeToken: challengeToken,
      code: code,
      recoveryToken: recoveryToken,
    );
    return _adopt(outcome);
  }

  /// Debug-only path for exercising the UI against a live panel before the
  /// mobile auth endpoints ship.
  Future<Account> adoptManualToken(String token) async {
    return _adopt(LoginOutcome.token(token: token));
  }

  /// Promotes a completed login outcome into stored credentials.
  Future<Account> adoptFrom(LoginOutcome outcome) => _adopt(outcome);

  Future<Account> _adopt(LoginOutcome outcome) async {
    final token = outcome.token;
    if (token == null || token.isEmpty) {
      throw StateError('Login did not return a token.');
    }
    final stored = StoredToken(value: token, expiresAt: outcome.expiresAt);
    _current = stored;
    await _vault.write(stored);
    return _accountService.me();
  }

  /// Loads the stored token and confirms it is still valid by reading the
  /// account. A revoked or expired token ends up signed out rather than
  /// stranded on a broken screen.
  Future<Account?> restoreSession() async {
    final stored = _current = await _vault.read();
    if (stored == null || stored.isExpired()) {
      await _drop();
      return null;
    }
    try {
      return await _accountService.me();
    } catch (_) {
      await _drop();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      await _authService.logout();
    } catch (_) {
      // A dead network must not strand the user with a live local token.
    }
    await _drop();
  }

  Future<void> _drop() async {
    _current = null;
    await _vault.clear();
    onUnauthorized?.call();
  }
}
