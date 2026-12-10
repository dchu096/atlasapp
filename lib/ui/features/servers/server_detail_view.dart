import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../data/models/power_signal.dart';
import '../../../data/models/server.dart';
import '../../../data/models/server_usage.dart';
import '../../../data/repositories/server_repository.dart';
import '../../../data/services/console_socket.dart';
import '../../../data/services/file_service.dart';
import '../../../data/services/server_service.dart';
import '../../../data/repositories/file_repository.dart';
import '../../core/theme.dart';
import '../../core/widgets/state_view.dart';
import '../../core/widgets/status_pill.dart';
import 'console_view_model.dart';
import 'file_view_model.dart';
import 'server_detail_view_model.dart';
import 'views/console_view.dart';
import 'views/files_view.dart';
import 'views/network_view.dart';

/// Server screen with native tabs rather than one long scrolling page:
/// Overview (live resources + power), Console (real Wings websocket), Files.
class ServerDetailView extends StatefulWidget {
  const ServerDetailView({
    super.key,
    required this.identifier,
    required this.repository,
    required this.client,
  });

  final String identifier;
  final ServerRepository repository;
  final ApiClient client;

  @override
  State<ServerDetailView> createState() => _ServerDetailViewState();
}

class _ServerDetailViewState extends State<ServerDetailView>
    with SingleTickerProviderStateMixin {
  late final ServerDetailViewModel _viewModel = ServerDetailViewModel(
    repository: widget.repository,
    identifier: widget.identifier,
  );
  late final ConsoleViewModel _console = ConsoleViewModel(
    socket: ConsoleSocket(servers: ServerService(widget.client)),
  );
  late final FileViewModel _files = FileViewModel(
    repository: FileRepository(FileService(widget.client)),
    identifier: widget.identifier,
  );
  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.load();
      _console.connect(widget.identifier);
    });
    // Console tabs are lazy, but the file list is cheap and users land on it
    // often enough that warming it avoids a visible spinner.
    _tabs.addListener(() {
      if (_tabs.index == 2 && _files.state == ViewState.loading) _files.load();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _viewModel.dispose();
    _console.dispose();
    _files.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final server = _viewModel.server;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(server?.name ?? 'Server'),
                if (server != null)
                  Text(
                    server.node ?? '',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
            bottom: TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(
                  icon: Icon(Icons.speed_rounded, size: 18),
                  text: 'Overview',
                ),
                Tab(
                  icon: Icon(Icons.terminal_rounded, size: 18),
                  text: 'Console',
                ),
                Tab(
                  icon: Icon(Icons.folder_open_rounded, size: 18),
                  text: 'Files',
                ),
                Tab(icon: Icon(Icons.lan_rounded, size: 18), text: 'Network'),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () => _viewModel.load(silent: true),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: TabBarView(
            controller: _tabs,
            children: [
              StateView(
                state: _viewModel.state,
                message: _viewModel.errorMessage,
                onRetry: () => _viewModel.load(),
                child: _Overview(
                  viewModel: _viewModel,
                  socketUsage: _console.usage,
                ),
              ),
              ConsoleView(
                viewModel: _console,
                limits: server?.limits,
              ),
              FilesView(viewModel: _files),
              NetworkView(
                service: ServerService(widget.client),
                identifier: widget.identifier,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The console socket already streams live stats, so prefer those over the
/// polled snapshot — fewer requests and fresher numbers.
class _Overview extends StatelessWidget {
  const _Overview({required this.viewModel, required this.socketUsage});

  final ServerDetailViewModel viewModel;
  final ServerUsage? socketUsage;

  @override
  Widget build(BuildContext context) {
    final server = viewModel.server!;
    final usage = socketUsage ?? viewModel.usage;
    return RefreshIndicator(
      onRefresh: () => viewModel.load(silent: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          Row(
            children: [
              StatusPill(status: server.status, power: usage?.state),
              const Spacer(),
              if (server.primaryAddress != null)
                SelectableText(
                  server.primaryAddress!,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (viewModel.actionError != null) ...[
            _Banner(text: viewModel.actionError!, color: AtlasColors.danger),
            const SizedBox(height: 14),
          ],
          if (server.isNodeUnderMaintenance) ...[
            const _Banner(
              text: 'This node is under maintenance — controls are disabled.',
              color: AtlasColors.warning,
            ),
            const SizedBox(height: 14),
          ],
          _PowerControls(viewModel: viewModel, usage: usage),
          const SizedBox(height: 14),
          _UsageCard(server: server, usage: usage),
          const SizedBox(height: 14),
          _DetailsCard(server: server),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AtlasRadius.lg),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _PowerControls extends StatelessWidget {
  const _PowerControls({required this.viewModel, required this.usage});

  final ServerDetailViewModel viewModel;
  final ServerUsage? usage;

  bool _allowed(PowerSignal signal) {
    final permissions = viewModel.server?.permissions ?? const [];
    // Display-only: SendPowerRequest on the panel makes the real decision.
    if (permissions.isEmpty) return true;
    return permissions.contains('control-${signal.apiValue}');
  }

  @override
  Widget build(BuildContext context) {
    final pending = viewModel.pendingSignal;
    final enabled = viewModel.canSendPower;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Power', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                if (usage != null)
                  Text(
                    usage!.state.name,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final signal in [
                  PowerSignal.start,
                  PowerSignal.restart,
                  PowerSignal.stop,
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: OutlinedButton.icon(
                        onPressed: enabled && _allowed(signal)
                            ? () => viewModel.sendPower(signal)
                            : null,
                        icon: pending == signal
                            ? const SizedBox(
                                height: 15,
                                width: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(_icon(signal), size: 18),
                        label: Text(signal.apiValue),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),
                IconButton.filledTonal(
                  tooltip: 'Force kill',
                  onPressed: enabled && _allowed(PowerSignal.kill)
                      ? () => viewModel.sendPower(PowerSignal.kill)
                      : null,
                  icon: const Icon(Icons.power_settings_new, size: 18),
                ),
              ],
            ),
            if (!enabled && pending == null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _hint(viewModel.server?.status),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _hint(ServerStatus? status) => switch (status) {
    ServerStatus.suspended => 'This server is suspended.',
    ServerStatus.installing => 'This server is still installing.',
    ServerStatus.transferring => 'This server is transferring between nodes.',
    ServerStatus.importing => 'This server is being imported.',
    ServerStatus.restoringBackup => 'A backup is being restored.',
    _ => 'Controls are unavailable right now.',
  };

  static IconData _icon(PowerSignal signal) => switch (signal) {
    PowerSignal.start => Icons.play_arrow_rounded,
    PowerSignal.stop => Icons.stop_rounded,
    PowerSignal.restart => Icons.refresh_rounded,
    PowerSignal.kill => Icons.power_settings_new,
  };
}

class _UsageCard extends StatelessWidget {
  const _UsageCard({required this.server, required this.usage});

  final Server server;
  final ServerUsage? usage;

  @override
  Widget build(BuildContext context) {
    final limits = server.limits;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Resource usage',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const Spacer(),
                Text(
                  usage == null
                      ? 'no data'
                      : 'up ${_uptime(usage!.uptimeSeconds)}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _Bar(
              label: 'CPU',
              value: usage?.cpuAbsolute,
              max: (limits.cpu ?? 0).toDouble(),
              display: usage == null
                  ? '—'
                  : '${usage!.cpuAbsolute.toStringAsFixed(1)}%',
            ),
            const SizedBox(height: 12),
            _Bar(
              label: 'Memory',
              value: usage?.memoryBytes.toDouble(),
              max: (limits.memory ?? 0) * 1024 * 1024,
              display: usage == null
                  ? '—'
                  : '${_bytes(usage!.memoryBytes)} / ${_mb(limits.memory)}',
            ),
            const SizedBox(height: 12),
            _Bar(
              label: 'Disk',
              value: usage?.diskBytes.toDouble(),
              max: (limits.disk ?? 0) * 1024 * 1024,
              display: usage == null
                  ? '—'
                  : '${_bytes(usage!.diskBytes)} / ${_mb(limits.disk)}',
            ),
            if (usage != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.south_rounded,
                    size: 15,
                    color: AtlasColors.graphite600,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _bytes(usage!.networkRxBytes),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(width: 16),
                  const Icon(
                    Icons.north_rounded,
                    size: 15,
                    color: AtlasColors.graphite600,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _bytes(usage!.networkTxBytes),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _mb(int? megabytes) =>
      megabytes == null ? '—' : _bytes(megabytes * 1024 * 1024);
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.value,
    required this.max,
    required this.display,
  });

  final String label;
  final double? value;
  final double max;
  final String display;

  @override
  Widget build(BuildContext context) {
    final ratio = (value == null || max <= 0)
        ? 0.0
        : (value! / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const Spacer(),
            Text(display, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(AtlasRadius.sm),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: AtlasColors.graphite200,
            color: ratio > 0.9 ? AtlasColors.danger : AtlasColors.teal400,
          ),
        ),
      ],
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.server});

  final Server server;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          _Row(
            label: 'Owner',
            value: server.isOwner ? 'You' : server.ownerUsername,
          ),
          _Row(label: 'Egg', value: server.eggName),
          _Row(label: 'Node', value: server.node),
          if ((server.description ?? '').isNotEmpty)
            _Row(label: 'Description', value: server.description),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(label, style: Theme.of(context).textTheme.labelMedium),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 210),
        child: Text(
          (value == null || value!.isEmpty) ? '—' : value!,
          textAlign: TextAlign.end,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}

String _bytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = value >= 100 || unit == 0
      ? value.round().toString()
      : value.toStringAsFixed(1);
  return '$text ${units[unit]}';
}

String _uptime(int seconds) {
  if (seconds <= 0) return '0m';
  final d = Duration(seconds: seconds);
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours.remainder(24)}h';
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
  return '${d.inMinutes}m';
}
