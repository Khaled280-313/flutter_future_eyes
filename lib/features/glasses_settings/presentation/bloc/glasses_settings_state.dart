import 'package:equatable/equatable.dart';
import '../../domain/models/connection_status.dart' as models;

/// حالات شاشة إعدادات النظارة
/// Glasses settings screen states
class GlassesSettingsState extends Equatable {
  final models.ConnectionStatus bluetoothStatus;
  final models.ConnectionStatus wifiStatus;

  const GlassesSettingsState({
    this.bluetoothStatus = const models.ConnectionStatus(
      type: models.ConnectionType.bluetooth,
    ),
    this.wifiStatus = const models.ConnectionStatus(
      type: models.ConnectionType.wifi,
    ),
  });

  GlassesSettingsState copyWith({
    models.ConnectionStatus? bluetoothStatus,
    models.ConnectionStatus? wifiStatus,
  }) {
    return GlassesSettingsState(
      bluetoothStatus: bluetoothStatus ?? this.bluetoothStatus,
      wifiStatus: wifiStatus ?? this.wifiStatus,
    );
  }

  @override
  List<Object?> get props => [bluetoothStatus, wifiStatus];
}
