import 'package:flutter/foundation.dart';

/// Single place where the panel origin and tuning constants live.
///
/// Widgets and repositories must never hardcode a URL or read this for
/// anything other than building a request.
class AtlasEnv {
  const AtlasEnv._();

  static const String prodBaseUrl = 'https://panel.dchu096.me';

  static const String baseUrl = String.fromEnvironment(
    'ATLAS_BASE_URL',
    defaultValue: prodBaseUrl,
  );

  static const String clientPrefix = '/api/client';
  static const String mobileAuthPrefix = '/api/mobile/auth';

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 25);

  /// The panel caches per-server stats for 20 seconds, so polling faster only
  /// spends battery and request quota without returning fresher numbers.
  static const Duration resourcePollInterval = Duration(seconds: 15);

  /// Reauthenticate slightly before the server-side expiry so an in-flight
  /// request never races the token's death.
  static const Duration expirySafetyMargin = Duration(minutes: 2);

  /// Lets a developer paste an existing `ptlc_` key and exercise every screen
  /// before the mobile auth endpoints exist. Never available in release.
  static bool get allowsManualToken => kDebugMode;
}
