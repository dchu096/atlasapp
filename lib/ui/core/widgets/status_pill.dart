import 'package:material_ui/material_ui.dart';

import '../../../data/models/power_signal.dart';
import '../../../data/models/server.dart';
import '../theme.dart';

/// Compact state chip. Colour comes from the panel's semantic tokens
/// (`--sys-success/warning/danger`) so a state reads identically on web and
/// mobile, and the label is always present because colour alone is not
/// sufficient for colour-blind users.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.power});

  final ServerStatus status;
  final PowerState? power;

  @override
  Widget build(BuildContext context) {
    final color = switch ((status, power)) {
      (ServerStatus.suspended, _) => AtlasColors.danger,
      (ServerStatus.installFailed, _) => AtlasColors.danger,
      (ServerStatus.reinstallFailed, _) => AtlasColors.danger,
      (ServerStatus.transferring, _) => AtlasColors.warning,
      (ServerStatus.installing, _) => AtlasColors.warning,
      (ServerStatus.importing, _) => AtlasColors.warning,
      (ServerStatus.restoringBackup, _) => AtlasColors.warning,
      (ServerStatus.ok, PowerState.running) => AtlasColors.success,
      (ServerStatus.ok, PowerState.starting) => AtlasColors.info,
      (ServerStatus.ok, PowerState.stopping) => AtlasColors.info,
      (ServerStatus.ok, PowerState.offline) => AtlasColors.graphite600,
      _ => AtlasColors.graphite500,
    };

    final label = switch ((status, power)) {
      (ServerStatus.suspended, _) => 'Suspended',
      (ServerStatus.transferring, _) => 'Transferring',
      (ServerStatus.installing, _) => 'Installing',
      (ServerStatus.importing, _) => 'Importing',
      (ServerStatus.restoringBackup, _) => 'Restoring',
      (ServerStatus.installFailed, _) => 'Install failed',
      (ServerStatus.reinstallFailed, _) => 'Reinstall failed',
      (ServerStatus.ok, PowerState.running) => 'Online',
      (ServerStatus.ok, PowerState.starting) => 'Starting',
      (ServerStatus.ok, PowerState.stopping) => 'Stopping',
      (ServerStatus.ok, PowerState.offline) => 'Offline',
      _ => 'Unknown',
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
