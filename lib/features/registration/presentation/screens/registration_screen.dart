import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/haptic_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/screen_wrapper.dart';
import '../../../../shared/widgets/giant_button.dart';
import '../../../../shared/widgets/accessible_text_field.dart';
import '../bloc/registration_bloc.dart';
import '../bloc/registration_event.dart';
import '../bloc/registration_state.dart';

/// شاشة التسجيل — الاسم ورقم الطوارئ
/// Registration screen for name and emergency number
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _nameController = TextEditingController();
  final _emergencyController = TextEditingController();
  final _tts = TtsService();
  final _haptic = HapticService();

  @override
  void initState() {
    super.initState();
    // Load existing data if available
    context.read<RegistrationBloc>().add(LoadRegistration());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emergencyController.dispose();
    super.dispose();
  }

  void _submitForm() {
    _haptic.mediumTap();
    context.read<RegistrationBloc>().add(
          SubmitRegistration(
            name: _nameController.text,
            emergencyNumber: _emergencyController.text,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return ScreenWrapper(
      screenTitle: AppStrings.registrationTitle,
      ttsAnnouncement: AppStrings.registrationWelcome,
      child: BlocListener<RegistrationBloc, RegistrationState>(
        listener: (context, state) {
          if (state is RegistrationSuccess) {
            _haptic.successPattern();
            _tts.speak(
              '${AppStrings.registrationSuccess} ${state.user.name}',
            );
            // Navigate to glasses settings after success
            Future.delayed(const Duration(seconds: 3), () {
              if (context.mounted) {
                Navigator.pushReplacementNamed(context, '/settings');
              }
            });
          } else if (state is RegistrationError) {
            _haptic.errorPattern();
            _tts.speak(state.message);
          } else if (state is RegistrationLoaded) {
            _nameController.text = state.user.name;
            _emergencyController.text = state.user.emergencyNumber;
            // إذا كانت البيانات مسجلة مسبقاً، تخطي شاشة التسجيل وانتقل مباشرة إلى شاشة الإعدادات
            if (context.mounted) {
              Navigator.pushReplacementNamed(context, '/settings');
            }
          }
        },
        child: BlocBuilder<RegistrationBloc, RegistrationState>(
          builder: (context, state) {
            return GestureDetector(
              // Swipe down to submit (accessibility gesture)
              onVerticalDragEnd: (details) {
                if (details.primaryVelocity != null &&
                    details.primaryVelocity! > 300) {
                  _submitForm();
                }
              },
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Title
                    Semantics(
                      header: true,
                      child: Text(
                        AppStrings.registrationTitle,
                        style: Theme.of(context).textTheme.displayMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacingXLarge),

                    // Name field
                    AccessibleTextField(
                      label: AppStrings.nameLabel,
                      semanticLabel: AppStrings.nameSemantic,
                      hint: AppStrings.nameHint,
                      controller: _nameController,
                      keyboardType: TextInputType.name,
                      autofocus: true,
                      errorText: state is RegistrationError &&
                              state.message == AppStrings.nameRequired
                          ? state.message
                          : null,
                    ),
                    const SizedBox(height: AppTheme.spacingLarge),

                    // Emergency number field
                    AccessibleTextField(
                      label: AppStrings.emergencyNumberLabel,
                      semanticLabel: AppStrings.emergencyNumberSemantic,
                      hint: AppStrings.emergencyNumberHint,
                      controller: _emergencyController,
                      keyboardType: TextInputType.phone,
                      errorText: state is RegistrationError &&
                              state.message == AppStrings.numberRequired
                          ? state.message
                          : null,
                    ),
                    const SizedBox(height: AppTheme.spacingXLarge),

                    // Submit button
                    GiantButton(
                      text: AppStrings.submitButton,
                      semanticLabel: AppStrings.submitSemantic,
                      semanticHint: 'انقر مرتين للتسجيل',
                      icon: Icons.check_circle,
                      onPressed: _submitForm,
                      isLoading: state is RegistrationLoading,
                    ),

                    const SizedBox(height: AppTheme.spacingLarge),

                    // Status feedback
                    if (state is RegistrationSuccess)
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.all(AppTheme.spacingMedium),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppTheme.accentGreen,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppTheme.buttonBorderRadius,
                            ),
                          ),
                          child: Text(
                            '${AppStrings.registrationSuccess} ${state.user.name}',
                            style: const TextStyle(
                              fontSize: AppTheme.fontSizeMedium,
                              color: AppTheme.accentGreen,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
