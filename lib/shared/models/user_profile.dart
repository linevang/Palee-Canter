import 'user_role.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.publicId,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.phoneE164,
    this.avatarUrl,
    this.dateOfBirth,
    this.isActive = true,
    this.createdAt,
  });

  final String id;
  final String publicId;
  final String firstName;
  final String lastName;
  final UserRole role;
  final String? phoneE164;
  final String? avatarUrl;
  final DateTime? dateOfBirth;
  final bool isActive;
  final DateTime? createdAt;

  String get fullName => '$firstName $lastName'.trim();

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      publicId: (json['public_id'] as String?) ?? '',
      firstName: (json['first_name'] as String?) ?? '',
      lastName: (json['last_name'] as String?) ?? '',
      role: UserRole.fromString(json['role'] as String?),
      phoneE164: json['phone_e164'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      dateOfBirth: json['date_of_birth'] != null
          ? DateTime.tryParse(json['date_of_birth'] as String)
          : null,
      isActive: (json['is_active'] as bool?) ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  UserProfile copyWith({
    String? firstName,
    String? lastName,
    UserRole? role,
    String? phoneE164,
    String? avatarUrl,
    DateTime? dateOfBirth,
    bool? isActive,
  }) {
    return UserProfile(
      id: id,
      publicId: publicId,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      role: role ?? this.role,
      phoneE164: phoneE164 ?? this.phoneE164,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }
}
