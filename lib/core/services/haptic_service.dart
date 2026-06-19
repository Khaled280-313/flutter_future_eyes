import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

/// خدمة الاهتزاز — تأكيد الإجراءات للمكفوفين
/// Haptic feedback service for confirming actions to blind users
class HapticService {
  HapticService._internal();
  static final HapticService _instance = HapticService._internal();
  factory HapticService() => _instance;

  bool _hasVibrator = false;
  bool _isInitialized = false;

  /// تهيئة خدمة الاهتزاز
  Future<void> initialize() async {
    if (_isInitialized) return;
    _hasVibrator = await Vibration.hasVibrator();
    _isInitialized = true;
  }

  /// اهتزاز خفيف — تأكيد لمسة
  /// Light tap confirmation
  Future<void> lightTap() async {
    HapticFeedback.lightImpact();
    if (_hasVibrator) {
      await Vibration.vibrate(duration: 50);
    }
  }

  /// اهتزاز متوسط — تأكيد إجراء
  /// Medium feedback for action confirmation
  Future<void> mediumTap() async {
    HapticFeedback.mediumImpact();
    if (_hasVibrator) {
      await Vibration.vibrate(duration: 100);
    }
  }

  /// اهتزاز قوي — تأكيد عملية مهمة
  /// Heavy feedback for important action confirmation
  Future<void> heavyTap() async {
    HapticFeedback.heavyImpact();
    if (_hasVibrator) {
      await Vibration.vibrate(duration: 200);
    }
  }

  /// نمط اهتزاز للنجاح — نبضتان قصيرتان
  /// Success pattern: two short pulses
  Future<void> successPattern() async {
    if (_hasVibrator) {
      await Vibration.vibrate(pattern: [0, 100, 100, 100], intensities: [0, 255, 0, 255]);
    } else {
      HapticFeedback.heavyImpact();
    }
  }

  /// نمط اهتزاز للخطأ — ثلاث نبضات سريعة
  /// Error pattern: three rapid pulses
  Future<void> errorPattern() async {
    if (_hasVibrator) {
      await Vibration.vibrate(pattern: [0, 80, 60, 80, 60, 80], intensities: [0, 255, 0, 255, 0, 255]);
    } else {
      HapticFeedback.heavyImpact();
    }
  }
}
