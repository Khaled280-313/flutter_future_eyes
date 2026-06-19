import 'package:flutter/material.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'features/registration/data/repositories/user_repository.dart';
import 'features/registration/presentation/bloc/registration_bloc.dart';
import 'features/registration/presentation/screens/registration_screen.dart';
import 'features/glasses_settings/presentation/bloc/glasses_settings_bloc.dart';
import 'features/glasses_settings/presentation/screens/glasses_settings_screen.dart';
import 'features/camera/presentation/screens/yolo_detection_screen.dart';

/// التطبيق الرئيسي — عيون المستقبل
/// Main application widget with routing and BLoC providers
class FutureEyesApp extends StatelessWidget {
  final UserRepository userRepository;

  const FutureEyesApp({
    super.key,
    required this.userRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<RegistrationBloc>(
          create: (_) => RegistrationBloc(
            userRepository: userRepository,
          ),
        ),
        BlocProvider<GlassesSettingsBloc>(
          create: (_) => GlassesSettingsBloc(),
        ),
      ],
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        // RTL support for Arabic
        locale: const Locale('ar', 'SA'),
        supportedLocales: const [
          Locale('ar', 'SA'),
          Locale('en', 'US'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // High-contrast black & white theme
        theme: AppTheme.darkHighContrast,
        // Routes
        initialRoute: '/registration',
        routes: {
          '/registration': (context) => const RegistrationScreen(),
          '/settings': (context) => const GlassesSettingsScreen(),
          '/camera': (context) => const YoloDetectionScreen(),
        },
        // RTL Directionality wrapper
        builder: (context, child) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
    );
  }
}
