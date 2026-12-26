import 'app.dart';
import 'core/config/app_config.dart';

Future<void> main() async {
  await runSchoolApp(AppConfig.production());
}
