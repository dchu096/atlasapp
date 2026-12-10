// The only deprecated use here is MaterialUiCompatibilityBridge, deprecated
// because it is a temporary migration shim — and it is required for exactly
// that reason until go_router, provider, qr_flutter and file_picker move onto
// package:material_ui.
// ignore_for_file: deprecated_member_use
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'bootstrap.dart';
import 'ui/core/theme.dart';
import 'ui/features/session/session_view_model.dart';
import 'ui/router.dart';

void main() {
  runApp(const AtlasRoot());
}

class AtlasRoot extends StatefulWidget {
  const AtlasRoot({super.key});

  @override
  State<AtlasRoot> createState() => _AtlasRootState();
}

class _AtlasRootState extends State<AtlasRoot> {
  late final AppContainer _container = AppContainer.live();
  late final GoRouter _router = buildRouter(_container);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _container.session.bootstrap(),
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SessionViewModel>.value(
      value: _container.session,
      child: MaterialApp.router(
        title: 'Atlas',
        debugShowCheckedModeBanner: false,
        // Dark only: the panel ships dark, and matching it is what makes the
        // app read as the same product rather than a wrapper.
        theme: AtlasTheme.dark(),
        themeMode: ThemeMode.dark,
        routerConfig: _router,
        builder: _bridgeLegacySubtree,
      ),
    );
  }

  Widget _bridgeLegacySubtree(BuildContext context, Widget? child) =>
      MaterialUiCompatibilityBridge(child: child!);
}
