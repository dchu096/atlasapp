import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../../data/models/power_signal.dart';
import '../../../data/models/server_usage.dart';
import '../../../data/services/console_socket.dart';

/// Console state: a bounded scrollback plus the live status/stats the socket
/// pushes. Keeping a cap matters — a busy Minecraft server will otherwise grow
/// the list without limit while the app sits open.
class ConsoleViewModel extends ChangeNotifier {
  ConsoleViewModel({required this._socket, this.maxLines = 500}) {
    _subs.addAll([
      _socket.lines.listen(_onLine),
      _socket.state.listen(_onState),
      _socket.status.listen(_onStatus),
      _socket.stats.listen(_onStats),
    ]);
  }

  final ConsoleSocket _socket;
  final int maxLines;
  final List<StreamSubscription<dynamic>> _subs = [];
  final Queue<ConsoleLine> _lines = Queue();

  SocketState _state = SocketState.disconnected;
  PowerState _power = PowerState.unknown;
  ServerUsage? _usage;
  String? _error;

  List<ConsoleLine> get lines => _lines.toList();
  SocketState get state => _state;
  PowerState get power => _power;
  ServerUsage? get usage => _usage;
  String? get error => _error;
  bool get isConnected => _state == SocketState.connected;

  Future<void> connect(String identifier) => _socket.connect(identifier);

  void send(String command) {
    _socket.sendCommand(command);
    _error = null;
  }

  void clear() {
    _lines.clear();
    notifyListeners();
  }

  void retry(String identifier) {
    _error = null;
    notifyListeners();
    _socket.connect(identifier);
  }

  void _onLine(ConsoleLine line) {
    _lines.addLast(line);
    while (_lines.length > maxLines) {
      _lines.removeFirst();
    }
    if (line.kind == ConsoleLineKind.error) _error = line.text;
    notifyListeners();
  }

  void _onState(SocketState next) {
    _state = next;
    if (next == SocketState.connected) _error = null;
    notifyListeners();
  }

  void _onStatus(PowerState next) {
    _power = next;
    notifyListeners();
  }

  void _onStats(ServerUsage next) {
    // Merge the socket's stats with the power state the socket reported, since
    // the stats frame itself carries no state.
    _usage = ServerUsage(
      state: _power,
      isSuspended: next.isSuspended,
      memoryBytes: next.memoryBytes,
      cpuAbsolute: next.cpuAbsolute,
      diskBytes: next.diskBytes,
      networkRxBytes: next.networkRxBytes,
      networkTxBytes: next.networkTxBytes,
      uptimeSeconds: next.uptimeSeconds,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _socket.dispose();
    super.dispose();
  }
}
