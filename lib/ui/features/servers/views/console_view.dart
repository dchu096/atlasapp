import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/models/power_signal.dart';
import '../../../../data/models/server.dart';
import '../../../../data/models/server_usage.dart';
import '../../../../data/services/console_socket.dart';
import '../../../core/theme.dart';
import '../console_view_model.dart';

/// A real terminal: fixed-pitch, dark, autoscrolling, with the command bar
/// docked above the keyboard. Nothing here resembles a webview.
class ConsoleView extends StatefulWidget {
  const ConsoleView({
    super.key,
    required this.viewModel,
    this.limits,
  });

  final ConsoleViewModel viewModel;

  /// Server limits, so the strip can show usage as a share of the plan rather
  /// than a bare number.
  final ServerLimits? limits;

  @override
  State<ConsoleView> createState() => _ConsoleViewState();
}

class _ConsoleViewState extends State<ConsoleView> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<String> _history = [];
  int _historyIndex = -1;
  bool _autoscroll = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    final atBottom =
        _scroll.position.pixels >= _scroll.position.maxScrollExtent - 40;
    if (atBottom != _autoscroll) setState(() => _autoscroll = atBottom);
  }

  void _submit() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    _history.add(text);
    _historyIndex = -1;
    widget.viewModel.send(text);
    _controller.clear();
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _cycleHistory(int direction) {
    if (_history.isEmpty) return;
    setState(() {
      _historyIndex = _historyIndex < 0
          ? _history.length - 1
          : (_historyIndex + direction).clamp(-1, _history.length - 1);
    });
    _controller.text = _historyIndex < 0 ? '' : _history[_historyIndex];
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        if (vm.lines.isNotEmpty && _autoscroll) _scrollToEnd();
        return Column(
          children: [
            _StatusStrip(state: vm.state, power: vm.power, onRetry: vm.retry),
            if (vm.usage != null)
              _UsageStrip(usage: vm.usage!, limits: widget.limits),
            Expanded(
              child: Container(
                color: AtlasColors.graphite0,
                child: vm.lines.isEmpty
                    ? Center(
                        child: Text(
                          vm.state == SocketState.connected
                              ? 'Console connected — waiting for output.'
                              : 'Connecting to the server…',
                          style: const TextStyle(
                            color: AtlasColors.graphite500,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                        itemCount: vm.lines.length,
                        itemBuilder: (context, index) =>
                            _Line(line: vm.lines[index]),
                      ),
              ),
            ),
            _CommandBar(
              controller: _controller,
              enabled: vm.isConnected,
              onSubmit: _submit,
              onHistory: _cycleHistory,
            ),
          ],
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.line});

  final ConsoleLine line;

  static const _style = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Roboto Mono', 'Courier New', 'monospace'],
    fontSize: 12.5,
    height: 1.5,
  );

  @override
  Widget build(BuildContext context) {
    final color = switch (line.kind) {
      ConsoleLineKind.output => AtlasColors.graphite800,
      ConsoleLineKind.daemon => AtlasColors.info,
      ConsoleLineKind.error => AtlasColors.danger,
      ConsoleLineKind.status => AtlasColors.teal300,
      ConsoleLineKind.local => AtlasColors.graphite900,
    };
    final prefix = switch (line.kind) {
      ConsoleLineKind.local => '> ',
      ConsoleLineKind.error => '! ',
      _ => '',
    };

    return SelectableText(
      '$prefix${line.text}',
      style: _style.copyWith(color: color),
      onTap: () {
        if (line.kind == ConsoleLineKind.local) {
          Clipboard.setData(ClipboardData(text: line.text));
        }
      },
    );
  }
}

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({
    required this.state,
    required this.power,
    required this.onRetry,
  });

  final SocketState state;
  final PowerState power;
  final void Function(String) onRetry;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (state) {
      SocketState.connected => ('Connected', AtlasColors.success),
      SocketState.connecting => ('Connecting', AtlasColors.warning),
      SocketState.failed => ('Disconnected', AtlasColors.danger),
      SocketState.disconnected => ('Offline', AtlasColors.graphite500),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: AtlasColors.graphite50,
        border: Border(bottom: BorderSide(color: AtlasColors.strokeCard)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const Spacer(),
          if (power != PowerState.unknown)
            Text(
              power.name,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: AtlasColors.graphite600),
            ),
        ],
      ),
    );
  }
}

class _CommandBar extends StatelessWidget {
  const _CommandBar({
    required this.controller,
    required this.enabled,
    required this.onSubmit,
    required this.onHistory,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmit;
  final void Function(int) onHistory;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 10,
        right: 10,
        top: 8,
        bottom: 8 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: AtlasColors.graphite50,
        border: Border(top: BorderSide(color: AtlasColors.strokeCard)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSubmit(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13.5,
              ),
              decoration: InputDecoration(
                hintText: enabled ? 'Send a command…' : 'Console offline',
                isDense: true,
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Previous command',
                      iconSize: 18,
                      onPressed: enabled ? () => onHistory(-1) : null,
                      icon: const Icon(Icons.history_rounded),
                    ),
                    IconButton(
                      tooltip: 'Send',
                      iconSize: 18,
                      onPressed: enabled ? onSubmit : null,
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A two-gauge strip so users can watch CPU and memory without leaving the
/// console. Values arrive on the socket's `stats` event, so this costs no extra
/// requests.
class _UsageStrip extends StatelessWidget {
  const _UsageStrip({required this.usage, required this.limits});

  final ServerUsage usage;
  final ServerLimits? limits;

  @override
  Widget build(BuildContext context) {
    final cpuMax = (limits?.cpu ?? 0).toDouble();
    final memMax = (limits?.memory ?? 0) * 1024 * 1024;
    final cpu = cpuMax <= 0
        ? 0.0
        : (usage.cpuAbsolute / cpuMax).clamp(0.0, 1.0);
    final mem = memMax <= 0
        ? 0.0
        : (usage.memoryBytes / memMax).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: const BoxDecoration(
        color: AtlasColors.graphite50,
        border: Border(bottom: BorderSide(color: AtlasColors.strokeCard)),
      ),
      child: Row(
        children: [
          _MiniGauge(
            icon: Icons.memory_rounded,
            ratio: cpu,
            label: '${usage.cpuAbsolute.toStringAsFixed(0)}%',
            tooltip: 'CPU',
          ),
          const SizedBox(width: 22),
          _MiniGauge(
            icon: Icons.storage_rounded,
            ratio: mem,
            label: _mb(usage.memoryBytes),
            tooltip: 'Memory',
          ),
          const Spacer(),
          Text(
            'up ${_uptime(usage.uptimeSeconds)}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }

  static String _mb(int bytes) {
    if (bytes <= 0) return '0 MB';
    final value = bytes / (1024 * 1024);
    return '${value >= 100 ? value.round() : value.toStringAsFixed(0)} MB';
  }

  static String _uptime(int seconds) {
    if (seconds <= 0) return '0m';
    final d = Duration(seconds: seconds);
    if (d.inDays > 0) return '${d.inDays}d ${d.inHours.remainder(24)}h';
    if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    return '${d.inMinutes}m';
  }
}

class _MiniGauge extends StatelessWidget {
  const _MiniGauge({
    required this.icon,
    required this.ratio,
    required this.label,
    required this.tooltip,
  });

  final IconData icon;
  final double ratio;
  final String label;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final color = ratio > 0.9
        ? AtlasColors.danger
        : ratio > 0.7
        ? AtlasColors.warning
        : AtlasColors.teal400;
    return Tooltip(
      message: tooltip,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AtlasColors.graphite600),
          const SizedBox(width: 6),
          SizedBox(
            width: 52,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4,
                backgroundColor: AtlasColors.graphite200,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AtlasColors.graphite700),
          ),
        ],
      ),
    );
  }
}
