import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../config/atlas_env.dart';
import '../../../core/api/api_exception.dart';
import '../../../data/models/power_signal.dart';
import '../../../data/models/server.dart';
import '../../../data/models/server_usage.dart';
import '../../../data/repositories/server_repository.dart';
import '../../core/widgets/state_view.dart';

class ServerDetailViewModel extends ChangeNotifier {
  ServerDetailViewModel({
    required this._repository,
    required this.identifier,
    this._pollInterval = AtlasEnv.resourcePollInterval,
  });

  final ServerRepository _repository;
  final String identifier;
  final Duration _pollInterval;

  Server? _server;
  ServerUsage? _usage;
  ViewState _state = ViewState.loading;
  Object? _error;
  PowerSignal? _pendingSignal;
  String? _actionError;
  Timer? _timer;

  Server? get server => _server;
  ServerUsage? get usage => _usage;
  ViewState get state => _state;
  String? get errorMessage => _error == null ? null : describeFailure(_error!);

  /// Disables the power buttons while a signal is in flight, and whenever the
  /// panel says the server is in a state that forbids them.
  bool get canSendPower =>
      _pendingSignal == null && (_server?.canControlPower ?? false);

  PowerSignal? get pendingSignal => _pendingSignal;
  String? get actionError => _actionError;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      _state = ViewState.loading;
      _error = null;
      notifyListeners();
    }
    try {
      final (server, usage) = await _repository.detailWithUsage(identifier);
      _server = server;
      _usage = usage;
      _state = ViewState.ready;
      _error = null;
      if (server.status.blocksActions) {
        // Live stats are meaningless, and polling a suspended or installing
        // server just burns the client request budget.
        _stopPolling();
      } else {
        _startPolling();
      }
    } on Object catch (error) {
      _error = error;
      _state = viewStateFor(error);
    }
    notifyListeners();
  }

  Future<void> sendPower(PowerSignal signal) async {
    if (!canSendPower) return;
    _pendingSignal = signal;
    _actionError = null;
    notifyListeners();
    try {
      await _repository.sendPower(identifier, signal);
      // The daemon takes a moment to settle; refresh once immediately, then let
      // the poller track it.
      await load(silent: true);
    } on Object catch (error) {
      _actionError = describeFailure(error);
    } finally {
      _pendingSignal = null;
      notifyListeners();
    }
  }

  void _startPolling() {
    _timer ??= Timer.periodic(_pollInterval, (_) => _poll());
  }

  void _stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _poll() async {
    try {
      _usage = await _repository.usage(identifier);
      _actionError = null;
      notifyListeners();
    } on Object {
      // A single missed poll must not tear down the screen the user is looking
      // at; the next tick retries.
    }
  }

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }
}
