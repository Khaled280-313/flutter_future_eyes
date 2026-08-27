import 'dart:async';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_future_eyes/core/services/haptic_service.dart';
import 'package:flutter_future_eyes/features/camera/domain/services/yolo_custom_service.dart';
import 'package:flutter_future_eyes/features/camera/domain/services/face_recognition_service.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/theme/app_theme.dart';

// ╔══════════════════════════════════════════════════════════════════════════════╗
// ║  شاشة كشف الأجسام بالذكاء الاصطناعي والتعرف على الوجوه — عيون المستقبل          ║
// ║  Real-Time YOLO & Face Recognition Screen for Visually Impaired Users      ║
// ╚══════════════════════════════════════════════════════════════════════════════╝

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

const Set<String> _safetyHazards = {
  'pothole',
  'Pole',
  'stairs',
  'stair',
  'car',
  'bus',
  'truck',
  'motorcycle',
  'bicycle',
};

class YoloDetectionScreen extends StatefulWidget {
  const YoloDetectionScreen({super.key});

  @override
  State<YoloDetectionScreen> createState() => _YoloDetectionScreenState();
}

class _YoloDetectionScreenState extends State<YoloDetectionScreen>
    with WidgetsBindingObserver {
  // ─── الخدمات الأساسية ───
  CustomYoloService? _yoloService;
  FaceRecognitionService? _faceRecognitionService;
  final FlutterTts _tts = FlutterTts();
  final HapticService _haptic = HapticService();

  // ─── الكاميرا ───
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;

  // ─── حالة الكشف والموديل ───
  bool _isModelLoaded = false;
  bool _isDetecting = false;
  List<Map<String, dynamic>> _detections = [];

  // ─── منع التكرار (Debounce) وتتبع الكائنات النشطة ───
  static const Duration _debounceDuration = Duration(seconds: 4);
  final Map<String, DateTime> _lastAnnouncedTime = {};
  final Map<String, int> _tagMissingFrames = {};

  // ─── واجهة المستخدم ───
  String _statusText = 'جارٍ التحميل...';
  bool _isInitializing = true;

  // ─── تخطي الإطارات الزمني (Time-based Throttling) ───
  DateTime _lastProcessTime = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _throttleDuration = Duration(milliseconds: 100); // 10 FPS max

  // ─── مخازن مؤقتة مخصصة مسبقاً لمنع استدعاء متحكم الذاكرة (GC) ───
  Uint8List? _yBuffer;
  Uint8List? _uBuffer;
  Uint8List? _vBuffer;
  Uint8List? _nv21Buffer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeAll();
  }

  /// تهيئة الكاميرا والـ TTS ونموذجي YOLO و Face Recognition
  Future<void> _initializeAll() async {
    try {
      await _initTts();

      final cameraStatus = await Permission.camera.request();
      if (!cameraStatus.isGranted) {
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

  Future<void> _initTts() async {
    await _tts.setLanguage('ar-SA');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    await _tts.awaitSpeakCompletion(false);
  }

  Future<void> _initModel() async {
    // تهيئة YOLO
    final yolo = CustomYoloService();
    await yolo.initialize();
    _yoloService = yolo;
    
    // تهيئة التعرف على الوجوه
    final faceRec = FaceRecognitionService();
    await faceRec.initialize();
    _faceRecognitionService = faceRec;

    _isModelLoaded = true;
  }

  Future<void> _initCamera() async {
    _cameras = await availableCameras();
    if (_cameras.isEmpty) {
      throw Exception('لا توجد كاميرا متاحة');
    }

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

    _startCameraStream();
  }

  /// بدء تدفق الكاميرا وتمرير الإطارات للمعالجة
  void _startCameraStream() {
    if (_cameraController != null && _cameraController!.value.isInitialized) {
      _cameraController!.startImageStream(_onCameraFrame);
    }
  }

  /// معالجة كل إطار كاميرا: YOLO أولاً ثم Face Detection + Recognition إذا تم كشف "شخص"
  void _onCameraFrame(CameraImage image) {
    if (_isDetecting || !_isModelLoaded || _yoloService == null || _faceRecognitionService == null) return;

    final now = DateTime.now();
    if (now.difference(_lastProcessTime) < _throttleDuration) return;

    _isDetecting = true;
    _lastProcessTime = now;

    final int width = image.width;
    final int height = image.height;
    final int planesCount = image.planes.length;
    
    // تهيئة المخازن عند أول إطار أو عند تغير الأبعاد
    final int yLen = image.planes[0].bytes.length;
    final int uLen = planesCount > 1 ? image.planes[1].bytes.length : 0;
    final int vLen = planesCount > 2 ? image.planes[2].bytes.length : 0;

    if (_yBuffer == null || _yBuffer!.length != yLen) {
      _yBuffer = Uint8List(yLen);
      _uBuffer = Uint8List(uLen);
      _vBuffer = Uint8List(vLen);
      _nv21Buffer = Uint8List(width * height * 3 ~/ 2);
    }

    // نسخ البيانات بشكل متزامن وسريع جداً بدون أي حجز ذاكرة جديد
    _yBuffer!.setRange(0, yLen, image.planes[0].bytes);
    if (planesCount > 1) {
      _uBuffer!.setRange(0, uLen, image.planes[1].bytes);
    }
    if (planesCount > 2) {
      _vBuffer!.setRange(0, vLen, image.planes[2].bytes);
    }

    final int sensorOrientation = _cameraController!.description.sensorOrientation;
    final int rawFormat = image.format.raw;

    final int yStride = image.planes[0].bytesPerRow;
    final int uStride = planesCount > 1 ? image.planes[1].bytesPerRow : 0;
    final int vStride = planesCount > 2 ? image.planes[2].bytesPerRow : 0;
    final int uPixStride = planesCount > 1 ? (image.planes[1].bytesPerPixel ?? 1) : 1;
    final int vPixStride = planesCount > 2 ? (image.planes[2].bytesPerPixel ?? 1) : 1;

    // تمرير المخازن المخصصة مسبقاً
    _runAsyncInference(
      yBuffer: _yBuffer!,
      uBuffer: _uBuffer!,
      vBuffer: _vBuffer!,
      nv21Buffer: _nv21Buffer!,
      width: width,
      height: height,
      planesCount: planesCount,
      sensorOrientation: sensorOrientation,
      rawFormat: rawFormat,
      yStride: yStride,
      uStride: uStride,
      vStride: vStride,
      uPixStride: uPixStride,
      vPixStride: vPixStride,
    );
  }

  /// معالجة إطار الكاميرا بشكل غير متزامن تماماً على النسخ المخزنة في الذاكرة
  Future<void> _runAsyncInference({
    required Uint8List yBuffer,
    required Uint8List uBuffer,
    required Uint8List vBuffer,
    required Uint8List nv21Buffer,
    required int width,
    required int height,
    required int planesCount,
    required int sensorOrientation,
    required int rawFormat,
    required int yStride,
    required int uStride,
    required int vStride,
    required int uPixStride,
    required int vPixStride,
  }) async {
    try {
      // 1. تشغيل كشف الأجسام YOLO على البايتات المنسوخة
      final detectedResults = await _yoloService!.detectFromYuvPlanes(
        yB: yBuffer,
        uB: uBuffer,
        vB: vBuffer,
        w: width,
        h: height,
        yStride: yStride,
        uvStride: uStride,
        uvPixStride: uPixStride,
      );
      final List<Map<String, dynamic>> results = List.from(detectedResults);

      // 2. التحقق من وجود "person" لتفعيل كشف الوجوه
      final hasPerson = results.any((d) => d['tag'] == 'person');

      if (hasPerson && _faceRecognitionService!.isReady) {
        final inputImage = _inputImageFromYuvPlanes(
          yBytes: yBuffer,
          uBytes: uBuffer,
          vBytes: vBuffer,
          nv21: nv21Buffer,
          width: width,
          height: height,
          yStride: yStride,
          uStride: uStride,
          vStride: vStride,
          uPixStride: uPixStride,
          vPixStride: vPixStride,
          sensorOrientation: sensorOrientation,
          rawFormat: rawFormat,
          planesCount: planesCount,
        );

        if (inputImage != null) {
          final List<Face> faces = await _faceRecognitionService!.detectFaces(inputImage);
          
          for (final face in faces) {
            // استخراج وتطبيع ملامح الوجه من البايتات المنسوخة
            final List<double> embedding = _faceRecognitionService!.extractEmbedding(
              yB: yBuffer,
              uB: uBuffer,
              vB: vBuffer,
              w: width,
              h: height,
              yStride: yStride,
              uvStride: uStride,
              uvPixStride: uPixStride,
              portraitBox: face.boundingBox,
            );
            
            if (embedding.isNotEmpty) {
              final String? name = _faceRecognitionService!.identifyFace(embedding);
              
              // أبعاد شاشة المعاينة الطولية
              final double screenW = height.toDouble();
              final double screenH = width.toDouble();

              if (name != null) {
                // وجه معروف ومطابق
                results.add({
                  'tag': 'face_$name',
                  'confidence': 1.0,
                  'x1': face.boundingBox.left / screenW,
                  'y1': face.boundingBox.top / screenH,
                  'x2': face.boundingBox.right / screenW,
                  'y2': face.boundingBox.bottom / screenH,
                  'isFace': true,
                  'name': name,
                });
              } else {
                // وجه غريب غير معروف -> حفظ في الذاكرة المؤقتة
                _faceRecognitionService!.updateLatestUnknownFace(embedding);
                
                results.add({
                  'tag': 'face_unknown',
                  'confidence': 1.0,
                  'x1': face.boundingBox.left / screenW,
                  'y1': face.boundingBox.top / screenH,
                  'x2': face.boundingBox.right / screenW,
                  'y2': face.boundingBox.bottom / screenH,
                  'isFace': true,
                  'name': 'شخص غريب',
                });
              }
            }
          }
        }
      }

      if (mounted) {
        setState(() {
          _detections = results;
        });
        _processDetections(results);
      }
    } catch (e) {
      debugPrint('Detection/Face Error: $e');
    }

    _isDetecting = false;
  }

  /// تحويل بايتات YUV المنسوخة إلى InputImage الخاص بـ ML Kit
  InputImage? _inputImageFromYuvPlanes({
    required Uint8List yBytes,
    required Uint8List uBytes,
    required Uint8List vBytes,
    required Uint8List nv21,
    required int width,
    required int height,
    required int yStride,
    required int uStride,
    required int vStride,
    required int uPixStride,
    required int vPixStride,
    required int sensorOrientation,
    required int rawFormat,
    required int planesCount,
  }) {
    final imageRotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    if (imageRotation == null) return null;

    if (planesCount == 3) {
      // Android: Convert YUV_420_888 to NV21 format required by ML Kit fromBytes
      final int ySize = width * height;
      
      int nvIdx = 0;
      if (yStride == width) {
        nv21.setRange(0, ySize, yBytes);
        nvIdx = ySize;
      } else {
        for (int y = 0; y < height; y++) {
          nv21.setRange(nvIdx, nvIdx + width, yBytes, y * yStride);
          nvIdx += width;
        }
      }
      
      final int uvWidth = width ~/ 2;
      final int uvHeight = height ~/ 2;
      
      for (int y = 0; y < uvHeight; y++) {
        final int uRowOffset = y * uStride;
        final int vRowOffset = y * vStride;
        
        for (int x = 0; x < uvWidth; x++) {
          nv21[nvIdx++] = vBytes[vRowOffset + x * vPixStride];
          nv21[nvIdx++] = uBytes[uRowOffset + x * uPixStride];
        }
      }
      
      return InputImage.fromBytes(
        bytes: nv21,
        metadata: InputImageMetadata(
          size: Size(width.toDouble(), height.toDouble()),
          rotation: imageRotation,
          format: InputImageFormat.nv21,
          bytesPerRow: width,
        ),
      );
    } else {
      // iOS: BGRA8888 format
      final inputImageFormat = InputImageFormatValue.fromRawValue(rawFormat);
      if (inputImageFormat == null) return null;
      
      return InputImage.fromBytes(
        bytes: yBytes,
        metadata: InputImageMetadata(
          size: Size(width.toDouble(), height.toDouble()),
          rotation: imageRotation,
          format: inputImageFormat,
          bytesPerRow: yStride,
        ),
      );
    }
  }

  /// معالجة التنبيهات الصوتية بالأولويات: المخاطر أولاً ثم الوجوه ثم بقية الأجسام
  void _processDetections(List<Map<String, dynamic>> detections) {
    final Set<String> detectedTags = {};
    for (final d in detections) {
      final tag = d['tag'] as String?;
      if (tag != null && tag.isNotEmpty) {
        detectedTags.add(tag);
      }
    }

    if (detectedTags.isEmpty) return;

    // ترتيب التنبيهات حسب الأولوية: مخاطر -> وجوه -> أجسام
    final List<String> sortedTags = detectedTags.toList()
      ..sort((a, b) {
        final aIsHazard = _safetyHazards.contains(a);
        final bIsHazard = _safetyHazards.contains(b);
        final aIsFace = a.startsWith('face_');
        final bIsFace = b.startsWith('face_');

        if (aIsHazard && !bIsHazard) return -1;
        if (!aIsHazard && bIsHazard) return 1;
        if (aIsFace && !bIsFace) return -1;
        if (!aIsFace && bIsFace) return 1;
        return 0;
      });

    final now = DateTime.now();

    // تحديث تتبع الكائنات النشطة (Active Object Tracking)
    // أي كائن كان معلناً عنه ولم يعد موجوداً في الإطار لـ 5 إطارات متتالية يتم تصفير موعد إعلانه
    final Set<String> allTrackedTags = Set.from(_lastAnnouncedTime.keys);
    for (final tag in allTrackedTags) {
      if (detectedTags.contains(tag)) {
        _tagMissingFrames[tag] = 0;
      } else {
        final missingCount = (_tagMissingFrames[tag] ?? 0) + 1;
        _tagMissingFrames[tag] = missingCount;
        if (missingCount >= 5) {
          _lastAnnouncedTime.remove(tag);
          _tagMissingFrames.remove(tag);
        }
      }
    }

    for (final tag in sortedTags) {
      final lastTime = _lastAnnouncedTime[tag];
      if (lastTime != null && now.difference(lastTime) < _debounceDuration) {
        continue; // تحت فترة الانتظار (Debounce)
      }

      String? announcementText;
      if (tag.startsWith('face_')) {
        if (tag == 'face_unknown') {
          announcementText = 'شخص غريب أمامك';
        } else {
          final name = tag.substring(5);
          announcementText = 'أمامك $name';
        }
      } else {
        announcementText = _arabicAlerts[tag];
      }

      if (announcementText != null) {
        _lastAnnouncedTime[tag] = now;
        _tagMissingFrames[tag] = 0; // تم إعلانه الآن وهو مرئي

        if (_safetyHazards.contains(tag)) {
          _haptic.heavyTap(); // اهتزاز قوي للمخاطر
        } else {
          _haptic.lightTap(); // اهتزاز خفيف للأشياء العادية
        }

        _tts.speak(announcementText);

        if (mounted) {
          setState(() {
            _statusText = announcementText!;
          });
        }
        return; // الإعلان عن كائن واحد رئيسي في الدورة لتجنب التداخل الصوتي
      }
    }
  }

  /// حوار تسجيل الاسم وتخزين الوجه عند الطلب
  void _showRegisterFaceDialog() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.primaryBlack,
          title: const Text(
            'تسجيل وجه جديد',
            style: TextStyle(color: AppTheme.primaryWhite, fontWeight: FontWeight.bold),
            textAlign: TextAlign.right,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'سيتم حفظ ملامح الشخص الحالي وربطها بالاسم المدخل أدناه لتنبيهك به في المرات القادمة.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
                textAlign: TextAlign.right,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: textController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'اسم الشخص',
                  labelStyle: TextStyle(color: AppTheme.accentGreen),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.white30),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppTheme.accentGreen),
                  ),
                ),
                textAlign: TextAlign.right,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentGreen,
              ),
              onPressed: () async {
                final name = textController.text.trim();
                if (name.isNotEmpty) {
                  Navigator.pop(context);
                  try {
                    await _faceRecognitionService?.saveCurrentFace(name);
                    _haptic.heavyTap();
                    final successMsg = 'تم حفظ وجه $name بنجاح';
                    await _tts.speak(successMsg);
                    setState(() {
                      _statusText = successMsg;
                    });
                  } catch (e) {
                    await _tts.speak('فشل الحفظ: انتهت صلاحية الصورة المؤقتة');
                  }
                }
              },
              child: const Text('حفظ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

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
      _cameraController = null;
      _isCameraInitialized = false;
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraController == null) {
        _initCamera();
      }
    }
  }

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
    _yoloService?.dispose();
    _faceRecognitionService?.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryBlack,
      body: Semantics(
        label: 'شاشة كشف الأجسام بالذكاء الاصطناعي والتعرف على الوجوه',
        hint: 'تكتشف الكاميرا الوجوه والأجسام المحيطة وتقوم بنطقها بصوت عالي',
        child: Stack(
          fit: StackFit.expand,
          children: [
            // الكاميرا
            _buildCameraPreview(),

            // مربعات الكشف التراكبية
            if (_detections.isNotEmpty) _buildDetectionBoxes(),

            // التراكب العلوي
            _buildTopOverlay(),

            // التراكب السفلي
            _buildBottomOverlay(),

            // زر تسجيل الوجه عند رصد شخص غريب
            if (_faceRecognitionService != null && _faceRecognitionService!.latestUnknownFace != null)
              Positioned(
                bottom: 140,
                left: 0,
                right: 0,
                child: Center(
                  child: FloatingActionButton.extended(
                    onPressed: _showRegisterFaceDialog,
                    backgroundColor: AppTheme.accentGreen,
                    icon: const Icon(Icons.person_add_rounded, color: Colors.white),
                    label: const Text(
                      'سجل هذا الشخص',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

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

    final size = MediaQuery.of(context).size;
    final previewSize = _cameraController!.value.previewSize!;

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

  /// رسم مربعات الاكتشاف على الشاشة
  Widget _buildDetectionBoxes() {
    if (_cameraController == null ||
        !_cameraController!.value.isInitialized ||
        _detections.isEmpty) {
      return const SizedBox.shrink();
    }

    final size = MediaQuery.of(context).size;
    final previewSize = _cameraController!.value.previewSize!;
    final previewWidth = size.width;
    final previewHeight = size.width * previewSize.width / previewSize.height;
    final topOffset = (size.height - previewHeight) / 2;

    return Positioned.fill(
      child: Stack(
        children: _detections.map((detection) {
          final tag = detection['tag'] as String? ?? '';
          final bool isFace = detection['isFace'] as bool? ?? false;
          final bool isHazard = _safetyHazards.contains(tag);
          
          final Color boxColor = isFace
              ? (tag == 'face_unknown' ? AppTheme.accentYellow : AppTheme.accentGreen)
              : (isHazard ? AppTheme.accentRed : AppTheme.accentGreen);

          String arabicLabel;
          if (isFace) {
            arabicLabel = detection['name'] as String? ?? 'شخص غريب';
          } else {
            arabicLabel = _arabicAlerts[tag] ?? tag;
          }

          final double x1 = detection['x1'] as double? ?? 0.0;
          final double y1 = detection['y1'] as double? ?? 0.0;
          final double x2 = detection['x2'] as double? ?? 0.0;
          final double y2 = detection['y2'] as double? ?? 0.0;
          final double conf = detection['confidence'] as double? ?? 0.0;

          // تحويل الإحداثيات: YOLO عريض (يحتاج تدوير 90 درجة)، والوجه طولي جاهز
          double px1, py1, px2, py2;
          if (isFace) {
            px1 = x1;
            py1 = y1;
            px2 = x2;
            py2 = y2;
          } else {
            px1 = 1.0 - y2;
            py1 = x1;
            px2 = 1.0 - y1;
            py2 = x2;
          }

          final double left = px1 * previewWidth;
          final double top = topOffset + py1 * previewHeight;
          final double width = (px2 - px1) * previewWidth;
          final double height = (py2 - py1) * previewHeight;

          return Positioned(
            left: left.clamp(0.0, size.width),
            top: top.clamp(0.0, size.height),
            width: width.clamp(10.0, size.width),
            height: height.clamp(10.0, size.height),
            child: Container(
              decoration:BoxDecoration( 
                border: Border.all(
                color: boxColor,
                width: 3,
              )),
              
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: -24,
                    left: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      color: boxColor,
                      child: Text(
                        '$arabicLabel ${(conf * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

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
            const SizedBox(width: 16),
            Expanded(
              child: Semantics(
                header: true,
                child: const Text(
                  'كشف الأجسام والوجوه',
                  style: TextStyle(
                    color: AppTheme.primaryWhite,
                    fontSize: AppTheme.fontSizeLarge,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomOverlay() {
    IconData statusIcon;
    Color statusColor;

    if (_isInitializing) {
      statusIcon = Icons.hourglass_top;
      statusColor = AppTheme.primaryWhite;
    } else if (_detections.isNotEmpty) {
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
            if (_detections.isNotEmpty)
              Text(
                'تم كشف ${_detections.length} كائن',
                style: TextStyle(
                  color: AppTheme.primaryWhite.withValues(alpha: 0.7),
                  fontSize: 16,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'يعمل بدون إنترنت • كشف مستمر وتعرف على الوجوه',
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
