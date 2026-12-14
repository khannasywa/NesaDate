/// The authenticated account as returned by `UserResource`
/// (`GET /user`, login, register). Nested profile/settings are kept as raw
/// maps for now; dedicated DTOs land with the profile phase.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    this.isActive,
    this.emailVerifiedAt,
    this.lastActiveAt,
    this.createdAt,
    this.updatedAt,
    this.profile,
    this.settings,
  });

  final int id;
  final String name;
  final String email;
  final String? role;
  final bool? isActive;
  final DateTime? emailVerifiedAt;
  final DateTime? lastActiveAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic>? settings;

  bool get isEmailVerified => emailVerifiedAt != null;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) =>
        value is String ? DateTime.tryParse(value) : null;

    Map<String, dynamic>? parseMap(dynamic value) =>
        value is Map ? Map<String, dynamic>.from(value) : null;

    return AppUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString(),
      isActive: json['is_active'] is bool ? json['is_active'] as bool : null,
      emailVerifiedAt: parseDate(json['email_verified_at']),
      lastActiveAt: parseDate(json['last_active_at']),
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
      profile: parseMap(json['profile']),
      settings: parseMap(json['settings']),
    );
  }
}
