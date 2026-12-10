import '../../core/api/panel_envelope.dart';
import '../../core/utils/json.dart';

/// One row from `GET /api/client/servers/{server}/network/allocations`, shaped
/// by `AllocationTransformer`.
class Allocation {
  const Allocation({
    required this.id,
    required this.ip,
    required this.port,
    required this.isPrimary,
    this.alias,
    this.notes,
  });

  final int id;
  final String ip;
  final int port;
  final bool isPrimary;

  /// `ip_alias` is the hostname players actually connect through.
  final String? alias;
  final String? notes;

  String get address => '${(alias?.isNotEmpty ?? false) ? alias : ip}:$port';

  factory Allocation.fromAttributes(Map<String, dynamic> json) => Allocation(
    id: asInt(json['id']) ?? 0,
    ip: asStringOr(json['ip'], ''),
    port: asInt(json['port']) ?? 0,
    isPrimary: asBool(json['is_default']),
    alias: asString(json['ip_alias']),
    notes: asString(json['notes']),
  );

  static List<Allocation> listFromEnvelope(Map<String, dynamic> body) =>
      listItems(body).map(Allocation.fromAttributes).toList();
}
