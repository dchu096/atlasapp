import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:atlasdart/data/models/power_signal.dart';
import 'package:atlasdart/data/models/server_usage.dart';
import 'package:atlasdart/data/services/console_socket.dart';
import 'package:atlasdart/data/services/server_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Servers extends Mock implements ServerService {}

/// Exercises the real Wings frame protocol against a local socket: auth on open,
/// `{event, args}` parsing, command sending, and the fatal-close rule.
void main() {
  late HttpServer server;
  late _Servers servers;
  late List<WebSocket> accepted;

  setUp(() async {
    accepted = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (WebSocketTransformer.isUpgradeRequest(request)) {
        accepted.add(await WebSocketTransformer.upgrade(request));
      }
    });

    servers = _Servers();
    when(() => servers.websocketCredentials(any())).thenAnswer(
      (_) async => (
        token: 'jwt-token',
        socket: 'ws://127.0.0.1:${server.port}/api/servers/uuid/ws',
      ),
    );
  });

  tearDown(() async {
    await server.close(force: true);
  });

  test(
    'authenticates with the panel-issued JWT as soon as the socket opens',
    () async {
      final socket = ConsoleSocket(servers: servers);
      addTearDown(socket.dispose);

      await socket.connect('abc123');

      expect(accepted, hasLength(1));
      final first = await accepted.first.first.timeout(
        const Duration(seconds: 5),
      );
      expect(jsonDecode(first as String), {
        'event': 'auth',
        'args': ['jwt-token'],
      });
    },
  );

  test('parses console output and status frames', () async {
    final socket = ConsoleSocket(servers: servers);
    addTearDown(socket.dispose);

    final lines = <ConsoleLine>[];
    final states = <PowerState>[];
    socket.lines.listen(lines.add);
    socket.status.listen(states.add);

    await socket.connect('abc123');
    final peer = accepted.single;
    // An empty listener keeps the server-side stream subscribed; awaiting
    // `.first` would cancel it and close the socket.
    peer.listen((_) {});

    peer.add(
      jsonEncode({
        'event': 'console output',
        'args': ['[Server] hello'],
      }),
    );
    peer.add(
      jsonEncode({
        'event': 'status',
        'args': ['running'],
      }),
    );
    peer.add(
      jsonEncode({
        'event': 'daemon error',
        'args': ['node went away'],
      }),
    );
    peer.add(
      jsonEncode({
        'event': 'jwt error',
        'args': ['jwt: no jwt present'],
      }),
    );

    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(lines.map((l) => l.text), contains('[Server] hello'));
    expect(
      lines.firstWhere((l) => l.text == '[Server] hello').kind,
      ConsoleLineKind.output,
    );
    expect(lines.any((l) => l.kind == ConsoleLineKind.error), isTrue);
    expect(
      lines.any(
        (l) =>
            l.kind == ConsoleLineKind.error &&
            l.text.contains('jwt: no jwt present'),
      ),
      isTrue,
    );
    expect(states, contains(PowerState.running));
    expect(socket.currentState, SocketState.connected);
  });

  test('parses a stats frame into live usage', () async {
    final socket = ConsoleSocket(servers: servers);
    addTearDown(socket.dispose);

    final stats = <ServerUsage>[];
    socket.stats.listen(stats.add);

    await socket.connect('abc123');
    final peer = accepted.single;
    peer.listen((_) {});

    peer.add(
      jsonEncode({
        'event': 'stats',
        'args': [
          jsonEncode({
            'memory_bytes': 2048,
            'cpu_absolute': 42.5,
            'disk_bytes': 99,
            'network': {'rx_bytes': 7, 'tx_bytes': 9},
            'uptime': 120000,
          }),
        ],
      }),
    );

    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(stats, hasLength(1));
    expect(stats.single.memoryBytes, 2048);
    expect(stats.single.cpuAbsolute, 42.5);
    expect(stats.single.networkRxBytes, 7);
  });

  test('waits for the auth ack before requesting logs and stats', () async {
    final socket = ConsoleSocket(servers: servers);
    addTearDown(socket.dispose);

    await socket.connect('abc123');
    final peer = accepted.single;
    final received = <Map<String, dynamic>>[];
    peer.listen((message) {
      received.add((jsonDecode(message as String) as Map).cast<String, dynamic>());
    });

    await Future<void>.delayed(const Duration(milliseconds: 120));
    // The daemon drops requests that arrive before the auth frame is
    // processed, so nothing but auth may go out before the ack.
    expect(received, [
      {
        'event': 'auth',
        'args': ['jwt-token'],
      },
    ]);

    peer.add(jsonEncode({'event': 'auth success'}));
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(received.skip(1), [
      {'event': 'send logs', 'args': []},
      {'event': 'send stats', 'args': []},
    ]);
  });

  test('sends commands in the daemon frame shape', () async {
    final socket = ConsoleSocket(servers: servers);
    addTearDown(socket.dispose);

    await socket.connect('abc123');
    final peer = accepted.single;
    final received = <Map<String, dynamic>>[];
    final done = Completer<void>();
    peer.listen((message) {
      received.add(
        (jsonDecode(message as String) as Map).cast<String, dynamic>(),
      );
      if (received.length == 4 && !done.isCompleted) done.complete();
    });

    peer.add(jsonEncode({'event': 'auth success'}));
    await Future<void>.delayed(const Duration(milliseconds: 120));
    socket.sendCommand('say hi');

    await done.future.timeout(const Duration(seconds: 5));

    expect(received[0], {
      'event': 'auth',
      'args': ['jwt-token'],
    });
    expect(received[1], {
      'event': 'send logs',
      'args': [],
    });
    expect(received[2], {
      'event': 'send stats',
      'args': [],
    });
    expect(received[3], {
      'event': 'send command',
      'args': ['say hi'],
    });
  });

  test('an empty command is not sent', () async {
    final socket = ConsoleSocket(servers: servers);
    addTearDown(socket.dispose);

    await socket.connect('abc123');
    final peer = accepted.single;

    socket.sendCommand('   ');

    await Future<void>.delayed(const Duration(milliseconds: 150));
    // Only the auth frame should have arrived.
    final auth = await peer.first;
    expect(jsonDecode(auth as String), {
      'event': 'auth',
      'args': ['jwt-token'],
    });
  });

  test('a fatal close code stops retrying', () async {
    final socket = ConsoleSocket(servers: servers);
    addTearDown(socket.dispose);

    final states = <SocketState>[];
    socket.state.listen(states.add);

    await socket.connect('abc123');
    accepted.single.close(4409, 'conflict');

    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(states.last, SocketState.failed);
    expect(
      accepted,
      hasLength(1),
      reason: 'must not reconnect on a fatal code',
    );
  });
}
