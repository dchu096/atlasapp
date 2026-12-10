/// Values accepted by `POST /api/client/servers/{server}/power`, which mirror
/// `Pterodactyl\Models\Task::POWER_ACTIONS`.
enum PowerSignal {
  start('start'),
  stop('stop'),
  restart('restart'),
  kill('kill');

  const PowerSignal(this.apiValue);

  final String apiValue;
}

/// Live state reported by the daemon on the `current_state` field.
enum PowerState {
  running,
  starting,
  stopping,
  offline,
  unknown;

  static PowerState parse(String? value) => switch (value) {
    'running' => PowerState.running,
    'starting' => PowerState.starting,
    'stopping' => PowerState.stopping,
    // StatsTransformer defaults the daemon's absence to "stopped".
    'stopped' || 'offline' => PowerState.offline,
    _ => PowerState.unknown,
  };

  bool get isTransitioning => this == starting || this == stopping;
}
