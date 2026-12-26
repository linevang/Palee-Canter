import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../shared/models/user_role.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(storageServiceProvider),
  );
});

class ProfileRepository {
  ProfileRepository(this._client, this._storage);

  final SupabaseClient _client;
  final StorageService _storage;

  Future<List<String>> fetchUserSubjectSummaries({
    required String userId,
    required UserRole role,
  }) async {
    if (role == UserRole.admin) return [];

    final rows = role == UserRole.teacher
        ? await _client
            .from('class_teachers')
            .select('classes(name, subjects(name))')
            .eq('teacher_id', userId)
        : await _client
            .from('class_students')
            .select('classes(name, subjects(name))')
            .eq('student_id', userId);

    return List<Map<String, dynamic>>.from(rows).map((r) {
      final cls = r['classes'] as Map<String, dynamic>?;
      final subj = cls?['subjects'] as Map<String, dynamic>?;
      final sName = subj?['name'] as String? ?? 'Subject';
      final cName = cls?['name'] as String? ?? 'Class';
      return '$sName – $cName';
    }).toList();
  }

  Future<void> updatePersonalInfo({
    required String userId,
    required String firstName,
    required String lastName,
    DateTime? dateOfBirth,
    Uint8List? newAvatarBytes,
    String avatarExt = 'jpg',
  }) async {
    String? avatarUrl;
    if (newAvatarBytes != null) {
      avatarUrl = await _storage.uploadAvatar(
        userId: userId,
        bytes: newAvatarBytes,
        extension: avatarExt,
      );
    }

    final payload = <String, dynamic>{
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'date_of_birth': dateOfBirth != null
          ? DateFormat('yyyy-MM-dd').format(dateOfBirth)
          : null,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    };

    await _client.from('profiles').update(payload).eq('id', userId);
  }
}
