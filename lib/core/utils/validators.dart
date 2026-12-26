import '../config/environment.dart';

abstract final class Validators {
  static String? requiredName(String? value, {String fieldName = 'Name'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '$fieldName is required';
    }
    if (trimmed.length > 50) {
      return '$fieldName must be 50 characters or fewer';
    }
    return null;
  }

  static String? password(String? value, PasswordPolicy policy) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Password is required';
    }
    if (raw.length < policy.minLength || raw.length > policy.maxLength) {
      return 'Password must be ${policy.minLength}–${policy.maxLength} characters';
    }
    if (policy.requireLetter && !RegExp(r'[A-Za-z]').hasMatch(raw)) {
      return 'Include at least one letter';
    }
    if (policy.requireNumber && !RegExp(r'[0-9]').hasMatch(raw)) {
      return 'Include at least one number';
    }
    if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(raw)) {
      return 'Use only letters and numbers';
    }
    return null;
  }

  static String? phoneLocal(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[\s\-]'), '');
    if (digits.isEmpty) {
      return 'Phone number is required';
    }
    if (!RegExp(r'^[0-9]{6,15}$').hasMatch(digits)) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  static String toE164(String countryCode, String localPhone) {
    var digits = localPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0') && digits.length > 6) {
      digits = digits.substring(1);
    }
    final prefix = countryCode.startsWith('+') ? countryCode : '+$countryCode';
    return '$prefix$digits';
  }

  static String? otpCode(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.length != 6 || !RegExp(r'^[0-9]{6}$').hasMatch(trimmed)) {
      return 'Enter the 6-digit verification code';
    }
    return null;
  }

  static String? priceLak(String? value) {
    final trimmed = (value ?? '').replaceAll(',', '').trim();
    if (trimmed.isEmpty) {
      return 'Price is required';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0) {
      return 'Enter a valid LAK amount';
    }
    return null;
  }
}
