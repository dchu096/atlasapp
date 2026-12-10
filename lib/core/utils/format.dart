import 'package:intl/intl.dart';

final NumberFormat _compact = NumberFormat.compact();

/// The panel reports limits in megabytes and usage in bytes.
String formatBytes(int bytes) {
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

String formatMegabytes(int? megabytes) =>
    megabytes == null ? '—' : formatBytes(megabytes * 1024 * 1024);

String formatUptime(int seconds) {
  if (seconds <= 0) return 'offline';
  final duration = Duration(seconds: seconds);
  final days = duration.inDays;
  final hours = duration.inHours.remainder(24);
  final minutes = duration.inMinutes.remainder(60);
  if (days > 0) return '${days}d ${hours}h';
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${minutes}m';
}

String formatPercent(double fraction) {
  final clamped = fraction.isFinite ? fraction.clamp(0.0, 999.0) : 0.0;
  return '${_compact.format((clamped * 100).round())}%';
}

/// CPU is already expressed as percent-of-one-core by the daemon, so 400 means
/// four cores are busy, not 400% of one.
String formatCpu(double percentOfOneCore) =>
    '${percentOfOneCore.toStringAsFixed(1)}%';
