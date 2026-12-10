import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../bootstrap.dart';
import 'features/auth/views/challenge_view.dart';
import 'features/auth/views/login_view.dart';
import 'features/home/home_view.dart';
import 'features/servers/server_detail_view.dart';
import 'features/session/session_view_model.dart';

/// Navigation is derived entirely from [SessionViewModel]. Any 401 anywhere in
/// the app flips the session to signed-out, `refreshListenable` fires, and this
/// redirect moves the user back to login — no screen has to know how to log
/// itself out.
GoRouter buildRouter(AppContainer container) {
  final session = container.session;

  return GoRouter(
    initialLocation: '/',
    refreshListenable: session,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final onAuthScreen = location == '/login' || location == '/challenge';

      if (session.status == SessionStatus.booting) {
        return location == '/splash' ? null : '/splash';
      }
      if (session.awaitingSecondFactor) {
        return location == '/challenge' ? null : '/challenge';
      }
      if (!session.isAuthenticated) {
        return onAuthScreen ? null : '/login';
      }
      return onAuthScreen || location == '/splash' ? '/' : null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _SplashView(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginView(session: session),
      ),
      GoRoute(
        path: '/challenge',
        builder: (context, state) => ChallengeView(session: session),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => HomeView(container: container),
      ),
      GoRoute(
        path: '/servers/:identifier',
        builder: (context, state) => ServerDetailView(
          identifier: state.pathParameters['identifier']!,
          repository: container.servers,
          client: container.client,
        ),
      ),
    ],
  );
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
