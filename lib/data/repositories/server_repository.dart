import '../models/power_signal.dart';
import '../models/server.dart';
import '../models/server_usage.dart';
import '../services/server_service.dart';

/// The seam the view models talk to. Transforms nothing the service does not
/// already do, but owns the one thing a widget must never decide: what happens
/// when the detail payload succeeds and the live-usage call fails because the
/// node is unreachable or the server is mid-install.
class ServerRepository {
  ServerRepository(this._service);

  final ServerService _service;

  Future<ServerPage> list({int page = 1, bool adminScope = false}) =>
      _service.list(page: page, adminScope: adminScope);

  Future<Server> details(String identifier) => _service.details(identifier);

  Future<ServerUsage> usage(String identifier) => _service.usage(identifier);

  Future<(Server, ServerUsage?)> detailWithUsage(String identifier) async {
    final server = await details(identifier);
    try {
      return (server, await usage(identifier));
    } catch (_) {
      // `current_state` is absent for a server the daemon cannot answer for.
      // Show the provisioned configuration rather than an error screen.
      return (server, null);
    }
  }

  Future<void> sendPower(String identifier, PowerSignal signal) =>
      _service.sendPower(identifier, signal);
}
