import 'app.dart';
import 'core/config/app_config.dart';

/// Beta entry point (default `lib/main.dart`).
Future<void> main() async {
  await runSchoolApp(AppConfig.beta());
}
