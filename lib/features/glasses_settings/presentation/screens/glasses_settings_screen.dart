import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/haptic_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/screen_wrapper.dart';
import '../../../../shared/widgets/giant_button.dart';
import '../../domain/models/connection_status.dart' as models;
import '../bloc/glasses_settings_bloc.dart';
import '../bloc/glasses_settings_event.dart';
import '../bloc/glasses_settings_state.dart';

/// شاشة إعدادات النظارة — بلوتوث وواي فاي
/// Glasses settings screen with Bluetooth and WiFi mock buttons
class GlassesSettingsScreen extends StatelessWidget {
  const GlassesSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tts = TtsService();
    final haptic = HapticService();

    return ScreenWrapper(
      screenTitle: AppStrings.settingsTitle,
      ttsAnnouncement: AppStrings.settingsWelcome,
      child: BlocListener<GlassesSettingsBloc, GlassesSettingsState>(
        listener: (context, state) {
          // Announce Bluetooth status changes
          if (state.bluetoothStatus.state == models.ConnectionState.connecting) {
            tts.speak(AppStrings.connecting);
          } else if (state.bluetoothStatus.state ==
              models.ConnectionState.connected) {
            haptic.successPattern();
            tts.speak(
              '${AppStrings.connected} عبر البلوتوث',
            );
          }

          // Announce WiFi status changes
          if (state.wifiStatus.state == models.ConnectionState.connecting) {
            tts.speak(AppStrings.connecting);
          } else if (state.wifiStatus.state ==
              models.ConnectionState.connected) {
            haptic.successPattern();
            tts.speak(
              '${AppStrings.connected} عبر الواي فاي',
            );
          }
        },
        child: BlocBuilder<GlassesSettingsBloc, GlassesSettingsState>(
          builder: (context, state) {
            return GestureDetector(
              // Swipe left to go to camera
              onHorizontalDragEnd: (details) {
                if (details.primaryVelocity != null &&
                    details.primaryVelocity! < -300) {
                  Navigator.pushNamed(context, '/camera');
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
                        AppStrings.settingsTitle,
                        style: Theme.of(context).textTheme.displayMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacingXLarge),

                    // Bluetooth button
                    GiantButton(
                      text: AppStrings.connectBluetooth,
                      semanticLabel: AppStrings.bluetoothSemantic,
                      icon: Icons.bluetooth,
                      isLoading: state.bluetoothStatus.state ==
                          models.ConnectionState.connecting,
                      backgroundColor:
                          state.bluetoothStatus.state ==
                                  models.ConnectionState.connected
                              ? AppTheme.accentGreen
                              : AppTheme.primaryWhite,
                      onPressed: () {
                        haptic.mediumTap();
                        context.read<GlassesSettingsBloc>().add(ConnectBluetooth());
                      },
                    ),
                    const SizedBox(height: AppTheme.spacingSmall),

                    // Bluetooth status
                    _buildStatusIndicator(
                      context,
                      state.bluetoothStatus.state,
                      'البلوتوث',
                    ),

                    const SizedBox(height: AppTheme.spacingLarge),

                    // WiFi button
                    GiantButton(
                      text: AppStrings.connectWifi,
                      semanticLabel: AppStrings.wifiSemantic,
                      icon: Icons.wifi,
                      isLoading: state.wifiStatus.state ==
                          models.ConnectionState.connecting,
                      backgroundColor:
                          state.wifiStatus.state ==
                                  models.ConnectionState.connected
                              ? AppTheme.accentGreen
                              : AppTheme.primaryWhite,
                      onPressed: () {
                        haptic.mediumTap();
                        context.read<GlassesSettingsBloc>().add(ConnectWifi());
                      },
                    ),
                    const SizedBox(height: AppTheme.spacingSmall),

                    // WiFi status
                    _buildStatusIndicator(
                      context,
                      state.wifiStatus.state,
                      'الواي فاي',
                    ),

                    const SizedBox(height: AppTheme.spacingXLarge),

                    // Navigate to camera hint
                    Semantics(
                      label: 'مرر لليسار للذهاب إلى الكاميرا',
                      child: Container(
                        padding: const EdgeInsets.all(AppTheme.spacingMedium),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppTheme.grey,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(
                            AppTheme.buttonBorderRadius,
                          ),
                        ),
                        child: const Text(
                          '← مرر لليسار للكاميرا',
                          style: TextStyle(
                            fontSize: AppTheme.fontSizeSmall,
                            color: AppTheme.grey,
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

  /// بناء مؤشر حالة الاتصال
  Widget _buildStatusIndicator(
    BuildContext context,
    models.ConnectionState connectionState,
    String label,
  ) {
    String statusText;
    Color statusColor;

    switch (connectionState) {
      case models.ConnectionState.disconnected:
        statusText = '$label: ${AppStrings.disconnected}';
        statusColor = AppTheme.grey;
        break;
      case models.ConnectionState.connecting:
        statusText = '$label: ${AppStrings.connecting}';
        statusColor = AppTheme.primaryWhite;
        break;
      case models.ConnectionState.connected:
        statusText = '$label: ${AppStrings.connected}';
        statusColor = AppTheme.accentGreen;
        break;
      case models.ConnectionState.error:
        statusText = '$label: ${AppStrings.connectionFailed}';
        statusColor = AppTheme.accentRed;
        break;
    }

    return Semantics(
      liveRegion: true,
      label: statusText,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacingMedium,
        ),
        child: Text(
          statusText,
          style: TextStyle(
            fontSize: AppTheme.fontSizeSmall,
            color: statusColor,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
