import '../../core/api/panel_envelope.dart';
import '../../core/utils/json.dart';

/// Provisioning state from the `status` column, which the panel stores as a
/// string (`Server::STATUS_*`) plus separate boolean flags for transfer and
/// import.
enum ServerStatus {
  ok,
  installing,
  installFailed,
  reinstallFailed,
  suspended,
  transferring,
  restoringBackup,
  importing,
  unknown;

  bool get blocksActions => switch (this) {
    ok => false,
    _ => true,
  };

  String get label => switch (this) {
    ok => 'Active',
    installing => 'Installing',
    installFailed => 'Install failed',
    reinstallFailed => 'Reinstall failed',
    suspended => 'Suspended',
    transferring => 'Transferring',
    restoringBackup => 'Restoring backup',
    importing => 'Importing',
    unknown => 'Unknown',
  };

  static ServerStatus fromServer(Map<String, dynamic> attributes) {
    if (asBool(attributes['is_transferring'])) return ServerStatus.transferring;
    if (asBool(attributes['is_importing'])) return ServerStatus.importing;
    return switch (asString(attributes['status'])) {
      'installing' => ServerStatus.installing,
      'install_failed' => ServerStatus.installFailed,
      'reinstall_failed' => ServerStatus.reinstallFailed,
      'suspended' => ServerStatus.suspended,
      'restoring_backup' => ServerStatus.restoringBackup,
      null =>
        asBool(attributes['is_suspended'])
            ? ServerStatus.suspended
            : asBool(attributes['is_installing'])
            ? ServerStatus.installing
            : ServerStatus.ok,
      _ => ServerStatus.unknown,
    };
  }
}

class ServerLimits {
  const ServerLimits({this.memory, this.disk, this.cpu, this.threads});

  /// Megabytes, per the panel's `servers` table.
  final int? memory;
  final int? disk;

  /// Percent of one core, e.g. 400 == 4 cores.
  final int? cpu;
  final int? threads;

  factory ServerLimits.fromJson(Map<String, dynamic> json) => ServerLimits(
    memory: asInt(json['memory']),
    disk: asInt(json['disk']),
    cpu: asInt(json['cpu']),
    threads: asInt(json['threads']),
  );

  static const ServerLimits unknown = ServerLimits();
}

/// A server as the client API exposes it. The panel returns the same heavy
/// `ServerTransformer` payload for both the list and the detail request.
class Server {
  const Server({
    required this.identifier,
    required this.uuid,
    required this.name,
    required this.status,
    this.node,
    this.isOwner = true,
    this.ownerUsername,
    this.limits = ServerLimits.unknown,
    this.primaryAddress,
    this.eggName,
    this.description,
    this.isNodeUnderMaintenance = false,
    this.permissions = const [],
  });

  /// Value to place in the `/servers/{server}` path. The panel switches this
  /// between the new identifier and the legacy short uuid via
  /// `pterodactyl.features.new_server_identifiers`, so it must come from the
  /// payload rather than be assumed.
  final String identifier;
  final String uuid;
  final String name;
  final ServerStatus status;
  final String? node;
  final bool isOwner;
  final String? ownerUsername;
  final ServerLimits limits;
  final String? primaryAddress;
  final String? eggName;
  final String? description;
  final bool isNodeUnderMaintenance;

  /// Subuser/owner abilities from the detail request's `meta.user_permissions`.
  /// Display-only: the server enforces every one of them independently.
  final List<String> permissions;

  bool get isSuspended => status == ServerStatus.suspended;
  bool get canControlPower => !status.blocksActions && !isNodeUnderMaintenance;

  factory Server.fromAttributes(
    Map<String, dynamic> attributes, {
    Map<String, dynamic> meta = const {},
  }) {
    final allocations = relationshipsItems(attributes, 'allocations');
    final primary = allocations.isEmpty ? null : allocations.first;

    return Server(
      identifier: asStringOr(
        attributes['identifier'],
        asStringOr(attributes['__deprecated_uuid_short'], ''),
      ),
      uuid: asStringOr(
        attributes['uuid'],
        asStringOr(attributes['server_identifier'], ''),
      ),
      name: asStringOr(attributes['name'], 'Untitled server'),
      status: ServerStatus.fromServer(attributes),
      node: asString(attributes['node']),
      isOwner: asBool(attributes['server_owner'], fallback: true),
      ownerUsername: asString(attributes['owner_username']),
      limits: ServerLimits.fromJson(asMap(attributes['limits'])),
      primaryAddress: primary == null ? null : _address(primary),
      eggName: asString(attributes['egg_name']),
      description: asString(attributes['description']),
      isNodeUnderMaintenance: asBool(attributes['is_node_under_maintenance']),
      permissions:
          (meta['user_permissions'] as List?)?.cast<String>() ?? const [],
    );
  }

  factory Server.fromEnvelope(
    Map<String, dynamic> body, {
    Map<String, dynamic> meta = const {},
  }) => Server.fromAttributes(itemAttributes(body), meta: meta);

  static String _address(Map<String, dynamic> allocation) {
    final alias =
        asString(allocation['alias']) ?? asStringOr(allocation['ip'], '');
    final port = asString(allocation['port']) ?? '';
    if (alias.isEmpty) return port;
    return port.isEmpty ? alias : '$alias:$port';
  }
}

class ServerPage {
  const ServerPage({
    required this.servers,
    required this.total,
    required this.currentPage,
    required this.totalPages,
  });

  final List<Server> servers;
  final int total;
  final int currentPage;
  final int totalPages;

  bool get hasMore => currentPage < totalPages;

  factory ServerPage.fromEnvelope(Map<String, dynamic> body) {
    final pagination = asMap(envelopeMeta(body)['pagination']);
    return ServerPage(
      servers: listItems(body).map(Server.fromAttributes).toList(),
      total: asInt(pagination['total']) ?? 0,
      currentPage: asInt(pagination['current_page']) ?? 1,
      totalPages: asInt(pagination['total_pages']) ?? 1,
    );
  }

  static const ServerPage empty = ServerPage(
    servers: [],
    total: 0,
    currentPage: 1,
    totalPages: 1,
  );
}
