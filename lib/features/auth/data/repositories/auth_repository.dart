import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../shared/models/user_profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;
  static final _random = Random.secure();

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;

  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  String _generateCandidatePublicId() {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    final n1 = _random.nextInt(10);
    final n2 = _random.nextInt(10);
    final l1 = letters[_random.nextInt(letters.length)];
    final l2 = letters[_random.nextInt(letters.length)];
    return '$n1$n2$l1$l2';
  }

  /// Generates a unique 2-digit + 2-uppercase-letter public ID (e.g. 27AB),
  /// retrying on collision via the `check_public_id_available` RPC.
  Future<String> generateUniquePublicId({int maxAttempts = 12}) async {
    for (var i = 0; i < maxAttempts; i++) {
      final candidate = _generateCandidatePublicId();
      try {
        final available = await _client.rpc(
          'check_public_id_available',
          params: {'p_public_id': candidate},
        );
        if (available == true) {
          return candidate;
        }
      } catch (_) {
        if (i == maxAttempts - 1) rethrow;
      }
    }
    throw Exception('Could not generate a unique ID. Please try again.');
  }

  Future<UserProfile?> fetchCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final data = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (data == null) return null;
    return UserProfile.fromJson(data);
  }

  Future<UserProfile> signInWithPhoneAndPassword({
    required String phoneE164,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      phone: phoneE164,
      password: password,
    );
    if (response.user == null) {
      throw const AuthException('Sign in failed.');
    }
    final profile = await fetchCurrentProfile();
    if (profile == null) {
      throw const AuthException(
        'Registration incomplete. Please complete phone verification.',
      );
    }
    if (!profile.isActive) {
      await _client.auth.signOut();
      throw const AuthException('This account has been deactivated.');
    }
    return profile;
  }

  /// Step 1 of phone registration: creates Auth user with phone + password
  /// which sends the SMS OTP. If the user already exists from an interrupted
  /// registration without a profile, resends OTP.
  Future<void> sendRegistrationOtp({
    required String phoneE164,
    required String password,
  }) async {
    try {
      await _client.auth.signUp(
        phone: phoneE164,
        password: password,
      );
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('already registered')) {
        rethrow;
      }
      rethrow;
    }
  }

  Future<void> resendRegistrationOtp(String phoneE164) async {
    await _client.auth.resend(
      type: OtpType.sms,
      phone: phoneE164,
    );
  }

  /// Verifies OTP and finalizes the student profile atomically via RPC.
  /// Retries public ID generation if a race-condition collision occurs.
  Future<UserProfile> verifyOtpAndCompleteRegistration({
    required String phoneE164,
    required String otpCode,
    required String firstName,
    required String lastName,
    required String publicId,
  }) async {
    final verifyRes = await _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: phoneE164,
      token: otpCode,
    );

    if (verifyRes.user == null) {
      throw const AuthException('OTP verification failed.');
    }

    var currentPublicId = publicId;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final result = await _client.rpc(
          'complete_student_registration',
          params: {
            'p_first_name': firstName.trim(),
            'p_last_name': lastName.trim(),
            'p_public_id': currentPublicId,
            'p_phone_e164': phoneE164,
          },
        );
        return UserProfile.fromJson(Map<String, dynamic>.from(result as Map));
      } on PostgrestException catch (e) {
        if (e.code == '23505' && e.message.contains('public_id')) {
          currentPublicId = await generateUniquePublicId();
          continue;
        }
        rethrow;
      }
    }
    throw Exception('Failed to finalize student profile.');
  }

  Future<void> sendPasswordResetOtp(String phoneE164) async {
    await _client.auth.signInWithOtp(phone: phoneE164);
  }

  Future<void> verifyPasswordResetOtpAndUpdate({
    required String phoneE164,
    required String otpCode,
    required String newPassword,
  }) async {
    await _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: phoneE164,
      token: otpCode,
    );
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> changePassword(String newPassword) async {
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
