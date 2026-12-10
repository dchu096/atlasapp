import 'dart:convert';

import '../../core/api/panel_envelope.dart';
import '../../core/utils/json.dart';
import 'power_signal.dart';

/// `GET /api/client/servers/{server}/resources`, transformed by
/// `StatsTransformer`. Bytes are raw from the daemon; limits on `Server` are in
/// megabytes, so usage percentages have to convert before comparing.
class ServerUsage {
  const ServerUsage({
    required this.state,
    required this.isSuspended,
    required this.memoryBytes,
    required this.cpuAbsolute,
    required this.diskBytes,
    required this.networkRxBytes,
    required this.networkTxBytes,
    required this.uptimeSeconds,
  });

  final PowerState state;
  final bool isSuspended;
  final int memoryBytes;
  final double cpuAbsolute;
  final int diskBytes;
  final int networkRxBytes;
  final int networkTxBytes;
  final int uptimeSeconds;

  bool get isOnline => state == PowerState.running;

  factory ServerUsage.fromEnvelope(Map<String, dynamic> body) {
    final attributes = itemAttributes(body);
    final resources = asMap(attributes['resources']);
    return ServerUsage(
      state: PowerState.parse(asString(attributes['current_state'])),
      isSuspended: asBool(attributes['is_suspended']),
      memoryBytes: asInt(resources['memory_bytes']) ?? 0,
      cpuAbsolute: asDoubleOr(resources['cpu_absolute'], 0),
      diskBytes: asInt(resources['disk_bytes']) ?? 0,
      networkRxBytes: asInt(resources['network_rx_bytes']) ?? 0,
      networkTxBytes: asInt(resources['network_tx_bytes']) ?? 0,
      // The daemon reports uptime in milliseconds; the web client divides by
      // 1000 (ServerDetailsBlock.vue formatUptime). Reading it raw shows
      // thousands of days.
      uptimeSeconds: (asInt(resources['uptime']) ?? 0) ~/ 1000,
    );
  }

  /// The daemon's raw `stats` socket frame, which nests network counters under
  /// `network` and does not carry a state — state arrives on its own event.
  factory ServerUsage.fromDaemonJson(
    String raw, {
    PowerState state = PowerState.unknown,
  }) {
    Map<String, dynamic> json;
    try {
      json = (jsonDecode(raw) as Map).cast<String, dynamic>();
    } on Object {
      return ServerUsage.unknown;
    }
    final network = asMap(json['network']);
    return ServerUsage(
      state: state,
      isSuspended: asBool(json['is_suspended']),
      memoryBytes: asInt(json['memory_bytes']) ?? 0,
      cpuAbsolute: asDoubleOr(json['cpu_absolute'], 0),
      diskBytes: asInt(json['disk_bytes']) ?? 0,
      networkRxBytes: asInt(network['rx_bytes']) ?? 0,
      networkTxBytes: asInt(network['tx_bytes']) ?? 0,
      uptimeSeconds: (asInt(json['uptime']) ?? 0) ~/ 1000,
    );
  }

  static const ServerUsage unknown = ServerUsage(
    state: PowerState.unknown,
    isSuspended: false,
    memoryBytes: 0,
    cpuAbsolute: 0,
    diskBytes: 0,
    networkRxBytes: 0,
    networkTxBytes: 0,
    uptimeSeconds: 0,
  );
}
