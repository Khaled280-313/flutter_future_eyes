import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_future_eyes/core/services/haptic_service.dart';
import 'package:flutter_future_eyes/features/camera/domain/services/yolo_custom_service.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/theme/app_theme.dart';




// ╔══════════════════════════════════════════════════════════════════════════════╗
// ║  شاشة كشف الأجسام بالذكاء الاصطناعي — عيون المستقبل                        ║
// ║  Real-Time YOLO Object Detection Screen for Visually Impaired Users        ║
// ║                                                                            ║
// ║  Features:                                                                 ║
// ║  1. Real-time offline YOLOv8 TFLite object detection via device camera     ║
// ║  2. Arabic voice alerts via flutter_tts (100% offline)                     ║
// ║  3. Smart debounce (4s) — prevents repetitive audio alerts                 ║
// ║  4. Priority logic — safety hazards announced FIRST                        ║
// ║  5. Full accessibility: Semantics, haptic feedback, high-contrast UI       ║
// ╚══════════════════════════════════════════════════════════════════════════════╝

/// ─────────────────────────────────────────────────────────────────────────────
/// قاموس ترجمة الكلاسات إلى تنبيهات صوتية عربية
/// Arabic voice alert mapping for each detected object class
/// ─────────────────────────────────────────────────────────────────────────────
const Map<String, String> _arabicAlerts = {
  '1000_rial': 'ألف ريال يمني',
  '100_rial': 'مئة ريال يمني',
  '200_rial': 'مئتان ريال يمني',
  '500_rial': 'خمسمئة ريال يمني',
  'Pole': 'احذر، عمود أمامك',
  'backpack': 'حقيبة ظهر',
  'bicycle': 'دراجة هوائية',
  'bus': 'احذر، حافلة قريبة',
  'car': 'احذر، سيارة قريبة',
  'cat': 'قطة',
  'cell phone': 'هاتف محمول',
  'chair': 'كرسي',
  'cup': 'كوب',
  'dining table': 'طاولة طعام',
  'dog': 'كلب',
  'handbag': 'حقيبة يد',
  'laptop': 'حاسوب محمول',
  'motorcycle': 'احذر، دراجة نارية',
  'person': 'شخص قريب',
  'pothole': 'احذر، حفرة أمامك',
  'potted plant': 'نبتة',
  'remote': 'جهاز تحكم',
  'stair': 'يوجد درج',
  'stairs': 'يوجد درج',
  'toilet': 'مرحاض',
  'truck': 'احذر، شاحنة قريبة',
};

/// ─────────────────────────────────────────────────────────────────────────────
/// مجموعة الأجسام الخطرة — الأولوية القصوى في الإعلان الصوتي
/// Safety-critical objects: these get announced FIRST in priority queue
/// ─────────────────────────────────────────────────────────────────────────────
const Set<String> _safetyHazards = {
  'pothole', // حفرة في الطريق
  'Pole', // عمود
  'stairs', // درج
  'stair', // درج (مفرد)
  'car', // سيارة
  'bus', // حافلة
  'truck', // شاحنة
  'motorcycle', // دراجة نارية
  'bicycle', // دراجة هوائية
};

/// ─────────────────────────────────────────────────────────────────────────────
/// شاشة الكشف الذكي
/// Main YOLO Detection Screen Widget
/// ─────────────────────────────────────────────────────────────────────────────
class YoloDetectionScreen extends StatefulWidget {
  const YoloDetectionScreen({super.key});

  @override
  State<YoloDetectionScreen> createState() => _YoloDetectionScreenState();
}

class _YoloDetectionScreenState extends State<YoloDetectionScreen>
    with WidgetsBindingObserver {
  // ─── Core services ───
  late CustomYoloService _yoloService;
  late FlutterTts _tts;
  final HapticService _haptic = HapticService();

  // ─── Camera ───
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;

  // ─── YOLO Model ───
  bool _isModelLoaded = false;
  bool _isDetecting = false;
  List<Map<String, dynamic>> _detections = [];

  // ─── Debounce Logic ───
  // آلية منع التكرار: كل كلاس يُعلن عنه مرة واحدة فقط كل 4 ثوانٍ
  // Each class is announced once, then silenced for [_debounceDuration]
  // This prevents overwhelming the visually impaired user with repeated alerts
  static const Duration _debounceDuration = Duration(seconds: 4);
  final Map<String, DateTime> _lastAnnouncedTime = {};

  // ─── UI State ───
  String _statusText = 'جارٍ التحميل...';
  bool _isInitializing = true;

  // ─── Frame throttle: process 1 out of every 2 frames ───
  int _frameCounter = 0;
  static const int _frameSkip = 1; // Zero-copy optimization allows processing every frame without GC pressure

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeAll();
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تهيئة جميع الخدمات: TTS + YOLO Model + Camera
  /// Initialize all services in sequence
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> _initializeAll() async {
    try {
      await _initTts();

      // ─── طلب صلاحية الكاميرا (Runtime Permission) ───
      // Android 6.0+ requires explicit runtime permission request.
      // Without this, the camera stream silently fails.
      final cameraStatus = await Permission.camera.request();

      if (!cameraStatus.isGranted) {
        // User denied camera permission — inform them via TTS and UI
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _statusText = 'يجب منح صلاحية الكاميرا للتطبيق';
          });
          await _tts.speak('يرجى منح صلاحية الكاميرا من الإعدادات');
        }
        return;
      }

      await _initModel();
      await _initCamera();

      if (mounted) {
        setState(() {
          _isInitializing = false;
          _statusText = 'الكاميرا جاهزة ✓';
        });
        await _tts.speak('الكاميرا جاهزة، ابدأ بتوجيه الهاتف');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _statusText = 'خطأ: ${e.toString()}';
        });
        await _tts.speak('حدث خطأ في تشغيل الكاميرا');
      }
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تهيئة محرك التحدث الصوتي (عربي، بدون إنترنت)
  /// Initialize TTS engine: Arabic (ar-SA), rate 0.5, max volume
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> _initTts() async {
    _tts = FlutterTts();
    await _tts.setLanguage('ar-SA');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    // Use queue mode: new speech waits for current to finish
    await _tts.awaitSpeakCompletion(false);
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تحميل موديل YOLO من الأصول المحلية
  /// Load YOLOv8 TFLite model from local assets
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> _initModel() async {
    _yoloService = CustomYoloService();
    await _yoloService.initialize();
    _isModelLoaded = true;
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تهيئة الكاميرا الخلفية وبدء بث الإطارات الحية
  /// Initialize back camera and start streaming frames for detection
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> _initCamera() async {
    _cameras = await availableCameras();
    if (_cameras.isEmpty) {
      throw Exception('لا توجد كاميرا متاحة');
    }

    // Use back camera
    final backCamera = _cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => _cameras.first,
    );

    _cameraController = CameraController(
      backCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    await _cameraController!.initialize();
    _isCameraInitialized = true;

    // Start processing camera frames for object detection
    _cameraController!.startImageStream(_onCameraFrame);
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// معالجة كل إطار من الكاميرا — كشف الأجسام في الوقت الفعلي
  /// Process each camera frame through YOLO model for real-time detection
  /// ─────────────────────────────────────────────────────────────────────────
  void _onCameraFrame(CameraImage image) async {
    // Throttle: process only 1 frame out of every _frameSkip frames
    _frameCounter++;
    if (_frameCounter % _frameSkip != 0) return;

    // Skip if already detecting or model not loaded (prevent frame overlap)
    if (_isDetecting || !_isModelLoaded) return;
    _isDetecting = true;

    try {
      final detectedClasses = await _yoloService.detectFromCameraImage(image);

      if (detectedClasses.isNotEmpty && mounted) {
        // Create fake detections so UI and TTS still work
        List<Map<String, dynamic>> results = [];
        for (var c in detectedClasses) {
          results.add({'tag': c});
        }
        
        setState(() {
          _detections = results;
        });
        // Process detections with priority and debounce logic
        _processDetections(results);
      } else if (mounted) {
        setState(() {
          _detections = [];
        });
      }
    } catch (e) {
      // Silently handle frame processing errors to keep stream alive
      debugPrint('Detection error: $e');
    }

    _isDetecting = false;
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// ◆ منطق الأولوية + منع التكرار (Priority + Debounce) ◆
  ///
  /// كيف يعمل:
  /// 1. نستخرج أسماء الكلاسات المكتشفة من الإطار الحالي
  /// 2. نرتبها حسب الأولوية: المخاطر أولاً (سيارة، حفرة، درج، عمود)
  /// 3. لكل كلاس: نتحقق من آخر مرة تم الإعلان عنه
  ///    - إذا لم يمر 4 ثوانٍ → نتجاهله (Debounce)
  ///    - إذا مر 4 ثوانٍ أو لم يُعلن من قبل → نعلن عنه
  /// 4. نعلن عن أول كلاس فقط (الأعلى أولوية) لعدم إرباك المستخدم
  ///
  /// How it works:
  /// 1. Extract detected class names from current frame
  /// 2. Sort by priority: safety hazards FIRST (car, pothole, stairs, pole)
  /// 3. For each class: check last announcement time
  ///    - If < 4 seconds passed → skip (debounced)
  ///    - If >= 4 seconds or never announced → announce it
  /// 4. Only announce the FIRST eligible class (highest priority)
  ///    to avoid overwhelming the user
  /// ─────────────────────────────────────────────────────────────────────────
  void _processDetections(List<Map<String, dynamic>> detections) {
    // Step 1: Extract unique detected class tags from this frame
    final Set<String> detectedTags = {};
    for (final detection in detections) {
      final tag = detection['tag'] as String?;
      if (tag != null && tag.isNotEmpty) {
        detectedTags.add(tag);
      }
    }

    if (detectedTags.isEmpty) return;

    // Step 2: Sort by priority — safety hazards come FIRST
    // ──────────────────────────────────────────────────────
    // هذا يضمن أنه إذا تم كشف "سيارة" و "كوب" في نفس الإطار،
    // يتم الإعلان عن "احذر، سيارة قريبة" أولاً لأنها تمثل خطراً
    final List<String> sortedTags = detectedTags.toList()
      ..sort((a, b) {
        final aIsHazard = _safetyHazards.contains(a);
        final bIsHazard = _safetyHazards.contains(b);
        if (aIsHazard && !bIsHazard) return -1; // a comes first
        if (!aIsHazard && bIsHazard) return 1; // b comes first
        return 0; // same priority
      });

    // Step 3: Find the first class that passes the debounce check
    // ───────────────────────────────────────────────────────────
    final now = DateTime.now();

    for (final tag in sortedTags) {
      final lastTime = _lastAnnouncedTime[tag];

      // Debounce check: has enough time passed since last announcement?
      // إذا تم الإعلان عن هذا الكلاس مؤخراً (أقل من 4 ثوانٍ) → تخطيه
      if (lastTime != null && now.difference(lastTime) < _debounceDuration) {
        continue; // Still in cooldown — skip this class
      }

      // Step 4: Announce this class (it passed priority + debounce checks)
      // ──────────────────────────────────────────────────────────────────
      final arabicAlert = _arabicAlerts[tag];
      if (arabicAlert != null) {
        _lastAnnouncedTime[tag] = now; // Record announcement time

        // Haptic feedback: strong vibration for hazards, light for others
        if (_safetyHazards.contains(tag)) {
          _haptic.heavyTap(); // ⚠️ اهتزاز قوي للمخاطر
        } else {
          _haptic.lightTap(); // اهتزاز خفيف للأجسام العادية
        }

        // Speak the Arabic alert
        _tts.speak(arabicAlert);

        // Update UI status
        if (mounted) {
          setState(() {
            _statusText = arabicAlert;
          });
        }

        // Only announce ONE object per processing cycle
        // (to avoid overlapping speech that confuses the user)
        return;
      }
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// إدارة دورة حياة التطبيق
  /// Handle app lifecycle: pause/resume camera and detection
  /// ─────────────────────────────────────────────────────────────────────────
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _cameraController;

    if (state == AppLifecycleState.inactive) {
      if (ctrl == null) return;
      try {
        if (ctrl.value.isInitialized && ctrl.value.isStreamingImages) {
          ctrl.stopImageStream();
        }
        ctrl.dispose();
      } catch (_) {}
      // ← المهم: null-ify أولاً ثم setState حتى لا يحاول الـ widget
      // بناء CameraPreview بكونترولر مُتلف
      _cameraController = null;
      _isCameraInitialized = false;
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraController == null) {
        _initCamera();
      }
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تنظيف جميع الموارد عند إغلاق الشاشة
  /// Dispose all resources: camera, model, TTS
  /// ─────────────────────────────────────────────────────────────────────────
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    try {
      if (_cameraController?.value.isInitialized == true &&
          _cameraController?.value.isStreamingImages == true) {
        _cameraController?.stopImageStream();
      }
      _cameraController?.dispose();
    } catch (_) {}
    _cameraController = null;
    _yoloService.dispose();
    _tts.stop();
    super.dispose();
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// بناء واجهة الشاشة
  /// Build the detection screen UI
  /// ─────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryBlack,
      body: Semantics(
        label: 'شاشة كشف الأجسام بالذكاء الاصطناعي',
        hint: 'الكاميرا تعمل وتكشف الأجسام تلقائياً بتنبيهات صوتية',
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Layer 1: Camera Preview
            _buildCameraPreview(),

            // Layer 2: Detection Bounding Boxes
            if (_detections.isNotEmpty) _buildDetectionBoxes(),

            // Layer 3: Top gradient with title
            _buildTopOverlay(),

            // Layer 4: Bottom status bar
            _buildBottomOverlay(),
          ],
        ),
      ),
    );
  }

  /// ─── Camera Preview ───
  Widget _buildCameraPreview() {
    if (!_isCameraInitialized || _cameraController == null) {
      return Container(
        color: AppTheme.primaryBlack,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                color: AppTheme.primaryWhite,
                strokeWidth: 4,
              ),
              const SizedBox(height: AppTheme.spacingMedium),
              Text(
                _statusText,
                style: const TextStyle(
                  color: AppTheme.primaryWhite,
                  fontSize: AppTheme.fontSizeMedium,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Fit camera preview to fill screen
    final size = MediaQuery.of(context).size;
    final previewSize = _cameraController!.value.previewSize!;
    // final scale = size.width / previewSize.height;

    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.center,
        child: SizedBox(
          width: size.width,
          height: size.width * previewSize.width / previewSize.height,
          child: CameraPreview(_cameraController!),
        ),
      ),
    );
  }

  /// ─── Detection Bounding Boxes Overlay ───
  Widget _buildDetectionBoxes() {
    if (_cameraController == null ||
        !_cameraController!.value.isInitialized ||
        _detections.isEmpty) {
      return const SizedBox.shrink();
    }

    // Since our custom YOLO service returns class names only (no box coordinates),
    // we show detected labels as floating chips on the camera view.
    return Positioned(
      bottom: 120,
      left: 16,
      right: 16,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: _detections.map((detection) {
          final tag = detection['tag'] as String? ?? '';
          final bool isHazard = _safetyHazards.contains(tag);
          final Color chipColor = isHazard ? AppTheme.accentRed : AppTheme.accentGreen;
          final String arabicLabel = _arabicAlerts[tag] ?? tag;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: chipColor.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24, width: 1),
              boxShadow: [
                BoxShadow(
                  color: chipColor.withValues(alpha: 0.4),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isHazard ? Icons.warning_rounded : Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  arabicLabel,
                  style: const TextStyle(
                    color: AppTheme.primaryWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }


  /// ─── Top Gradient Overlay ───
  Widget _buildTopOverlay() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          bottom: 20,
          left: 16,
          right: 16,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.primaryBlack.withValues(alpha: 0.85),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            // Back button
            Semantics(
              label: 'رجوع',
              button: true,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryWhite.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios,
                    color: AppTheme.primaryWhite,
                    size: 24,
                  ),
                ),
              ),
            ),
            const Spacer(),
            // Title
            Semantics(
              header: true,
              child: const Text(
                'كشف الأجسام',
                style: TextStyle(
                  color: AppTheme.primaryWhite,
                  fontSize: AppTheme.fontSizeLarge,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Spacer(),
            const SizedBox(width: 40), // Balance for back button
          ],
        ),
      ),
    );
  }

  /// ─── Bottom Status Bar Overlay ───
  Widget _buildBottomOverlay() {
    // Determine status icon and color
    IconData statusIcon;
    Color statusColor;

    if (_isInitializing) {
      statusIcon = Icons.hourglass_top;
      statusColor = AppTheme.primaryWhite;
    } else if (_detections.isNotEmpty) {
      // Check if any detection is a hazard
      final hasHazard = _detections.any(
        (d) => _safetyHazards.contains(d['tag'] as String? ?? ''),
      );
      statusIcon = hasHazard ? Icons.warning_rounded : Icons.check_circle;
      statusColor = hasHazard ? AppTheme.accentRed : AppTheme.accentGreen;
    } else {
      statusIcon = Icons.visibility;
      statusColor = AppTheme.accentGreen;
    }

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          top: 20,
          left: 16,
          right: 16,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              AppTheme.primaryBlack.withValues(alpha: 0.92),
              Colors.transparent,
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Status indicator
            Semantics(
              liveRegion: true,
              label: _statusText,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(statusIcon, color: statusColor, size: 32),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      _statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: AppTheme.fontSizeMedium,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Detection count
            if (_detections.isNotEmpty)
              Text(
                'تم كشف ${_detections.length} جسم',
                style: TextStyle(
                  color: AppTheme.primaryWhite.withValues(alpha: 0.7),
                  fontSize: 16,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'يعمل بدون إنترنت • كشف مستمر',
              style: TextStyle(
                color: AppTheme.primaryWhite.withValues(alpha: 0.5),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
