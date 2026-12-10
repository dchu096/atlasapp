import 'package:atlasdart/core/api/api_client.dart';
import 'package:atlasdart/data/models/power_signal.dart';
import 'package:atlasdart/data/models/server.dart';
import 'package:atlasdart/data/services/server_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/stub_transport.dart';

/// Field names copied from `Pterodactyl\Transformers\Api\Client\ServerTransformer`
/// and the `PterodactylSerializer` envelope, so the parser is tested against the
/// shape the panel actually emits rather than an invented one.
Map<String, dynamic> serverAttributes({
  String identifier = 'abcd1234',
  String name = 'Survival',
  String? status = 'ok',
  bool isSuspended = false,
  bool isTransferring = false,
}) => {
  'server_owner': true,
  'identifier': identifier,
  '__deprecated_uuid_short': identifier,
  'server_identifier': '2f8e0b44-1111-2222-3333-444455556666',
  'internal_id': 12,
  'uuid': '2f8e0b44-1111-2222-3333-444455556666',
  'name': name,
  'node': 'uk-1',
  'owner_username': null,
  'is_node_under_maintenance': false,
  'sftp_details': {'ip': '1.2.3.4', 'port': 2022},
  'description': 'test server',
  'limits': {
    'memory': 4096,
    'swap': 0,
    'disk': 25600,
    'io': 500,
    'cpu': 400,
    'threads': null,
    'oom_disabled': true,
  },
  'invocation': './start.sh',
  'docker_image': 'ghcr.io/pterodactyl/yolks:java_17',
  'egg_name': 'Paper',
  'egg_features': [],
  'feature_limits': {
    'databases': 1,
    'allocations': 1,
    'backups': 1,
    'proxies': 0,
  },
  'status': status == 'ok' ? null : status,
  'is_suspended': isSuspended,
  'is_installing': false,
  'is_transferring': isTransferring,
  'transfer': null,
  'is_importing': false,
  'import': null,
  'devtools_enabled': false,
  'relationships': {
    'allocations': {
      'object': 'list',
      'data': [
        {
          'object': 'allocation',
          'attributes': {
            'id': 3,
            'ip': '1.2.3.4',
            'alias': 'play.example.com',
            'port': 25565,
            'notes': null,
          },
        },
      ],
    },
    'variables': {'object': 'list', 'data': []},
  },
};

void main() {
  late StubTransport transport;
  late ServerService service;

  setUp(() {
    transport = StubTransport();
    service = ServerService(ApiClient(transport.dio));
  });

  group('server list', () {
    test('unwraps the PterodactylSerializer envelope', () async {
      transport.enqueueJson({
        'object': 'list',
        'data': [
          {'object': 'server', 'attributes': serverAttributes()},
        ],
        'meta': {
          'pagination': {
            'total': 1,
            'count': 1,
            'per_page': 50,
            'current_page': 1,
            'total_pages': 1,
          },
        },
      });

      final page = await service.list();

      expect(page.servers, hasLength(1));
      expect(page.servers.single.name, 'Survival');
      expect(page.servers.single.identifier, 'abcd1234');
      expect(page.servers.single.node, 'uk-1');
      expect(page.servers.single.limits.memory, 4096);
      expect(page.servers.single.status, ServerStatus.ok);
      expect(page.hasMore, isFalse);
    });

    test('reads the primary allocation out of relationships', () async {
      transport.enqueueJson({
        'object': 'list',
        'data': [
          {'object': 'server', 'attributes': serverAttributes()},
        ],
      });

      final page = await service.list();

      expect(page.servers.single.primaryAddress, 'play.example.com:25565');
    });

    test('maps the status column, not the deprecated booleans', () async {
      transport.enqueueJson({
        'object': 'list',
        'data': [
          {
            'object': 'server',
            'attributes': serverAttributes(
              status: 'suspended',
              isSuspended: true,
            ),
          },
        ],
      });

      final page = await service.list();

      expect(page.servers.single.status, ServerStatus.suspended);
      expect(page.servers.single.canControlPower, isFalse);
    });

    test('transferring wins over a null status', () async {
      transport.enqueueJson({
        'object': 'list',
        'data': [
          {
            'object': 'server',
            'attributes': serverAttributes(isTransferring: true),
          },
        ],
      });

      expect(
        (await service.list()).servers.single.status,
        ServerStatus.transferring,
      );
    });

    test(
      'admin scope asks for admin-all and defaults to per-page 50',
      () async {
        transport.enqueueJson({'object': 'list', 'data': []});

        final page = await service.list(adminScope: true);

        expect(page.servers, isEmpty);
        expect(transport.last.queryParameters['type'], 'admin-all');
        expect(transport.last.queryParameters['per_page'], 50);
      },
    );

    test('pagination exposes more pages', () async {
      transport.enqueueJson({
        'object': 'list',
        'data': [
          {'object': 'server', 'attributes': serverAttributes()},
        ],
        'meta': {
          'pagination': {
            'total': 60,
            'count': 50,
            'per_page': 50,
            'current_page': 1,
            'total_pages': 2,
          },
        },
      });

      expect((await service.list()).hasMore, isTrue);
    });
  });

  group('server detail', () {
    test('reads user_permissions from the item meta', () async {
      transport.enqueueJson({
        'object': 'server',
        'attributes': serverAttributes(),
        'meta': {
          'is_server_owner': true,
          'is_server_subuser': false,
          'user_permissions': ['control-start', 'control-stop'],
        },
      });

      final server = await service.details('abcd1234');

      expect(
        server.permissions,
        containsAll(['control-start', 'control-stop']),
      );
      expect(server.isOwner, isTrue);
    });
  });

  group('resources', () {
    test('parses StatsTransformer output', () async {
      transport.enqueueJson({
        'object': 'stats',
        'attributes': {
          'current_state': 'running',
          'is_suspended': false,
          'resources': {
            'memory_bytes': 1073741824,
            'cpu_absolute': 137.5,
            'disk_bytes': 5368709120,
            'network_rx_bytes': 4096,
            'network_tx_bytes': 8192,
            'uptime': 3600000,
            'cpu_burst_remaining': null,
          },
        },
      });

      final usage = await service.usage('abcd1234');

      expect(usage.state, PowerState.running);
      expect(usage.isOnline, isTrue);
      expect(usage.memoryBytes, 1073741824);
      expect(usage.cpuAbsolute, 137.5);
      expect(usage.uptimeSeconds, 3600);
    });

    test('treats the transformer\'s "stopped" default as offline', () async {
      transport.enqueueJson({
        'object': 'stats',
        'attributes': {
          'current_state': 'stopped',
          'is_suspended': false,
          'resources': {},
        },
      });

      final usage = await service.usage('abcd1234');

      expect(usage.state, PowerState.offline);
      expect(usage.cpuAbsolute, 0);
    });
  });

  group('power', () {
    test('posts the signal word the panel validates', () async {
      transport.enqueueEmpty(204);

      await service.sendPower('abcd1234', PowerSignal.restart);

      expect(transport.last.method, 'POST');
      expect(transport.last.path, '/api/client/servers/abcd1234/power');
      expect(transport.last.data, {'signal': 'restart'});
    });

    test('all four signals round-trip to the documented values', () {
      expect(PowerSignal.values.map((s) => s.apiValue).toList(), [
        'start',
        'stop',
        'restart',
        'kill',
      ]);
    });
  });
}
