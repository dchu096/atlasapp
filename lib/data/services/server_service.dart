import '../../config/atlas_env.dart';
import '../../core/api/api_client.dart';
import '../../core/api/panel_envelope.dart';
import '../../core/utils/json.dart';
import '../models/allocation.dart';
import '../models/power_signal.dart';
import '../models/server.dart';
import '../models/server_usage.dart';

/// Talks to the existing `/api/client` surface. No business logic lives here —
/// the panel owns authorization, state validation and power routing.
class ServerService {
  ServerService(this._client);

  final ApiClient _client;

  static const int _perPage = 50;

  /// `adminScope` asks the panel for servers the caller owns *as staff*, which
  /// `ClientController::index` already gates on `canStaffAccessServers()`.
  Future<ServerPage> list({int page = 1, bool adminScope = false}) {
    return _client
        .get(
          AtlasEnv.clientPrefix,
          query: {
            if (adminScope) 'type': 'admin-all',
            'page': page,
            'per_page': _perPage,
          },
        )
        .then(ServerPage.fromEnvelope);
  }

  Future<Server> details(String identifier) {
    return _client.get('${AtlasEnv.clientPrefix}/servers/$identifier').then((
      body,
    ) {
      final meta = envelopeMeta(body);
      return Server.fromEnvelope(body, meta: meta);
    });
  }

  Future<ServerUsage> usage(String identifier) {
    return _client
        .get('${AtlasEnv.clientPrefix}/servers/$identifier/resources')
        .then(ServerUsage.fromEnvelope);
  }

  /// Returns 204 on success. Authorization, suspension and server state are all
  /// enforced by `SendPowerRequest` and `AuthenticateServerAccess`.
  Future<void> sendPower(String identifier, PowerSignal signal) {
    return _client.sendNoContent(
      '${AtlasEnv.clientPrefix}/servers/$identifier/power',
      method: 'POST',
      body: {'signal': signal.apiValue},
    );
  }

  /// Ports and addresses bound to the server, from `AllocationTransformer`.
  Future<List<Allocation>> allocations(String identifier) {
    return _client
        .get('${AtlasEnv.clientPrefix}/servers/$identifier/network/allocations')
        .then(Allocation.listFromEnvelope);
  }

  /// Raw `{data: {token, socket}}` from `WebsocketController`, which bypasses
  /// the Fractal envelope. Consumed by the console screen.
  Future<({String token, String socket})> websocketCredentials(
    String identifier,
  ) {
    return _client
        .get('${AtlasEnv.clientPrefix}/servers/$identifier/websocket')
        .then((body) {
          final data = asMap(body['data']);
          return (token: '${data['token']}', socket: '${data['socket']}');
        });
  }
}
