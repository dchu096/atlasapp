import '../../config/atlas_env.dart';
import '../../core/api/api_client.dart';
import '../../core/api/panel_envelope.dart';
import '../../core/utils/json.dart';

class TwoFactorSetup {
  const TwoFactorSetup({required this.otpauthUri, required this.secret});

  /// `otpauth://totp/...` — render as a QR for the authenticator app to scan.
  final String otpauthUri;
  final String secret;

  factory TwoFactorSetup.fromEnvelope(Map<String, dynamic> body) {
    final data = asMap(body['data']);
    return TwoFactorSetup(
      otpauthUri: asStringOr(data['image_url_data'], ''),
      secret: asStringOr(data['secret'], ''),
    );
  }
}

/// One active session. The panel returns rows straight from the session store,
/// so field names vary by driver — every read here is defensive on purpose.
class PanelSession {
  const PanelSession({
    required this.id,
    this.ipAddress,
    this.location,
    this.device,
    this.browser,
    this.lastUsedAt,
    this.createdAt,
    this.isCurrent = false,
  });

  final int id;
  final String? ipAddress;
  final String? location;
  final String? device;
  final String? browser;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;
  final bool isCurrent;

  String get label {
    final parts = [
      device,
      browser,
    ].where((e) => e != null && e.isNotEmpty).toList();
    if (parts.isNotEmpty) return parts.join(' · ');
    return location ?? ipAddress ?? 'Session $id';
  }

  factory PanelSession.fromJson(Map<String, dynamic> json) => PanelSession(
    id: asInt(json['id']) ?? 0,
    ipAddress: asString(json['ip_address'] ?? json['ip']),
    location: [
      asString(json['city']),
      asString(json['country']),
    ].where((e) => e != null && e.isNotEmpty).join(', '),
    device: asString(json['device']),
    browser: asString(json['browser']),
    lastUsedAt: asDate(json['last_used_at'] ?? json['last_activity']),
    createdAt: asDate(json['created_at']),
    isCurrent: asBool(json['is_current']),
  );
}

class ApiKeyInfo {
  const ApiKeyInfo({
    required this.identifier,
    this.description,
    this.createdAt,
    this.lastUsedAt,
    this.expiresAt,
    this.deviceName,
    this.platform,
  });

  final String identifier;
  final String? description;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;
  final DateTime? expiresAt;
  final String? deviceName;
  final String? platform;

  bool get isMobile =>
      platform != null || (description?.startsWith('Mobile ·') ?? false);

  factory ApiKeyInfo.fromAttributes(Map<String, dynamic> json) => ApiKeyInfo(
    identifier: asStringOr(json['identifier'], ''),
    description: asString(json['description']),
    createdAt: asDate(json['created_at']),
    lastUsedAt: asDate(json['last_used_at']),
    expiresAt: asDate(json['expires_at']),
    deviceName: asString(json['device_name']),
    platform: asString(json['platform']),
  );
}

/// Account security, all of which the panel already exposes under
/// `/api/client/account/*` and already accepts a bearer token for.
class SecurityService {
  SecurityService(this._client);

  final ApiClient _client;

  static const String _account = '${AtlasEnv.clientPrefix}/account';

  Future<TwoFactorSetup> twoFactorSetup() =>
      _client.get('$_account/two-factor').then(TwoFactorSetup.fromEnvelope);

  /// Returns the recovery tokens, shown once.
  Future<List<String>> enableTwoFactor({
    required String code,
    required String password,
  }) async {
    final body = await _client.post(
      '$_account/two-factor',
      body: {'code': code, 'password': password},
    );
    return (asMap(itemAttributes(body))['tokens'] as List?)
            ?.map((e) => '$e')
            .toList() ??
        const <String>[];
  }

  Future<void> disableTwoFactor({required String password}) => _client.post(
    '$_account/two-factor/disable',
    body: {'password': password},
  );

  Future<List<PanelSession>> sessions() async {
    final body = await _client.get('$_account/sessions');
    final data = body['data'];
    final rows = data is List ? data : listItems(body);
    return rows.whereType<Map>().map((row) {
      final typed = row.cast<String, dynamic>();
      return PanelSession.fromJson(
        typed.containsKey('attributes') ? asMap(typed['attributes']) : typed,
      );
    }).toList();
  }

  Future<void> revokeSession(int id) =>
      _client.delete('$_account/sessions/$id');

  Future<void> revokeOtherSessions() =>
      _client.delete('$_account/sessions/others');

  Future<List<ApiKeyInfo>> apiKeys() async {
    final body = await _client.get('$_account/api-keys');
    return listItems(body).map(ApiKeyInfo.fromAttributes).toList();
  }

  Future<void> revokeApiKey(String identifier) =>
      _client.delete('$_account/api-keys/$identifier');
}
