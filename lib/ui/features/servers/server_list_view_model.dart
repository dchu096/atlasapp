import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../../data/models/server.dart';
import '../../../data/repositories/server_repository.dart';
import '../../core/widgets/state_view.dart';

class ServerListViewModel extends ChangeNotifier {
  ServerListViewModel({required this._repository});

  final ServerRepository _repository;

  ViewState _state = ViewState.loading;
  List<Server> _servers = const [];
  Object? _error;
  bool _loadingMore = false;
  int _page = 1;
  bool _hasMore = false;

  ViewState get state => _state;
  List<Server> get servers => _servers;
  bool get isLoadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get errorMessage => _error == null ? null : describeFailure(_error!);

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      _state = ViewState.loading;
      _error = null;
      notifyListeners();
    }
    try {
      final page = await _repository.list();
      _servers = page.servers;
      _page = page.currentPage;
      _hasMore = page.hasMore;
      _state = _servers.isEmpty ? ViewState.empty : ViewState.ready;
      _error = null;
    } on Object catch (error) {
      _error = error;
      _state = viewStateFor(error);
      // Keep the last known list visible behind a stale banner on refresh.
      if (silent && _servers.isNotEmpty) _state = ViewState.ready;
    }
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    notifyListeners();
    try {
      final page = await _repository.list(page: _page + 1);
      _servers = [..._servers, ...page.servers];
      _page = page.currentPage;
      _hasMore = page.hasMore;
    } on Object {
      // Surface the first page only; the retry affordance stays on the footer.
      _hasMore = false;
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }
}
