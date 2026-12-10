import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../../data/models/account.dart';
import '../../../data/repositories/auth_repository.dart';

enum SessionStatus { booting, signedOut, awaitingSecondFactor, signedIn }

/// App-wide authentication state. The router redirects off this, and the API
/// interceptor reports token death into it, so "who is signed in" has exactly
/// one source of truth.
class SessionViewModel extends ChangeNotifier {
  SessionViewModel({required this._auth, required this._deviceName}) {
    _auth.onUnauthorized = reportUnauthorized;
  }

  static const String expiredNotice = 'Your session ended. Sign in again.';

  final AuthRepository _auth;
  final Future<String> Function() _deviceName;

  SessionStatus _status = SessionStatus.booting;
  Account? _account;
  String? _challengeToken;
  String? _notice;
  bool _busy = false;

  SessionStatus get status => _status;
  Account? get account => _account;
  bool get isBusy => _busy;
  String? get notice => _notice;

  bool get isAuthenticated =>
      _status == SessionStatus.signedIn && _account != null;
  bool get awaitingSecondFactor =>
      _status == SessionStatus.awaitingSecondFactor;

  /// Called once at startup; restores a stored token without a network round
  /// trip when there is nothing stored.
  Future<void> bootstrap() async {
    try {
      _account = await _auth.restoreSession();
      _status = _account == null
          ? SessionStatus.signedOut
          : SessionStatus.signedIn;
    } catch (_) {
      _account = null;
      _status = SessionStatus.signedOut;
    }
    _notify();
  }

  /// Returns true when the caller should move on to the second-factor screen.
  Future<bool> submitCredentials({
    required String user,
    required String password,
  }) async {
    return _guard(() async {
      final outcome = await _auth.login(
        user: user.trim(),
        password: password,
        deviceName: await _deviceName(),
      );
      if (outcome.needsSecondFactor) {
        _challengeToken = outcome.challengeToken;
        _status = SessionStatus.awaitingSecondFactor;
        return true;
      }
      _account = await _auth.adoptFrom(outcome);
      _status = SessionStatus.signedIn;
      return false;
    });
  }

  Future<void> submitSecondFactor({String? code, String? recoveryToken}) async {
    final challenge = _challengeToken;
    if (challenge == null) {
      _status = SessionStatus.signedOut;
      _notify();
      return;
    }
    await _guard(() async {
      _account = await _auth.completeChallenge(
        challengeToken: challenge,
        code: code,
        recoveryToken: recoveryToken,
      );
      _challengeToken = null;
      _status = SessionStatus.signedIn;
      return false;
    });
  }

  /// Debug-only shortcut; see [AtlasEnv.allowsManualToken].
  Future<void> useManualToken(String token) async {
    await _guard(() async {
      _account = await _auth.adoptManualToken(token.trim());
      _status = SessionStatus.signedIn;
      return false;
    });
  }

  Future<void> backToPassword() async {
    _challengeToken = null;
    _status = SessionStatus.signedOut;
    _notify();
  }

  Future<void> signOut() async {
    await _auth.logout();
    _account = null;
    _challengeToken = null;
    _status = SessionStatus.signedOut;
    _notify();
  }

  /// Entered from the interceptor when the panel returns 401 or the local
  /// expiry passes. Must be safe to call while a request is unwinding.
  void reportUnauthorized() {
    if (_status == SessionStatus.signedOut) return;
    _account = null;
    _challengeToken = null;
    _notice = expiredNotice;
    _status = SessionStatus.signedOut;
    _notify();
  }

  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    _notify();
  }

  Future<bool> _guard(Future<bool> Function() action) async {
    _busy = true;
    _notice = null;
    _notify();
    try {
      return await action();
    } on Object catch (error) {
      _notice = describeFailure(error);
      _notify();
      rethrow;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _notify() {
    if (_status == SessionStatus.signedIn) _challengeToken = null;
    notifyListeners();
  }
}
