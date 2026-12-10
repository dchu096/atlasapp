import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/server.dart';
import '../../../data/repositories/server_repository.dart';
import '../../core/theme.dart';
import '../../core/widgets/state_view.dart';
import '../../core/widgets/status_pill.dart';
import '../session/session_view_model.dart';
import 'server_list_view_model.dart';

class ServerListView extends StatefulWidget {
  const ServerListView({
    super.key,
    required this.session,
    required this.repository,
  });

  final SessionViewModel session;
  final ServerRepository repository;

  @override
  State<ServerListView> createState() => _ServerListViewState();
}

class _ServerListViewState extends State<ServerListView> {
  late final ServerListViewModel _viewModel = ServerListViewModel(
    repository: widget.repository,
  );
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.load());
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 320) {
      _viewModel.loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Your servers'),
          actions: [_AccountMenu(session: widget.session)],
        ),
        body: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) => RefreshIndicator(
            onRefresh: () => _viewModel.load(silent: true),
            child: StateView(
              state: _viewModel.state,
              message: _viewModel.errorMessage,
              title: _titleFor(_viewModel.state),
              onRetry: _viewModel.state == ViewState.loading
                  ? null
                  : () => _viewModel.load(),
              emptyMessage: 'No servers are attached to this account yet.',
              child: _list(),
            ),
          ),
        ),
      ),
    );
  }

  String? _titleFor(ViewState state) => switch (state) {
    ViewState.denied => 'Sign-in required',
    ViewState.offline => 'Can’t reach the panel',
    ViewState.error => 'Couldn’t load servers',
    _ => null,
  };

  Widget _list() {
    final servers = _viewModel.servers;
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
      itemCount: servers.length + (_viewModel.hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index >= servers.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _ServerCard(server: servers[index]);
      },
    );
  }
}

class _ServerCard extends StatelessWidget {
  const _ServerCard({required this.server});

  final Server server;

  @override
  Widget build(BuildContext context) {
    final suspended = server.status == ServerStatus.suspended;
    final installing = server.status.blocksActions && !suspended;
    return Card(
      child: ListTile(
        onTap: () => context.push('/servers/${server.identifier}'),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color:
                (suspended
                        ? AtlasColors.danger
                        : installing
                        ? AtlasColors.warning
                        : AtlasColors.teal400)
                    .withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(AtlasRadius.lg),
          ),
          child: Icon(
            suspended
                ? Icons.cloud_off_rounded
                : installing
                ? Icons.hourglass_top_rounded
                : Icons.dns_rounded,
            size: 20,
            color: suspended
                ? AtlasColors.danger
                : installing
                ? AtlasColors.warning
                : AtlasColors.teal400,
          ),
        ),
        title: Text(server.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (server.primaryAddress != null) Text(server.primaryAddress!),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                StatusPill(status: server.status),
                if (server.eggName != null)
                  Text(
                    server.eggName!,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        isThreeLine: true,
      ),
    );
  }
}

class _AccountMenu extends StatelessWidget {
  const _AccountMenu({required this.session});

  final SessionViewModel session;

  @override
  Widget build(BuildContext context) {
    final account = session.account;
    return PopupMenuButton<String>(
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (value) async {
        if (value == 'signout') {
          await session.signOut();
          if (context.mounted) context.go('/login');
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Text(account?.preferredName ?? 'Signed in'),
        ),
        const PopupMenuItem<String>(value: 'signout', child: Text('Sign out')),
      ],
    );
  }
}
