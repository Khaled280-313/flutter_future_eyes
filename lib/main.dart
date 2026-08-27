import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'core/services/database_service.dart';
import 'core/services/tts_service.dart';
import 'core/services/haptic_service.dart';
import 'features/registration/data/repositories/user_repository.dart';

/// نقطة الدخول الرئيسية — تطبيق عيون المستقبل
/// Main entry point for Future Eyes smart glasses app
void main() async {
  // Ensure Flutter is initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait mode for simplicity
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Set system UI to match high-contrast theme
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize SQLite Database
  final dbService = DatabaseService();
  await dbService.initialize();

  // Initialize core services
  final ttsService = TtsService();
  await ttsService.initialize();

  final hapticService = HapticService();
  await hapticService.initialize();

  // Initialize repositories
  final userRepository = UserRepository();

  // Run the app
  runApp(
    FutureEyesApp(
      userRepository: userRepository,
    ),
  );
}
