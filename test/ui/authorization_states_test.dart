import 'package:atlasdart/core/api/api_exception.dart';
import 'package:atlasdart/ui/core/widgets/state_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The backend is the authority; these tests only pin that the app renders a
/// refusal honestly instead of showing another customer's data or a spinner
/// forever.
void main() {
  group('failure to state mapping', () {
    test('a revoked token reads as unreachable, prompting re-entry', () {
      const error = ApiException(ApiFailure.unauthorized, 'Unauthenticated.');
      expect(viewStateFor(error), ViewState.offline);
    });

    test('403 reads as denied', () {
      const error = ApiException(ApiFailure.forbidden, 'No permission.');
      expect(viewStateFor(error), ViewState.denied);
    });

    test('404 on another owner\'s server reads as empty, not as an error', () {
      // AuthenticateServerAccess answers NotFoundHttpException so that probing
      // for other customers' identifiers is indistinguishable from absence.
      const error = ApiException(ApiFailure.notFound, 'Resource not found.');
      expect(viewStateFor(error), ViewState.empty);
    });

    test('409 during a transfer reads as unavailable', () {
      const error = ApiException(
        ApiFailure.conflict,
        'Server is transferring.',
      );
      expect(viewStateFor(error), ViewState.suspended);
    });

    test('a dropped connection reads as offline', () {
      const error = ApiException(ApiFailure.network, 'Cannot reach the panel.');
      expect(viewStateFor(error), ViewState.offline);
      expect(describeFailure(error), 'Cannot reach the panel.');
    });

    test('unknown failures fall back to a generic error state', () {
      expect(viewStateFor(Exception('boom')), ViewState.error);
      expect(describeFailure(Exception('boom')), isNotEmpty);
    });
  });

  group('StateView', () {
    testWidgets('renders the denial title and a retry affordance', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StateView(
            state: ViewState.denied,
            message: 'You do not have permission to do that.',
            onRetry: () => retries++,
            child: const SizedBox.shrink(),
          ),
        ),
      );

      expect(find.text('Not allowed'), findsOneWidget);
      expect(
        find.text('You do not have permission to do that.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });

    testWidgets('renders the child only when ready', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StateView(
            state: ViewState.ready,
            child: const Text('server list'),
          ),
        ),
      );

      expect(find.text('server list'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('shows a spinner while loading', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StateView(
            state: ViewState.loading,
            child: const Text('server list'),
          ),
        ),
      );

      expect(find.text('server list'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });
}
