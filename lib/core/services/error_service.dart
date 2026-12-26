import 'package:supabase_flutter/supabase_flutter.dart';

abstract final class ErrorService {
  static String message(Object error) {
    final raw = error.toString();
    if (raw.contains('SocketException') || raw.contains('Failed host lookup')) {
      return 'Network error. Please check your internet connection and DNS.';
    }
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('socketexception') || msg.contains('failed host lookup')) {
        return 'Network error. Please check your internet connection and DNS.';
      }
      if (msg.contains('invalid login credentials')) {
        return 'Incorrect phone number or password.';
      }
      if (msg.contains('otp') || msg.contains('token')) {
        return 'Invalid or expired verification code.';
      }
      if (msg.contains('already registered') || msg.contains('duplicate')) {
        return 'This phone number is already registered.';
      }
      if (msg.contains('rate limit')) {
        return 'Too many attempts. Please wait a moment and try again.';
      }
      return error.message;
    }
    if (error is PostgrestException) {
      if (error.code == '23505') {
        return 'This record already exists.';
      }
      if (error.code == '42501') {
        return 'You do not have permission to perform this action.';
      }
      return error.message;
    }
    if (error is StorageException) {
      return 'Image upload failed: ${error.message}';
    }
    return raw.replaceFirst('Exception: ', '');
  }
}
