import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../shared/models/user_role.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/chat_models.dart';
import '../../data/repositories/messages_repository.dart';

final myChatGroupsProvider =
    FutureProvider.autoDispose<List<ChatGroupSummary>>((ref) async {
  final profile = ref.watch(authSessionProvider).profile;
  if (profile == null || !SupabaseService.isInitialized) return [];

  return ref.read(messagesRepositoryProvider).fetchMyGroups(
        userId: profile.id,
        isTeacher: profile.role == UserRole.teacher,
        isAdmin: profile.role == UserRole.admin,
      );
});

final totalUnreadMessagesProvider = Provider.autoDispose<int>((ref) {
  final groups = ref.watch(myChatGroupsProvider).valueOrNull;
  if (groups == null) return 0;
  return groups.fold(0, (sum, g) => sum + g.unreadCount);
});
