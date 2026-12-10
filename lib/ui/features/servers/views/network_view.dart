import 'package:material_ui/material_ui.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../data/models/allocation.dart';
import '../../../../data/services/server_service.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/state_view.dart';

/// Read-only view of the ports bound to a server. Allocation changes stay in
/// the web panel on purpose: they are limited by `feature_limits.allocations`
/// and mis-clicking one from a phone is exactly the kind of mistake a small
/// screen invites.
class NetworkView extends StatefulWidget {
  const NetworkView({
    super.key,
    required this.service,
    required this.identifier,
  });

  final ServerService service;
  final String identifier;

  @override
  State<NetworkView> createState() => _NetworkViewState();
}

class _NetworkViewState extends State<NetworkView> {
  ViewState _state = ViewState.loading;
  List<Allocation> _allocations = const [];
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _state = ViewState.loading;
      _error = null;
    });
    try {
      final allocations = await widget.service.allocations(widget.identifier);
      if (!mounted) return;
      setState(() {
        _allocations = allocations;
        _state = allocations.isEmpty ? ViewState.empty : ViewState.ready;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _state = viewStateFor(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return StateView(
      state: _state,
      message: _error == null ? null : describeFailure(_error!),
      title: _state == ViewState.empty ? 'No ports' : null,
      emptyMessage: 'This server has no allocations assigned.',
      onRetry: _state == ViewState.loading ? null : _load,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          itemCount: _allocations.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) =>
              _AllocationCard(allocation: _allocations[index]),
        ),
      ),
    );
  }
}

class _AllocationCard extends StatelessWidget {
  const _AllocationCard({required this.allocation});

  final Allocation allocation;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color:
                (allocation.isPrimary
                        ? AtlasColors.teal400
                        : AtlasColors.graphite300)
                    .withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AtlasRadius.lg),
          ),
          child: Icon(
            allocation.isPrimary ? Icons.cable_rounded : Icons.lan_outlined,
            size: 20,
            color: allocation.isPrimary
                ? AtlasColors.teal400
                : AtlasColors.graphite600,
          ),
        ),
        title: SelectableText(
          allocation.address,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${allocation.ip}:${allocation.port}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            if ((allocation.notes ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  allocation.notes!,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AtlasColors.graphite600),
                ),
              ),
          ],
        ),
        trailing: allocation.isPrimary
            ? Chip(
                visualDensity: VisualDensity.compact,
                label: const Text('Primary'),
              )
            : null,
        isThreeLine: (allocation.notes ?? '').isNotEmpty,
      ),
    );
  }
}
