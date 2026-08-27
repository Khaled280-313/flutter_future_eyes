import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:math' hide log;
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../../../../core/services/database_service.dart';

// ╔══════════════════════════════════════════════════════════════════════════════╗
// ║  خدمة التعرف على الوجوه أوفلاين — عيون المستقبل                                ║
// ║  Offline Face Detection & Recognition Service via MobileFaceNet TFLite       ║
// ╚══════════════════════════════════════════════════════════════════════════════╝

class FaceRecognitionService {
  Interpreter? _interpreter;
  bool _isModelLoaded = false;
  
  // قاعدة البيانات المحلية للوجوه المسجلة (الاسم -> مصفوفة الخصائص 192)
  final Map<String, List<double>> _registeredFaces = {};
  
  // ذاكرة مؤقتة لآخر وجه غير معروف تم التقاطه مع التوقيت لتسجيله يدويًا عند الطلب
  List<double>? _latestUnknownFace;
  DateTime? _latestUnknownFaceTime;
  
  // كاشف الوجوه من Google ML Kit
  late FaceDetector _faceDetector;

  // مخزن مؤقت مخصص مسبقاً لإدخال وجه MobileFaceNet (112x112x3) لتجنب الضغط على الذاكرة
  final Float32List _faceInputBuffer = Float32List(112 * 112 * 3);

  bool get isReady => _isModelLoaded;
  List<double>? get latestUnknownFace => _latestUnknownFace;

  FaceRecognitionService() {
    // إعداد كاشف الوجوه بأقصى دقة للقص المناسب
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableLandmarks: false,
        enableClassification: false,
        enableTracking: true,
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تهيئة الخدمة: تحميل موديل MobileFaceNet وقراءة الوجوه المحفوظة من الذاكرة
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> initialize() async {
    try {
      final options = InterpreterOptions()..threads = 4;
      bool delegateLoaded = false;
      
      try {
        if (Platform.isAndroid) {
          options.addDelegate(GpuDelegateV2());
          delegateLoaded = true;
          log('⚡ FaceNet: GpuDelegateV2 loaded successfully');
        } else if (Platform.isIOS) {
          options.addDelegate(GpuDelegate());
          delegateLoaded = true;
          log('⚡ FaceNet: GpuDelegate loaded successfully');
        }
      } catch (gpuErr) {
        log('⚠️ FaceNet: GPU delegate failed to load: $gpuErr. Trying NNAPI...');
      }

      if (!delegateLoaded && Platform.isAndroid) {
        options.useNnApiForAndroid = true;
        log('⚡ FaceNet: useNnApiForAndroid enabled');
      }

      _interpreter = await Interpreter.fromAsset(
        'assets/model/mobilefacenet.tflite',
        options: options,
      );
      _isModelLoaded = true;
      log('✅ Face recognition model loaded successfully!');
      
      await _loadFacesFromStorage();
    } catch (e) {
      log('⚠️ Face recognition model (mobilefacenet.tflite) not found in assets. Face recognition disabled.');
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تحميل الوجوه المخزنة في SQLite
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> _loadFacesFromStorage() async {
    try {
      _registeredFaces.clear();
      final faces = await DatabaseService().loadFaces();
      _registeredFaces.addAll(faces);
      log('✅ Loaded ${_registeredFaces.length} registered faces from SQLite.');
    } catch (e) {
      log('❌ Error loading faces from SQLite: $e');
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// حفظ الوجه الحالي مؤقتاً عند التقاطه وهو غير معروف
  /// ─────────────────────────────────────────────────────────────────────────
  void updateLatestUnknownFace(List<double> embedding) {
    _latestUnknownFace = embedding;
    _latestUnknownFaceTime = DateTime.now();
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// دالة الحفظ اليدوي للوجه غير المعروف باسم صريح (Manual Registration)
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> saveCurrentFace(String personName) async {
    if (_latestUnknownFace == null || _latestUnknownFaceTime == null) {
      throw Exception('لا يوجد وجه غير معروف مؤخراً في الذاكرة المؤقتة');
    }

    // التحقق من صلاحية البيانات المؤقتة (مثلاً ألا يكون قد مر عليها أكثر من 15 ثانية)
    final elapsed = DateTime.now().difference(_latestUnknownFaceTime!);
    if (elapsed.inSeconds > 15) {
      throw Exception('انتهت صلاحية الوجه غير المعروف في الذاكرة المؤقتة. يرجى توجيه الكاميرا مجدداً.');
    }

    // حفظ في قاعدة البيانات المحلية بالذاكرة
    _registeredFaces[personName] = _latestUnknownFace!;

    // حفظ دائم في SQLite
    await DatabaseService().saveFace(personName, _latestUnknownFace!);
    
    log('✅ Successfully registered face for: $personName in SQLite');

    // تصفير الذاكرة المؤقتة بعد الحفظ
    _latestUnknownFace = null;
    _latestUnknownFaceTime = null;
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// حذف بصمة وجه معينة من الذاكرة وقاعدة البيانات
  /// ─────────────────────────────────────────────────────────────────────────
  Future<void> deleteFace(String personName) async {
    _registeredFaces.remove(personName);
    await DatabaseService().deleteFace(personName);
    log('✅ Deleted face for: $personName');
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// تشغيل كاشف وجوه ML Kit على الصورة
  /// ─────────────────────────────────────────────────────────────────────────
  Future<List<Face>> detectFaces(InputImage inputImage) async {
    return await _faceDetector.processImage(inputImage);
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// قص الوجه واستخراج الـ Embeddings باستخدام MobileFaceNet
  /// ─────────────────────────────────────────────────────────────────────────
  List<double> extractEmbedding({
    required Uint8List yB,
    required Uint8List uB,
    required Uint8List vB,
    required int w,
    required int h,
    required int yStride,
    required int uvStride,
    required int uvPixStride,
    required Rect portraitBox,
  }) {
    if (!_isModelLoaded || _interpreter == null) return [];

    try {
      // 1. قص الوجه وتحويل ألوان YUV إلى RGB مباشرة بحجم 112x112 المخصص لموديل MobileFaceNet
      final Float32List faceInput = _cropAndNormalizeFace(
        yB: yB,
        uB: uB,
        vB: vB,
        w: w,
        h: h,
        yStride: yStride,
        uvStride: uvStride,
        uvPixStride: uvPixStride,
        portraitBox: portraitBox,
      );

      // 2. تشكيل المدخلات والمخرجات
      // MobileFaceNet: Input: [1, 112, 112, 3] | Output: [1, 192]
      final input = faceInput.buffer.asFloat32List().reshape([1, 112, 112, 3]);
      final output = List.filled(192, 0.0).reshape([1, 192]);

      // 3. تشغيل الموديل
      _interpreter!.run(input, output);

      final List<double> embedding = List<double>.from(output[0]);

      // 4. معالجة الخصائص بنظام L2 Normalization لضمان استقرار المسافة الإقليدية
      double sum = 0.0;
      for (final val in embedding) {
        sum += val * val;
      }
      final double norm = sqrt(sum);
      for (int i = 0; i < embedding.length; i++) {
        embedding[i] = embedding[i] / (norm == 0.0 ? 1.0 : norm);
      }

      return embedding;
    } catch (e) {
      log('❌ Face Embedding extraction error: $e');
      return [];
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// مقارنة الوجه بالوجوه المسجلة لمعرفته (Euclidean Distance Matcher)
  /// ─────────────────────────────────────────────────────────────────────────
  String? identifyFace(List<double> embedding) {
    if (_registeredFaces.isEmpty) return null;

    String? bestMatch;
    double minDistance = 999.0;
    // عتبة التطابق (كلما قل الرقم زادت دقة وصرامة مطابقة الوجه)
    const double threshold = 0.75; 

    _registeredFaces.forEach((name, regEmbedding) {
      final double distance = _calculateEuclideanDistance(embedding, regEmbedding);
      if (distance < minDistance) {
        minDistance = distance;
        bestMatch = name;
      }
    });

    if (minDistance < threshold) {
      return bestMatch;
    }
    return null;
  }

  /// حساب المسافة الإقليدية بين مصفوفتين
  double _calculateEuclideanDistance(List<double> e1, List<double> e2) {
    double sum = 0.0;
    for (int i = 0; i < e1.length; i++) {
      sum += (e1[i] - e2[i]) * (e1[i] - e2[i]);
    }
    return sqrt(sum);
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// قص وتحويل بكسلات الوجه بشكل فوري وسريع مباشرة إلى مصفوفة الإدخال 112x112
  /// ─────────────────────────────────────────────────────────────────────────
  Float32List _cropAndNormalizeFace({
    required Uint8List yB,
    required Uint8List uB,
    required Uint8List vB,
    required int w,
    required int h,
    required int yStride,
    required int uvStride,
    required int uvPixStride,
    required Rect portraitBox,
  }) {
    // إسقاط إحداثيات البوكس من مساحة الطولية (Portrait) إلى مساحة الكاميرا العرضية (Landscape)
    final double lxMin = portraitBox.top;
    final double lxMax = portraitBox.bottom;
    final double lyMin = h - portraitBox.right;
    final double lyMax = h - portraitBox.left;

    final double boxW = lxMax - lxMin;
    final double boxH = lyMax - lyMin;

    final dest = _faceInputBuffer;
    int idx = 0;

    for (int y = 0; y < 112; y++) {
      final double srcYDouble = lyMin + (y / 112.0) * boxH;
      final int srcY = srcYDouble.clamp(0.0, h - 1.0).toInt();
      final int yRowOffset = srcY * yStride;
      final int pUV = (srcY >> 1) * uvStride;

      for (int x = 0; x < 112; x++) {
        final double srcXDouble = lxMin + (x / 112.0) * boxW;
        final int srcX = srcXDouble.clamp(0.0, w - 1.0).toInt();

        final int yVal = yB[yRowOffset + srcX];
        final int uvOff = pUV + (srcX >> 1) * uvPixStride;
        final int uVal = uB[uvOff];
        final int vVal = vB[uvOff];

        // تحويل ألوان BT.601 YUV إلى RGB السريع بالأعداد الصحيحة
        final int yScaled = yVal * 1024;
        final int rVal = yScaled + _rTable[vVal];
        final int gVal = yScaled - _gUTable[uVal] - _gVTable[vVal];
        final int bVal = yScaled + _bTable[uVal];

        // تسوية البكسلات للمدى [-1.0, 1.0] المطلوب لموديل MobileFaceNet
        dest[idx++] = (rVal < 0 ? -1.0 : rVal > 261120 ? 1.0 : rVal * 0.0000076593137 - 1.0);
        dest[idx++] = (gVal < 0 ? -1.0 : gVal > 261120 ? 1.0 : gVal * 0.0000076593137 - 1.0);
        dest[idx++] = (bVal < 0 ? -1.0 : bVal > 261120 ? 1.0 : bVal * 0.0000076593137 - 1.0);
      }
    }

    return dest;
  }

  // جداول مسبقة للتحويل بالأعداد الصحيحة
  static final Int32List _rTable = Int32List.fromList(List.generate(256, (i) => (1.402 * (i - 128) * 1024).round()));
  static final Int32List _gUTable = Int32List.fromList(List.generate(256, (i) => (0.344136 * (i - 128) * 1024).round()));
  static final Int32List _gVTable = Int32List.fromList(List.generate(256, (i) => (0.714136 * (i - 128) * 1024).round()));
  static final Int32List _bTable = Int32List.fromList(List.generate(256, (i) => (1.772 * (i - 128) * 1024).round()));

  void dispose() {
    _faceDetector.close();
    _interpreter?.close();
  }
}
