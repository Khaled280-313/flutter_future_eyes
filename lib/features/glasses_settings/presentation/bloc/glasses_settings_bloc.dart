import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/models/connection_status.dart' as models;
import 'glasses_settings_event.dart';
import 'glasses_settings_state.dart';

/// BLoC لإعدادات النظارة — محاكاة الاتصال
/// Glasses settings BLoC with simulated connection
class GlassesSettingsBloc
    extends Bloc<GlassesSettingsEvent, GlassesSettingsState> {
  GlassesSettingsBloc() : super(const GlassesSettingsState()) {
    on<ConnectBluetooth>(_onConnectBluetooth);
    on<ConnectWifi>(_onConnectWifi);
    on<DisconnectAll>(_onDisconnectAll);
  }

  /// محاكاة الاتصال عبر البلوتوث
  Future<void> _onConnectBluetooth(
    ConnectBluetooth event,
    Emitter<GlassesSettingsState> emit,
  ) async {
    // Set connecting state
    emit(state.copyWith(
      bluetoothStatus: state.bluetoothStatus.copyWith(
        state: models.ConnectionState.connecting,
        message: 'جارٍ الاتصال بالبلوتوث...',
      ),
    ));

    // Simulate connection delay
    await Future.delayed(const Duration(seconds: 2));

    // Set connected state
    emit(state.copyWith(
      bluetoothStatus: state.bluetoothStatus.copyWith(
        state: models.ConnectionState.connected,
        message: 'تم الاتصال بالبلوتوث بنجاح',
      ),
    ));
  }

  /// محاكاة الاتصال عبر الواي فاي
  Future<void> _onConnectWifi(
    ConnectWifi event,
    Emitter<GlassesSettingsState> emit,
  ) async {
    // Set connecting state
    emit(state.copyWith(
      wifiStatus: state.wifiStatus.copyWith(
        state: models.ConnectionState.connecting,
        message: 'جارٍ الاتصال بالواي فاي...',
      ),
    ));

    // Simulate connection delay
    await Future.delayed(const Duration(seconds: 2));

    // Set connected state
    emit(state.copyWith(
      wifiStatus: state.wifiStatus.copyWith(
        state: models.ConnectionState.connected,
        message: 'تم الاتصال بالواي فاي بنجاح',
      ),
    ));
  }

  /// قطع جميع الاتصالات
  Future<void> _onDisconnectAll(
    DisconnectAll event,
    Emitter<GlassesSettingsState> emit,
  ) async {
    emit(const GlassesSettingsState());
  }
}
