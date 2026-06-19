import 'package:equatable/equatable.dart';

/// أحداث شاشة إعدادات النظارة
/// Glasses settings screen events
abstract class GlassesSettingsEvent extends Equatable {
  const GlassesSettingsEvent();

  @override
  List<Object?> get props => [];
}

/// الاتصال عبر البلوتوث
class ConnectBluetooth extends GlassesSettingsEvent {}

/// الاتصال عبر الواي فاي
class ConnectWifi extends GlassesSettingsEvent {}

/// قطع الاتصال
class DisconnectAll extends GlassesSettingsEvent {}
