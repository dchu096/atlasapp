import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';

/// Every screen shows the same seven states, so the states live in one widget
/// instead of being re-invented per feature.
enum ViewState { loading, ready, empty, error, denied, suspended, offline }

ViewState viewStateFor(Object error) {
  if (error is! ApiException) return ViewState.error;
  return switch (error.failure) {
    ApiFailure.unauthorized => ViewState.offline,
    ApiFailure.forbidden => ViewState.denied,
    ApiFailure.notFound => ViewState.empty,
    ApiFailure.suspended => ViewState.suspended,
    ApiFailure.conflict => ViewState.suspended,
    ApiFailure.network || ApiFailure.timeout => ViewState.offline,
    _ => ViewState.error,
  };
}

String messageFor(Object error) {
  if (error is ApiException) return error.message;
  return 'Something went wrong.';
}

class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.state,
    required this.child,
    this.title,
    this.message,
    this.onRetry,
    this.emptyMessage = 'Nothing to show yet.',
  });

  final ViewState state;
  final Widget child;
  final String? title;
  final String? message;
  final VoidCallback? onRetry;
  final String emptyMessage;

  static const Map<ViewState, IconData> _icons = {
    ViewState.empty: Icons.inbox_outlined,
    ViewState.error: Icons.error_outline,
    ViewState.denied: Icons.lock_outline,
    ViewState.suspended: Icons.pause_circle_outline,
    ViewState.offline: Icons.wifi_off_rounded,
  };

  @override
  Widget build(BuildContext context) {
    if (state == ViewState.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state == ViewState.ready) return child;

    final scheme = Theme.of(context).colorScheme;
    final icon = _icons[state] ?? Icons.error_outline;
    final heading =
        title ??
        switch (state) {
          ViewState.empty => 'No servers',
          ViewState.denied => 'Not allowed',
          ViewState.suspended => 'Unavailable',
          ViewState.offline => 'Can’t reach the panel',
          _ => 'Something went wrong',
        };
    final body =
        message ??
        switch (state) {
          ViewState.empty => emptyMessage,
          ViewState.offline => 'Check your connection, then pull to retry.',
          _ => '',
        };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 46, color: scheme.outline),
            const SizedBox(height: 16),
            Text(heading, style: Theme.of(context).textTheme.titleMedium),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
