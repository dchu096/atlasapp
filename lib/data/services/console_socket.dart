import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../config/atlas_env.dart';
import '../models/power_signal.dart';
import '../models/server_usage.dart';
import '../services/server_service.dart';

/// One line of console output, tagged so the UI can colour daemon and error
/// traffic differently from server stdout.
enum ConsoleLineKind { output, daemon, error, status, local }

class ConsoleLine {
  const ConsoleLine(this.kind, this.text, this.at);

  final ConsoleLineKind kind;
  final String text;
  final DateTime at;
}

enum SocketState { disconnected, connecting, connected, failed }

/// Talks to Wings directly over the daemon websocket, the same protocol the web
/// console uses (`resources/js/lib/Websocket.ts`): every frame is
/// `{event, args: [...]}`, the token is sent as an `auth` event once the socket
/// opens, and close codes 4400/4409 are fatal so retries stop.
///
/// Streaming stats and status off the socket is what makes the detail screen
/// feel live without polling the panel every few seconds.
class ConsoleSocket {
  ConsoleSocket({
    required this._servers,
    this._maxBackoff = const Duration(seconds: 10),
  });

  final ServerService _servers;
  final Duration _maxBackoff;

  final _lines = StreamController<ConsoleLine>.broadcast();
  final _state = StreamController<SocketState>.broadcast();
  final _status = StreamController<PowerState>.broadcast();
  final _stats = StreamController<ServerUsage>.broadcast();

  Stream<ConsoleLine> get lines => _lines.stream;
  Stream<SocketState> get state => _state.stream;
  Stream<PowerState> get status => _status.stream;
  Stream<ServerUsage> get stats => _stats.stream;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  String? _identifier;
  String? _token;
  int _attempt = 0;
  bool _closedByUser = false;
  bool _sessionReady = false;
  SocketState _current = SocketState.disconnected;

  SocketState get currentState => _current;

  Future<void> connect(String identifier) async {
    _identifier = identifier;
    _closedByUser = false;
    _attempt = 0;
    await _open();
  }

  Future<void> _open() async {
    final identifier = _identifier;
    if (identifier == null || _closedByUser) return;

    _sessionReady = false;
    _setState(SocketState.connecting);
    try {
      final credentials = await _servers.websocketCredentials(identifier);
      _token = credentials.token;
      final webSocket = await WebSocket.connect(
        credentials.socket,
        // Wings validates the Origin header against the panel, exactly as a
        // browser would send it.
        headers: {'Origin': AtlasEnv.baseUrl},
        customClient: _http1OnlyClient(),
      );
      final channel = IOWebSocketChannel(webSocket);
      _channel = channel;
      _attempt = 0;
      _setState(SocketState.connected);
      _send('auth', [_token!]);

      _subscription = channel.stream.listen(
        _onMessage,
        onError: (Object error) {
          _emit(ConsoleLineKind.error, 'Connection error: $error');
          _scheduleReconnect();
        },
        onDone: () => _scheduleReconnect(),
        cancelOnError: false,
      );
    } on Object catch (error) {
      _emit(ConsoleLineKind.error, 'Could not reach the server socket: $error');
      _setState(SocketState.failed);
      _scheduleReconnect();
    }
  }

  /// Wings upgrades websockets only over HTTP/1.1. Its TLS listener advertises
  /// h2 via ALPN, and dart:io would happily negotiate it, after which the
  /// HTTP/1.1-style upgrade request is answered with a 400. Dialing the socket
  /// ourselves with an explicit protocol list keeps the handshake on h1.
  static HttpClient _http1OnlyClient() {
    return HttpClient()
      ..connectionFactory = (uri, proxyHost, proxyPort) async {
        final socketFuture = (uri.scheme == 'https' || uri.scheme == 'wss')
            ? SecureSocket.connect(
                uri.host,
                uri.port,
                supportedProtocols: const ['http/1.1'],
              )
            : Socket.connect(uri.host, uri.port);

        return ConnectionTask.fromSocket(socketFuture, () {});
      };
  }

  void _onMessage(dynamic raw) {
    Map<String, dynamic> frame;
    try {
      frame = (jsonDecode(raw as String) as Map).cast<String, dynamic>();
    } on Object {
      return;
    }

    final event = frame['event'] as String?;
    final args = frame['args'];
    final payload = args is List
        ? args.map((e) => '$e').toList()
        : const <String>[];

    switch (event) {
      case 'auth success':
        // The daemon dispatches inbound frames concurrently, so anything sent
        // before the auth frame is processed is dropped with a jwt error.
        // Wait for this ack before asking for scrollback and stats, exactly as
        // the panel's own console client does.
        if (!_sessionReady) {
          _sessionReady = true;
          _send('send logs', []);
          _send('send stats', []);
        }
      case 'jwt error':
        _emit(
          ConsoleLineKind.error,
          'Console authentication failed: ${payload.join(' ')}',
        );
      case 'console output':
        for (final line in payload) {
          _emit(ConsoleLineKind.output, line);
        }
      case 'daemon message':
        _emit(ConsoleLineKind.daemon, payload.join(' '));
      case 'daemon error':
        _emit(ConsoleLineKind.error, payload.join(' '));
      case 'status':
        if (payload.isNotEmpty) {
          _status.add(PowerState.parse(payload.first));
          _emit(ConsoleLineKind.status, 'Server is now ${payload.first}.');
        }
      case 'stats':
        if (payload.isNotEmpty) {
          _stats.add(ServerUsage.fromDaemonJson(payload.first));
        }
      case 'token expiring':
        // The panel refreshes the JWT rather than dropping the session.
        _refreshToken();
      case 'install output':
      case 'transfer logs':
        for (final line in payload) {
          _emit(ConsoleLineKind.daemon, line);
        }
      case 'install started':
        _emit(ConsoleLineKind.status, 'Installation started.');
      case 'install completed':
        _emit(ConsoleLineKind.status, 'Installation completed.');
    }
  }

  Future<void> _refreshToken() async {
    final identifier = _identifier;
    if (identifier == null) return;
    try {
      final credentials = await _servers.websocketCredentials(identifier);
      _token = credentials.token;
      _send('auth', [_token!]);
    } on Object catch (error) {
      _emit(
        ConsoleLineKind.error,
        'Could not refresh the console token: $error',
      );
    }
  }

  void sendCommand(String command) {
    if (command.trim().isEmpty) return;
    if (_current != SocketState.connected) {
      _emit(ConsoleLineKind.error, 'Not connected — command not sent.');
      return;
    }
    _emit(ConsoleLineKind.local, command);
    _send('send command', [command]);
  }

  void _send(String event, List<String> args) {
    final sink = _channel?.sink;
    if (sink == null) return;
    sink.add(jsonEncode({'event': event, 'args': args}));
  }

  void _emit(ConsoleLineKind kind, String text) {
    _lines.add(ConsoleLine(kind, text, DateTime.now()));
  }

  void _setState(SocketState next) {
    _current = next;
    _state.add(next);
  }

  void _scheduleReconnect() {
    if (_closedByUser) return;
    final code = _channel?.closeCode;
    _channel = null;
    _subscription = null;

    // 4400/4409 mean the daemon rejected us outright; retrying just loops.
    if (code == 4400 || code == 4409) {
      _emit(
        ConsoleLineKind.error,
        'The server refused the console connection.',
      );
      _setState(SocketState.failed);
      return;
    }

    _attempt++;
    _setState(SocketState.disconnected);
    final delayMs = (3000 * _attempt).clamp(1000, _maxBackoff.inMilliseconds);
    Timer(Duration(milliseconds: delayMs), _open);
  }

  void disconnect() {
    _closedByUser = true;
    _identifier = null;
    _token = null;
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
    _setState(SocketState.disconnected);
  }

  void dispose() {
    disconnect();
    _lines.close();
    _state.close();
    _status.close();
    _stats.close();
  }
}
