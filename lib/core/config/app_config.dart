import 'environment.dart';

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.appName,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.institutionTimezone,
    required this.defaultCountryCode,
    required this.passwordPolicy,
    required this.enableDemoFallbackNotice,
  });

  final AppEnvironment environment;
  final String appName;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String institutionTimezone;
  final String defaultCountryCode;
  final PasswordPolicy passwordPolicy;
  final bool enableDemoFallbackNotice;

  bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('YOUR_PROJECT');

  static AppConfig beta() {
    return const AppConfig(
      environment: AppEnvironment.beta,
      appName: 'Palee Cantre (Beta)',
      supabaseUrl: String.fromEnvironment(
        'SUPABASE_URL',
        defaultValue: 'https://rzfedzhblpxqmrannypu.supabase.co',
      ),
      supabaseAnonKey: String.fromEnvironment(
        'SUPABASE_ANON_KEY',
        defaultValue: 'sb_publishable_bJi4ynqnDXEGvyaZP1FOdQ_qLsJVv74',
      ),
      institutionTimezone: 'Asia/Vientiane',
      defaultCountryCode: '+856',
      passwordPolicy: PasswordPolicy.beta,
      enableDemoFallbackNotice: true,
    );
  }

  static AppConfig production() {
    return const AppConfig(
      environment: AppEnvironment.production,
      appName: 'Palee Cantre',
      supabaseUrl: String.fromEnvironment(
        'SUPABASE_URL',
        defaultValue: 'https://rzfedzhblpxqmrannypu.supabase.co',
      ),
      supabaseAnonKey: String.fromEnvironment(
        'SUPABASE_ANON_KEY',
        defaultValue: 'sb_publishable_bJi4ynqnDXEGvyaZP1FOdQ_qLsJVv74',
      ),
      institutionTimezone: 'Asia/Vientiane',
      defaultCountryCode: '+856',
      passwordPolicy: PasswordPolicy.production,
      enableDemoFallbackNotice: false,
    );
  }
}
