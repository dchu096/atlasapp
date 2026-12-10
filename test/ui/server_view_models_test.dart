import 'dart:async';

import 'package:atlasdart/core/api/api_exception.dart';
import 'package:atlasdart/data/models/power_signal.dart';
import 'package:atlasdart/data/models/server.dart';
import 'package:atlasdart/data/models/server_usage.dart';
import 'package:atlasdart/data/repositories/server_repository.dart';
import 'package:atlasdart/ui/core/widgets/state_view.dart';
import 'package:atlasdart/ui/features/servers/server_detail_view_model.dart';
import 'package:atlasdart/ui/features/servers/server_list_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Repo extends Mock implements ServerRepository {}

Server _server({
  ServerStatus status = ServerStatus.ok,
  List<String> permissions = const [
    'control-start',
    'control-stop',
    'control-restart',
  ],
}) => Server(
  identifier: 'abc123',
  uuid: 'uuid-1',
  name: 'Survival',
  status: status,
  limits: const ServerLimits(memory: 4096, disk: 25600, cpu: 400),
  permissions: permissions,
);

const _running = ServerUsage(
  state: PowerState.running,
  isSuspended: false,
  memoryBytes: 1024,
  cpuAbsolute: 12,
  diskBytes: 2048,
  networkRxBytes: 0,
  networkTxBytes: 0,
  uptimeSeconds: 60,
);

void main() {
  setUpAll(() {
    registerFallbackValue(ServerPage.empty);
    registerFallbackValue(PowerSignal.start);
  });

  group('ServerListViewModel', () {
    late _Repo repo;
    late ServerListViewModel vm;

    setUp(() {
      repo = _Repo();
      vm = ServerListViewModel(repository: repo);
    });

    test('starts in the loading state', () {
      expect(vm.state, ViewState.loading);
    });

    test('populates and becomes ready', () async {
      when(
        () => repo.list(
          page: any(named: 'page'),
          adminScope: any(named: 'adminScope'),
        ),
      ).thenAnswer(
        (_) async => ServerPage(
          servers: [_server()],
          total: 1,
          currentPage: 1,
          totalPages: 1,
        ),
      );

      await vm.load();

      expect(vm.state, ViewState.ready);
      expect(vm.servers, hasLength(1));
      expect(vm.hasMore, isFalse);
    });

    test('an account with no servers shows the empty state', () async {
      when(
        () => repo.list(
          page: any(named: 'page'),
          adminScope: any(named: 'adminScope'),
        ),
      ).thenAnswer((_) async => ServerPage.empty);

      await vm.load();

      expect(vm.state, ViewState.empty);
    });

    test('a forbidden list shows the denied state, not stale data', () async {
      when(
        () => repo.list(
          page: any(named: 'page'),
          adminScope: any(named: 'adminScope'),
        ),
      ).thenAnswer(
        (_) async =>
            throw const ApiException(ApiFailure.forbidden, 'No permission.'),
      );

      await vm.load();

      expect(vm.state, ViewState.denied);
      expect(vm.errorMessage, 'No permission.');
      expect(vm.servers, isEmpty);
    });

    test('a network failure shows the offline state', () async {
      when(
        () => repo.list(
          page: any(named: 'page'),
          adminScope: any(named: 'adminScope'),
        ),
      ).thenAnswer(
        (_) async => throw const ApiException(
          ApiFailure.network,
          'Cannot reach the panel.',
        ),
      );

      await vm.load();

      expect(vm.state, ViewState.offline);
    });

    test('loadMore appends and stops at the last page', () async {
      when(() => repo.list(page: 1, adminScope: false)).thenAnswer(
        (_) async => ServerPage(
          servers: [_server()],
          total: 2,
          currentPage: 1,
          totalPages: 2,
        ),
      );
      when(() => repo.list(page: 2, adminScope: false)).thenAnswer(
        (_) async => ServerPage(
          servers: [_server()],
          total: 2,
          currentPage: 2,
          totalPages: 2,
        ),
      );

      await vm.load();
      expect(vm.hasMore, isTrue);

      await vm.loadMore();

      expect(vm.servers, hasLength(2));
      expect(vm.hasMore, isFalse);
    });
  });

  group('ServerDetailViewModel', () {
    late _Repo repo;
    late ServerDetailViewModel vm;

    setUp(() {
      repo = _Repo();
      vm = ServerDetailViewModel(
        repository: repo,
        identifier: 'abc123',
        pollInterval: const Duration(milliseconds: 40),
      );
    });

    tearDown(() {
      vm.dispose();
    });

    test('exposes server and usage once loaded', () async {
      when(() => repo.detailWithUsage('abc123'))
          .thenAnswer((_) async => (_server(), _running));

      await vm.load();

      expect(vm.state, ViewState.ready);
      expect(vm.server?.name, 'Survival');
      expect(vm.usage?.state, PowerState.running);
      expect(vm.canSendPower, isTrue);
    });

    test(
      'still renders config when the daemon cannot answer for usage',
      () async {
        when(() => repo.detailWithUsage('abc123'))
            .thenAnswer((_) async => (_server(), null));

        await vm.load();

        expect(vm.state, ViewState.ready);
        expect(vm.usage, isNull);
      },
    );

    test('a suspended server disables power controls', () async {
      when(() => repo.detailWithUsage('abc123')).thenAnswer(
        (_) async => (_server(status: ServerStatus.suspended), _running),
      );

      await vm.load();

      expect(vm.canSendPower, isFalse);
      verifyNever(() => repo.usage(any()));
    });

    test('sends a signal and reloads', () async {
      when(() => repo.detailWithUsage('abc123'))
          .thenAnswer((_) async => (_server(), _running));
      when(() => repo.usage(any())).thenAnswer((_) async => _running);
      when(() => repo.sendPower('abc123', PowerSignal.stop))
          .thenAnswer((_) async {});
      await vm.load();

      await vm.sendPower(PowerSignal.stop);

      verify(() => repo.sendPower('abc123', PowerSignal.stop)).called(1);
      expect(vm.actionError, isNull);
      expect(vm.pendingSignal, isNull);
    });

    test('a refused power action surfaces inline instead of throwing away the page', () async {
      when(() => repo.detailWithUsage('abc123'))
          .thenAnswer((_) async => (_server(), _running));
      when(() => repo.usage(any())).thenAnswer((_) async => _running);
      when(() => repo.sendPower(any(), any())).thenAnswer(
        (_) async => throw const ApiException(
          ApiFailure.forbidden,
          'No control-stop permission.',
        ),
      );
      await vm.load();

      await vm.sendPower(PowerSignal.stop);

      expect(vm.actionError, 'No control-stop permission.');
      expect(vm.state, ViewState.ready);
      expect(vm.server, isNotNull);
    });

    test('ignores a power request while one is in flight', () async {
      when(() => repo.detailWithUsage('abc123'))
          .thenAnswer((_) async => (_server(), _running));
      when(() => repo.usage(any())).thenAnswer((_) async => _running);
      final gate = Completer<void>();
      when(() => repo.sendPower(any(), any())).thenAnswer((_) => gate.future);
      await vm.load();

      final first = vm.sendPower(PowerSignal.stop);
      await pumpEventQueue();
      expect(vm.canSendPower, isFalse);
      await vm.sendPower(PowerSignal.start);

      gate.complete();
      await first;
      verify(() => repo.sendPower(any(), PowerSignal.stop)).called(1);
      verifyNever(() => repo.sendPower(any(), PowerSignal.start));
    });

    test('polls usage on an interval while the server is usable', () async {
      var ticks = 0;
      when(() => repo.detailWithUsage('abc123'))
          .thenAnswer((_) async => (_server(), _running));
      when(() => repo.usage(any())).thenAnswer((_) async {
        ticks++;
        return _running;
      });

      await vm.load();
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(ticks, greaterThan(1));
    });

    test('stops polling once disposed', () async {
      // Its own view model, because the group's is disposed by tearDown.
      final owned = ServerDetailViewModel(
        repository: repo,
        identifier: 'abc123',
        pollInterval: const Duration(milliseconds: 40),
      );
      var ticks = 0;
      when(() => repo.detailWithUsage('abc123'))
          .thenAnswer((_) async => (_server(), _running));
      when(() => repo.usage(any())).thenAnswer((_) async {
        ticks++;
        return _running;
      });
      await owned.load();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(ticks, greaterThan(0));

      final beforeDispose = ticks;
      owned.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(ticks, beforeDispose);
    });
  });
}
