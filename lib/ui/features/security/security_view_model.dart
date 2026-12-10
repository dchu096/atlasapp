import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../../data/models/account.dart';
import '../../../data/services/security_service.dart';
import '../../core/widgets/state_view.dart';

/// Drives the Security tab: two-factor setup and teardown, live sessions, and
/// issued API keys (which is where mobile device tokens show up).
class SecurityViewModel extends ChangeNotifier {
  SecurityViewModel({required this._service});

  final SecurityService _service;

  ViewState _state = ViewState.loading;
  Object? _error;
  Account? _account;
  List<PanelSession> _sessions = const [];
  List<ApiKeyInfo> _keys = const [];
  TwoFactorSetup? _setup;
  List<String> _recoveryTokens = const [];
  bool _busy = false;
  String? _notice;

  ViewState get state => _state;
  String? get errorMessage => _error == null ? null : describeFailure(_error!);
  List<PanelSession> get sessions => _sessions;
  List<ApiKeyInfo> get apiKeys => _keys;
  TwoFactorSetup? get setup => _setup;
  List<String> get recoveryTokens => _recoveryTokens;
  bool get isBusy => _busy;
  String? get notice => _notice;
  bool get twoFactorEnabled => _account?.twoFactorEnabled ?? false;

  Future<void> load({required Account account, bool silent = false}) async {
    _account = account;
    if (!silent) {
      _state = ViewState.loading;
      _error = null;
      notifyListeners();
    }
    try {
      final sessions = await _service.sessions();
      final keys = await _service.apiKeys();
      _sessions = sessions;
      _keys = keys;
      _state = ViewState.ready;
      _error = null;
    } on Object catch (error) {
      _error = error;
      _state = viewStateFor(error);
      if (silent && _sessions.isNotEmpty) _state = ViewState.ready;
    }
    notifyListeners();
  }

  Future<void> beginTwoFactorSetup() async {
    await _run(() async {
      _setup = await _service.twoFactorSetup();
      _notice = null;
    });
  }

  Future<void> confirmTwoFactor({
    required String code,
    required String password,
  }) async {
    await _run(() async {
      _recoveryTokens = await _service.enableTwoFactor(
        code: code,
        password: password,
      );
      _setup = null;
      _account = _withTwoFactor(true);
      _notice = 'Two-factor authentication is on. Save your recovery codes.';
    });
  }

  Future<void> disableTwoFactor({required String password}) async {
    await _run(() async {
      await _service.disableTwoFactor(password: password);
      _recoveryTokens = const [];
      _account = _withTwoFactor(false);
      _notice = 'Two-factor authentication is off.';
    });
  }

  void dismissRecoveryTokens() {
    _recoveryTokens = const [];
    notifyListeners();
  }

  Future<void> revokeSession(int id) => _run(() async {
    await _service.revokeSession(id);
    _sessions = _sessions.where((s) => s.id != id).toList();
    _notice = 'Session revoked.';
  });

  Future<void> revokeOtherSessions() => _run(() async {
    final account = _account;
    if (account == null) return;
    await _service.revokeOtherSessions();
    await load(account: account, silent: true);
    _notice = 'Other sessions revoked.';
  });

  Future<void> revokeApiKey(String identifier) => _run(() async {
    await _service.revokeApiKey(identifier);
    _keys = _keys.where((k) => k.identifier != identifier).toList();
    _notice = 'Key revoked.';
  });

  Account? _withTwoFactor(bool enabled) {
    final current = _account;
    if (current == null) return null;
    return Account(
      id: current.id,
      username: current.username,
      isAdmin: current.isAdmin,
      isMaintainer: current.isMaintainer,
      twoFactorEnabled: enabled,
      canAccessAdmin: current.canAccessAdmin,
      staffPermissions: current.staffPermissions,
      email: current.email,
      displayName: current.displayName,
      avatarUrl: current.avatarUrl,
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    _busy = true;
    notifyListeners();
    try {
      await action();
    } on Object catch (error) {
      _notice = describeFailure(error);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }
}
