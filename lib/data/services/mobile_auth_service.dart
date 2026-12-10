import '../../config/atlas_env.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/json.dart';
import '../models/account.dart';

/// Outcome of a mobile login attempt: either a usable token, or a challenge the
/// user must answer with a second factor.
class LoginOutcome {
  const LoginOutcome.token({required this.token, this.expiresAt})
    : challengeToken = null,
      expiresIn = null;

  const LoginOutcome.challenge({required this.challengeToken, this.expiresIn})
    : token = null,
      expiresAt = null;

  final String? token;
  final DateTime? expiresAt;
  final String? challengeToken;
  final Duration? expiresIn;

  bool get needsSecondFactor => challengeToken != null;

  factory LoginOutcome.fromEnvelope(Map<String, dynamic> body) {
    final data = asMap(body['data']);
    final token = asString(data['token']);
    if ((token ?? '').isEmpty) {
      return LoginOutcome.challenge(
        challengeToken: asStringOr(data['challenge_token'], ''),
        expiresIn: Duration(seconds: asInt(data['expires_in']) ?? 300),
      );
    }
    return LoginOutcome.token(
      token: token,
      expiresAt: asDate(data['expires_at']),
    );
  }
}

/// Mobile authentication, per BACKEND_CONTRACT.md §1.
///
/// The panel does not expose these endpoints yet. Until it does, this service
/// fails with a network/404 [ApiException], and debug builds fall back to a
/// pasted `ptlc_` key so the rest of the app stays testable.
class MobileAuthService {
  MobileAuthService(this._client);

  final ApiClient _client;

  static const String _prefix = AtlasEnv.mobileAuthPrefix;

  Future<LoginOutcome> login({
    required String user,
    required String password,
    required String deviceName,
  }) {
    return _client
        .post(
          '$_prefix/login',
          body: {
            'user': user,
            'password': password,
            'device_name': deviceName,
            'platform': 'android',
          },
        )
        .then(LoginOutcome.fromEnvelope);
  }

  /// Send exactly one of [code] or [recoveryToken].
  Future<LoginOutcome> completeChallenge({
    required String challengeToken,
    String? code,
    String? recoveryToken,
  }) {
    return _client
        .post(
          '$_prefix/challenge',
          body: {
            'challenge_token': challengeToken,
            if (code != null && code.isNotEmpty) 'authentication_code': code,
            if (recoveryToken != null && recoveryToken.isNotEmpty)
              'recovery_token': recoveryToken,
          },
        )
        .then(LoginOutcome.fromEnvelope);
  }

  /// Revokes only the presenting token. Best-effort: a dead network must not
  /// strand the user, so callers wipe local state regardless.
  Future<void> logout() => _client.post('$_prefix/logout');
}

/// The signed-in identity, read from the endpoint that exists today.
class AccountService {
  AccountService(this._client);

  final ApiClient _client;

  Future<Account> me() => _client
      .get('${AtlasEnv.clientPrefix}/account')
      .then(Account.fromEnvelope);
}
