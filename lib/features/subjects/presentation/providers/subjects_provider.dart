import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../shared/models/user_role.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/subject_models.dart';
import '../../data/repositories/subjects_repository.dart';

final todaySchedulesProvider =
    FutureProvider.autoDispose<List<TodayScheduleItem>>((ref) async {
  final profile = ref.watch(authSessionProvider).profile;
  if (profile == null || !SupabaseService.isInitialized) return [];
  if (profile.role == UserRole.admin) return [];

  return ref.read(subjectsRepositoryProvider).fetchTodaySchedulesForUser(
        userId: profile.id,
        isTeacher: profile.role == UserRole.teacher,
      );
});

final activeSubjectsProvider =
    FutureProvider.autoDispose<List<SubjectModel>>((ref) async {
  if (!SupabaseService.isInitialized) return [];
  return ref.read(subjectsRepositoryProvider).fetchSubjects();
});
