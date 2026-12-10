import 'package:material_ui/material_ui.dart';

import '../../../bootstrap.dart';
import '../../../config/atlas_env.dart';
import '../../core/theme.dart';
import '../../core/widgets/atlas_logo.dart';
import '../security/security_view_model.dart';
import '../security/views/security_view.dart';
import '../servers/server_list_view.dart';
import '../session/session_view_model.dart';

/// Bottom-navigation shell. Three destinations keeps thumb reach honest on a
/// phone: servers, security, settings.
class HomeView extends StatefulWidget {
  const HomeView({super.key, required this.container});

  final AppContainer container;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int _index = 0;
  late final SecurityViewModel _security = SecurityViewModel(
    service: widget.container.security,
  );

  @override
  void dispose() {
    _security.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.container.session;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            ServerListView(
              session: session,
              repository: widget.container.servers,
            ),
            SecurityView(viewModel: _security, account: session.account),
            _SettingsView(session: session),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dns_outlined),
              selectedIcon: Icon(Icons.dns_rounded),
              label: 'Servers',
            ),
            NavigationDestination(
              icon: Icon(Icons.shield_outlined),
              selectedIcon: Icon(Icons.shield_rounded),
              label: 'Security',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsView extends StatelessWidget {
  const _SettingsView({required this.session});

  final SessionViewModel session;

  @override
  Widget build(BuildContext context) {
    final account = session.account;
    final initial = (account?.preferredName ?? '?')
        .substring(0, 1)
        .toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AtlasColors.teal950,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: AtlasColors.teal300,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account?.preferredName ?? 'Signed out',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          account?.email ?? '',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        if (account?.canViewFleet ?? false)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                account!.isAdmin ? 'Administrator' : 'Staff',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text('Panel'),
                  subtitle: Text(AtlasEnv.baseUrl),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.phone_android),
                  title: Text('App version'),
                  subtitle: Text('1.0.0'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.logout_rounded,
                color: AtlasColors.danger,
              ),
              title: const Text('Sign out'),
              subtitle: const Text('Revokes this device’s token on the panel.'),
              onTap: session.signOut,
            ),
          ),
          const SizedBox(height: 32),
          const Center(child: AtlasWordmark(size: 26)),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Atlas · game server management',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
