enum AppEnvironment {
  beta,
  production,
}

class PasswordPolicy {
  const PasswordPolicy({
    required this.minLength,
    required this.maxLength,
    required this.requireLetter,
    required this.requireNumber,
  });

  final int minLength;
  final int maxLength;
  final bool requireLetter;
  final bool requireNumber;

  static const beta = PasswordPolicy(
    minLength: 6,
    maxLength: 10,
    requireLetter: true,
    requireNumber: true,
  );

  static const production = PasswordPolicy(
    minLength: 8,
    maxLength: 32,
    requireLetter: true,
    requireNumber: true,
  );
}
