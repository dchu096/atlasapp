import '../../core/api/panel_envelope.dart';
import '../../core/utils/json.dart';

/// `GET /api/client/account`, transformed by `AccountTransformer`.
///
/// `admin` maps to the panel's `root_admin` column. Support staff reach the
/// admin area through `admin.access` instead, so `canAccessAdmin` is the signal
/// the app uses — never a Flutter-side guess.
class Account {
  const Account({
    required this.id,
    required this.username,
    required this.isAdmin,
    required this.isMaintainer,
    this.twoFactorEnabled = false,
    this.canAccessAdmin = false,
    this.staffPermissions = const [],
    this.email,
    this.displayName,
    this.avatarUrl,
  });

  final int id;
  final String username;
  final bool isAdmin;
  final bool isMaintainer;
  final bool twoFactorEnabled;
  final bool canAccessAdmin;
  final List<String> staffPermissions;
  final String? email;
  final String? displayName;
  final String? avatarUrl;

  String get preferredName =>
      (displayName?.isNotEmpty ?? false) ? displayName! : username;

  bool get canViewFleet => canAccessAdmin || isAdmin || isMaintainer;

  /// Convenience for hiding actions the panel would refuse anyway. Display only:
  /// every request is still authorized server-side.
  bool hasStaffPermission(String permission) =>
      isAdmin || staffPermissions.contains(permission);

  Account copyWith({bool? twoFactorEnabled}) => Account(
    id: id,
    username: username,
    isAdmin: isAdmin,
    isMaintainer: isMaintainer,
    twoFactorEnabled: twoFactorEnabled ?? this.twoFactorEnabled,
    canAccessAdmin: canAccessAdmin,
    staffPermissions: staffPermissions,
    email: email,
    displayName: displayName,
    avatarUrl: avatarUrl,
  );

  factory Account.fromEnvelope(Map<String, dynamic> body) {
    final attributes = itemAttributes(body);
    final first = asString(attributes['first_name']);
    final last = asString(attributes['last_name']);
    final fullName = [?first, ?last].join(' ');

    return Account(
      id: asInt(attributes['id']) ?? 0,
      username: asStringOr(attributes['username'], 'account'),
      isAdmin: asBool(attributes['admin']),
      isMaintainer: asBool(attributes['maintainer']),
      twoFactorEnabled: asBool(attributes['two_factor_enabled']),
      canAccessAdmin: asBool(attributes['can_access_admin']),
      staffPermissions:
          (attributes['staff_permissions'] as List?)
              ?.map((e) => '$e')
              .toList() ??
          const [],
      email: asString(attributes['email']),
      displayName: fullName.isEmpty ? null : fullName,
      avatarUrl: asString(attributes['avatar_url']),
    );
  }
}
