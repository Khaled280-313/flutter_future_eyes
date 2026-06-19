import 'package:flutter_tts/flutter_tts.dart';

/// خدمة التحدث الصوتي — تدعم العربية والإنجليزية
/// Text-to-Speech service with Arabic primary and English fallback
class TtsService {
  TtsService._internal();
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;

  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;
  bool _isSpeaking = false;

  /// تهيئة خدمة TTS
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Set Arabic as default language
    await _flutterTts.setLanguage('ar');
    // Slow speech rate for clarity
    await _flutterTts.setSpeechRate(0.4);
    // Higher pitch for better audibility
    await _flutterTts.setPitch(1.0);
    // Maximum volume
    await _flutterTts.setVolume(1.0);

    // Completion handler
    _flutterTts.setCompletionHandler(() {
      _isSpeaking = false;
    });

    _flutterTts.setErrorHandler((msg) {
      _isSpeaking = false;
    });

    _isInitialized = true;
  }

  /// نطق النص — يكتشف اللغة تلقائياً
  /// Speaks the given text, auto-detecting Arabic vs English
  Future<void> speak(String text) async {
    if (text.isEmpty) return;

    // Stop any ongoing speech first
    if (_isSpeaking) {
      await stop();
    }

    // Auto-detect language
    final bool isArabic = _containsArabic(text);
    await _flutterTts.setLanguage(isArabic ? 'ar' : 'en-US');

    _isSpeaking = true;
    await _flutterTts.speak(text);
  }

  /// إيقاف التحدث
  Future<void> stop() async {
    _isSpeaking = false;
    await _flutterTts.stop();
  }

  /// التحقق مما إذا كان النص يحتوي على أحرف عربية
  bool _containsArabic(String text) {
    // Arabic Unicode range: \u0600-\u06FF
    return RegExp(r'[\u0600-\u06FF]').hasMatch(text);
  }

  /// هل التحدث جارٍ حالياً؟
  bool get isSpeaking => _isSpeaking;

  /// تنظيف الموارد
  Future<void> dispose() async {
    await _flutterTts.stop();
    _isInitialized = false;
  }
}
