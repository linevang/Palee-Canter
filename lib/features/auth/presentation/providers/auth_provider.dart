import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../shared/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';

class AuthSessionState {
  const AuthSessionState({
    this.isLoading = true,
    this.profile,
    this.errorMessage,
  });

  final bool isLoading;
  final UserProfile? profile;
  final String? errorMessage;

  bool get isAuthenticated => profile != null && profile!.isActive;

  AuthSessionState copyWith({
    bool? isLoading,
    UserProfile? profile,
    bool clearProfile = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthSessionState(
      isLoading: isLoading ?? this.isLoading,
      profile: clearProfile ? null : (profile ?? this.profile),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final authSessionProvider =
    StateNotifierProvider<AuthSessionNotifier, AuthSessionState>((ref) {
  return AuthSessionNotifier(ref);
});

class AuthSessionNotifier extends StateNotifier<AuthSessionState> {
  AuthSessionNotifier(this._ref) : super(const AuthSessionState()) {
    _restoreSession();
  }

  final Ref _ref;

  Future<void> _restoreSession() async {
    if (!SupabaseService.isInitialized) {
      state = const AuthSessionState(isLoading: false);
      return;
    }

    try {
      final repo = _ref.read(authRepositoryProvider);
      final profile = await repo.fetchCurrentProfile();
      if (profile != null && !profile.isActive) {
        await repo.signOut();
        state = const AuthSessionState(
          isLoading: false,
          errorMessage: 'This account has been deactivated.',
        );
        return;
      }
      state = AuthSessionState(isLoading: false, profile: profile);
    } catch (e) {
      state = AuthSessionState(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> refreshProfile() async {
    if (!SupabaseService.isInitialized) return;
    try {
      final profile = await _ref.read(authRepositoryProvider).fetchCurrentProfile();
      state = state.copyWith(isLoading: false, profile: profile, clearError: true);
    } catch (_) {}
  }

  void setProfile(UserProfile profile) {
    state = AuthSessionState(isLoading: false, profile: profile);
  }

  Future<void> signOut() async {
    if (SupabaseService.isInitialized) {
      await _ref.read(authRepositoryProvider).signOut();
    }
    state = const AuthSessionState(isLoading: false);
  }
}
