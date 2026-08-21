import 'package:flutter_dotenv/flutter_dotenv.dart';

enum AppFlavor { dev,qa, prod }

class EnvConfig {
  static AppFlavor get flavor {
    switch (dotenv.env['FLAVOR']) {
      case 'prod':
        return AppFlavor.prod;
         case 'qa':
        return AppFlavor.qa;
      default:
        return AppFlavor.dev;
    }
  }

  static String get appName =>
      dotenv.env['APP_NAME'] ?? 'MyApp';

  static String get baseUrl =>
      dotenv.env['BASE_URL'] ?? '';

      static String get prefix =>
      dotenv.env['PREFIX'] ?? '';
}
