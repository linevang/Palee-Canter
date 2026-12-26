import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/routing/app_router.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/date_formatter.dart';
import 'features/auth/presentation/providers/auth_provider.dart';

Future<void> runSchoolApp(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();
  DateFormatter.ensureInitialized();
  await SupabaseService.initialize(config);

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
      ],
      child: const SchoolLearningApp(),
    ),
  );
}

class SchoolLearningApp extends ConsumerWidget {
  const SchoolLearningApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final session = ref.watch(authSessionProvider);
    final router = ref.watch(routerProvider);

    if (session.isLoading) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: config.appName,
        theme: AppTheme.dark(),
        home: const Scaffold(
          backgroundColor: AppColors.background,
          body: Center(
            child: CircularProgressIndicator(color: AppColors.green),
          ),
        ),
      );
    }

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: config.appName,
      theme: AppTheme.dark(),
      routerConfig: router,
    );
  }
}
