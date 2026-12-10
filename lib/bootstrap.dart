import 'dart:io';

import 'core/api/api_client.dart';
import 'core/api/dio_factory.dart';
import 'core/storage/token_vault.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/file_repository.dart';
import 'data/repositories/server_repository.dart';
import 'data/services/file_service.dart';
import 'data/services/mobile_auth_service.dart';
import 'data/services/security_service.dart';
import 'data/services/server_service.dart';
import 'ui/features/session/session_view_model.dart';

/// Composition root. Wiring the authenticated client last, then attaching the
/// interceptor, breaks what would otherwise be a cycle: the repository needs an
/// account service, and the account service needs a client that reads tokens
/// from the repository.
class AppContainer {
  AppContainer._({
    required this.client,
    required this.authRepository,
    required this.servers,
    required this.files,
    required this.security,
    required this.session,
  });

  /// Authenticated client for everything under `/api/client`.
  final ApiClient client;
  final AuthRepository authRepository;
  final ServerRepository servers;
  final FileRepository files;
  final SecurityService security;
  final SessionViewModel session;

  factory AppContainer.live() {
    final vault = TokenVault(storage: DioFactory.secureStorage());
    final publicClient = ApiClient(DioFactory.base());

    final authenticatedDio = DioFactory.base();
    final client = ApiClient(authenticatedDio);

    final authRepository = AuthRepository(
      authService: MobileAuthService(publicClient),
      accountService: AccountService(client),
      vault: vault,
    );
    authenticatedDio.interceptors.add(AuthInterceptor(authRepository));

    final session = SessionViewModel(
      auth: authRepository,
      deviceName: _deviceLabel,
    );

    return AppContainer._(
      client: client,
      authRepository: authRepository,
      servers: ServerRepository(ServerService(client)),
      files: FileRepository(FileService(client)),
      security: SecurityService(client),
      session: session,
    );
  }

  /// No extra plugin needed: the OS version string is a stable, non-secret
  /// label for the "revoke this device" list the panel shows.
  static Future<String> _deviceLabel() async {
    final version = Platform.operatingSystemVersion;
    final short = version.length > 48
        ? '${version.substring(0, 48)}…'
        : version;
    return 'Android · $short';
  }

  void dispose() {
    session.dispose();
  }
}
