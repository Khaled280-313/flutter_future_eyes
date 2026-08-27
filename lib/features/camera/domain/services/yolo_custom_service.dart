import 'dart:developer';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class _InitReq {
  final Uint8List modelBytes;
  final List<int> outShape;
  final SendPort reply;
  const _InitReq(this.modelBytes, this.outShape, this.reply);
}

class _InfReq {
  final Uint8List yB, uB, vB;
  final int w, h, yStride, uvStride, uvPixStride;
  final SendPort reply;
  const _InfReq({
    required this.yB, required this.uB, required this.vB,
    required this.w, required this.h, required this.yStride,
    required this.uvStride, required this.uvPixStride, required this.reply,
  });
}

class CustomYoloService {
  Isolate? _isolate;
  SendPort? _workerPort;
  bool _isReady = false;

  // Pre-allocated buffers to reuse across frames (eliminates GC pressure on main thread)
  Uint8List? _yBuffer;
  Uint8List? _uBuffer;
  Uint8List? _vBuffer;

  static const List<String> labels = [
    '1000_rial','100_rial','200_rial','500_rial','Pole','backpack',
    'bicycle','bus','car','cat','cell phone','chair','cup',
    'dining table','dog','handbag','laptop','motorcycle','person',
    'pothole','potted plant','remote','stair','stairs','toilet','truck'
  ];

  Future<void> initialize() async {
    if (_isReady) return;
    try {
      final data = await rootBundle.load('assets/model/model.tflite');
      final bytes = data.buffer.asUint8List();
      final tmp = Interpreter.fromBuffer(bytes);
      final outShape = tmp.getOutputTensor(0).shape;
      log('✅ Model | out=$outShape');
      tmp.close();

      final rp = ReceivePort();
      _isolate = await Isolate.spawn(_worker, rp.sendPort);
      _workerPort = await rp.first as SendPort;

      final initRp = ReceivePort();
      _workerPort!.send(_InitReq(bytes, outShape, initRp.sendPort));
      final res = await initRp.first as String;
      _isReady = res == 'ok';
      log(_isReady ? '✅ Worker ready!' : '❌ Worker: $res');
    } catch (e) {
      log('❌ Init error: $e');
    }
  }

  Future<List<Map<String, dynamic>>> detectFromYuvPlanes({
    required Uint8List yB,
    required Uint8List uB,
    required Uint8List vB,
    required int w,
    required int h,
    required int yStride,
    required int uvStride,
    required int uvPixStride,
  }) async {
    if (!_isReady || _workerPort == null) return [];

    final rp = ReceivePort();
    _workerPort!.send(_InfReq(
      yB: yB,
      uB: uB,
      vB: vB,
      w: w,
      h: h,
      yStride: yStride,
      uvStride: uvStride,
      uvPixStride: uvPixStride,
      reply: rp.sendPort,
    ));
    final r = await rp.first;
    return r is List<Map<String, dynamic>> ? r : [];
  }

  Future<List<Map<String, dynamic>>> detectFromCameraImage(CameraImage image) async {
    final yPlane = image.planes[0].bytes;
    final uPlane = image.planes[1].bytes;
    final vPlane = image.planes[2].bytes;

    final yBytes = Uint8List(yPlane.length);
    final uBytes = Uint8List(uPlane.length);
    final vBytes = Uint8List(vPlane.length);

    yBytes.setRange(0, yPlane.length, yPlane);
    uBytes.setRange(0, uPlane.length, uPlane);
    vBytes.setRange(0, vPlane.length, vPlane);

    return detectFromYuvPlanes(
      yB: yBytes,
      uB: uBytes,
      vB: vBytes,
      w: image.width,
      h: image.height,
      yStride: image.planes[0].bytesPerRow,
      uvStride: image.planes[1].bytesPerRow,
      uvPixStride: image.planes[1].bytesPerPixel ?? 1,
    );
  }

  void dispose() {
    _isolate?.kill(priority: Isolate.immediate);
    _isReady = false;
    _yBuffer = null;
    _uBuffer = null;
    _vBuffer = null;
  }
}

// ─── Precompute coordinate maps cache to avoid per-frame calculations ───
class _PrecomputeCache {
  final int w, h, yStride, uvStride, uvPixStride;
  final Int32List srcXMap;
  final Int32List uvXOffsetMap;
  final Int32List yRowOffsetMap;
  final Int32List pUVMap;

  _PrecomputeCache({
    required this.w,
    required this.h,
    required this.yStride,
    required this.uvStride,
    required this.uvPixStride,
    required this.srcXMap,
    required this.uvXOffsetMap,
    required this.yRowOffsetMap,
    required this.pUVMap,
  });
}

_PrecomputeCache? _cache;

// ─── Worker Isolate ───
// Precomputed integer tables for YUV to RGB conversion (BT.601) scaled by 1024 to use fast integer arithmetic
final Int32List _rTable = Int32List.fromList(List.generate(256, (i) => (1.402 * (i - 128) * 1024).round()));
final Int32List _gUTable = Int32List.fromList(List.generate(256, (i) => (0.344136 * (i - 128) * 1024).round()));
final Int32List _gVTable = Int32List.fromList(List.generate(256, (i) => (0.714136 * (i - 128) * 1024).round()));
final Int32List _bTable = Int32List.fromList(List.generate(256, (i) => (1.772 * (i - 128) * 1024).round()));

void _worker(SendPort main) async {
  final rp = ReceivePort();
  main.send(rp.sendPort);
  Interpreter? interp;
  List<int>? outShape;

  await for (final msg in rp) {
    if (msg is _InitReq) {
      try {
        final options = InterpreterOptions()..threads = 4;
        bool delegateLoaded = false;
        
        try {
          if (Platform.isAndroid) {
            options.addDelegate(GpuDelegateV2());
            delegateLoaded = true;
            log('⚡ YOLO: GpuDelegateV2 loaded successfully');
          } else if (Platform.isIOS) {
            options.addDelegate(GpuDelegate());
            delegateLoaded = true;
            log('⚡ YOLO: GpuDelegate loaded successfully');
          }
        } catch (gpuErr) {
          log('⚠️ YOLO: GPU delegate failed to load: $gpuErr. Trying NNAPI...');
        }

        if (!delegateLoaded && Platform.isAndroid) {
          options.useNnApiForAndroid = true;
          log('⚡ YOLO: useNnApiForAndroid enabled');
        }

        interp = Interpreter.fromBuffer(msg.modelBytes, options: options);
        outShape = msg.outShape;
        msg.reply.send('ok');
      } catch (e) {
        msg.reply.send('error: $e');
      }
    } else if (msg is _InfReq) {
      if (interp == null || outShape == null) {
        msg.reply.send(<String>[]);
        continue;
      }
      try {
        // Direct zero-copy tensor input access
        final inputTensor = interp.getInputTensor(0);
        final inputBytes = inputTensor.data;
        final Float32List inputData = Float32List.view(
            inputBytes.buffer, inputBytes.offsetInBytes, 640 * 640 * 3);

        final int w = msg.w;
        final int h = msg.h;
        final yB = msg.yB;
        final uB = msg.uB;
        final vB = msg.vB;
        final yStride = msg.yStride;
        final uvStride = msg.uvStride;
        final uvPixStride = msg.uvPixStride;

        // Build/update precompute cache if resolution or strides change
        if (_cache == null ||
            _cache!.w != w ||
            _cache!.h != h ||
            _cache!.yStride != yStride ||
            _cache!.uvStride != uvStride ||
            _cache!.uvPixStride != uvPixStride) {
          
          final Int32List srcXMap = Int32List(640);
          final Int32List uvXOffsetMap = Int32List(640);
          for (int x = 0; x < 640; x++) {
            // Full stretch mapping (no crop) to preserve 100% field of view and match model training
            final int srcX = (x * w) ~/ 640;
            srcXMap[x] = srcX;
            uvXOffsetMap[x] = (srcX >> 1) * uvPixStride;
          }

          final Int32List yRowOffsetMap = Int32List(640);
          final Int32List pUVMap = Int32List(640);
          for (int y = 0; y < 640; y++) {
            final int srcY = (y * h) ~/ 640;
            yRowOffsetMap[y] = srcY * yStride;
            pUVMap[y] = (srcY >> 1) * uvStride;
          }

          _cache = _PrecomputeCache(
            w: w,
            h: h,
            yStride: yStride,
            uvStride: uvStride,
            uvPixStride: uvPixStride,
            srcXMap: srcXMap,
            uvXOffsetMap: uvXOffsetMap,
            yRowOffsetMap: yRowOffsetMap,
            pUVMap: pUVMap,
          );
        }

        final inputShape = inputTensor.shape;
        final bool isChannelsFirst = inputShape.length == 4 && inputShape[1] == 3;

        final srcXMap = _cache!.srcXMap;
        final uvXOffsetMap = _cache!.uvXOffsetMap;
        final yRowOffsetMap = _cache!.yRowOffsetMap;
        final pUVMap = _cache!.pUVMap;

        if (isChannelsFirst) {
          const int channelSize = 640 * 640;
          int rIdx = 0;
          int gIdx = channelSize;
          int bIdx = channelSize * 2;

          for (int y = 0; y < 640; y++) {
            final int yRowOffset = yRowOffsetMap[y];
            final int pUV = pUVMap[y];

            for (int x = 0; x < 640; x++) {
              final int srcX = srcXMap[x];
              final int yVal = yB[yRowOffset + srcX];
              final int uvOff = pUV + uvXOffsetMap[x];
              final int uVal = uB[uvOff];
              final int vVal = vB[uvOff];

              final int yScaled = yVal * 1024;
              final int rVal = yScaled + _rTable[vVal];
              final int gVal = yScaled - _gUTable[uVal] - _gVTable[vVal];
              final int bVal = yScaled + _bTable[uVal];

              inputData[rIdx++] = (rVal < 0 ? 0.0 : rVal > 261120 ? 1.0 : rVal * 0.0000038296568);
              inputData[gIdx++] = (gVal < 0 ? 0.0 : gVal > 261120 ? 1.0 : gVal * 0.0000038296568);
              inputData[bIdx++] = (bVal < 0 ? 0.0 : bVal > 261120 ? 1.0 : bVal * 0.0000038296568);
            }
          }
        } else {
          int idx = 0;
          for (int y = 0; y < 640; y++) {
            final int yRowOffset = yRowOffsetMap[y];
            final int pUV = pUVMap[y];

            for (int x = 0; x < 640; x++) {
              final int srcX = srcXMap[x];
              final int yVal = yB[yRowOffset + srcX];
              final int uvOff = pUV + uvXOffsetMap[x];
              final int uVal = uB[uvOff];
              final int vVal = vB[uvOff];

              final int yScaled = yVal * 1024;
              final int rVal = yScaled + _rTable[vVal];
              final int gVal = yScaled - _gUTable[uVal] - _gVTable[vVal];
              final int bVal = yScaled + _bTable[uVal];

              inputData[idx++] = (rVal < 0 ? 0.0 : rVal > 261120 ? 1.0 : rVal * 0.0000038296568);
              inputData[idx++] = (gVal < 0 ? 0.0 : gVal > 261120 ? 1.0 : gVal * 0.0000038296568);
              inputData[idx++] = (bVal < 0 ? 0.0 : bVal > 261120 ? 1.0 : bVal * 0.0000038296568);
            }
          }
        }

        // Run inference
        interp.invoke();

        // Direct zero-copy output access
        final outputTensor = interp.getOutputTensor(0);
        final outputBytes = outputTensor.data;
        final int nAnchors = outShape[2];
        final Float32List outputValues = Float32List.view(
            outputBytes.buffer, outputBytes.offsetInBytes, 30 * nAnchors);

        // Parse
        msg.reply.send(_parse(outputValues, nAnchors));
      } catch (e) {
        log('❌ Inference error: $e');
        msg.reply.send(<Map<String, dynamic>>[]);
      }
    }
  }
}

class _Dect {
  final int classId;
  final double score;
  final double x1, y1, x2, y2;
  _Dect(this.classId, this.score, this.x1, this.y1, this.x2, this.y2);
}

// ─── تحليل [30, 8400] ومطابقة الصناديق بتصفية التراكبات (NMS) ───
List<Map<String, dynamic>> _parse(Float32List rows, int nAnchors) {
  final List<_Dect> candidates = [];
  const double scoreThreshold = 0.45;
  const double iouThreshold = 0.45;
  const lbl = CustomYoloService.labels;

  for (int a = 0; a < nAnchors; a++) {
    double bestScore = 0;
    int bestClassId = -1;
    for (int c = 0; c < 26; c++) {
      final s = rows[(4 + c) * nAnchors + a];
      if (s > bestScore) {
        bestScore = s;
        bestClassId = c;
      }
    }

    if (bestScore > scoreThreshold && bestClassId >= 0) {
      final double cx = rows[0 * nAnchors + a];
      final double cy = rows[1 * nAnchors + a];
      final double w = rows[2 * nAnchors + a];
      final double h = rows[3 * nAnchors + a];

      // تحويل الإحداثيات من المركز إلى الأركان مع التطبيع
      final double x1 = (cx - w / 2) / 640.0;
      final double y1 = (cy - h / 2) / 640.0;
      final double x2 = (cx + w / 2) / 640.0;
      final double y2 = (cy + h / 2) / 640.0;

      candidates.add(_Dect(
        bestClassId,
        bestScore,
        x1.clamp(0.0, 1.0),
        y1.clamp(0.0, 1.0),
        x2.clamp(0.0, 1.0),
        y2.clamp(0.0, 1.0),
      ));
    }
  }

  // ترتيب التنبؤات تنازلياً حسب درجة الثقة
  candidates.sort((a, b) => b.score.compareTo(a.score));

  final List<Map<String, dynamic>> results = [];
  final List<bool> suppressed = List.filled(candidates.length, false);

  for (int i = 0; i < candidates.length; i++) {
    if (suppressed[i]) continue;
    final d1 = candidates[i];

    results.add({
      'tag': lbl[d1.classId],
      'confidence': d1.score,
      'x1': d1.x1,
      'y1': d1.y1,
      'x2': d1.x2,
      'y2': d1.y2,
    });

    for (int j = i + 1; j < candidates.length; j++) {
      if (suppressed[j]) continue;
      final d2 = candidates[j];

      // حساب التقاطع والاتحاد (IoU) لإلغاء التراكبات المكررة
      final double xx1 = d1.x1 > d2.x1 ? d1.x1 : d2.x1;
      final double yy1 = d1.y1 > d2.y1 ? d1.y1 : d2.y1;
      final double xx2 = d1.x2 < d2.x2 ? d1.x2 : d2.x2;
      final double yy2 = d1.y2 < d2.y2 ? d1.y2 : d2.y2;

      final double w = xx2 - xx1;
      final double h = yy2 - yy1;

      if (w > 0 && h > 0) {
        final double intersection = w * h;
        final double area1 = (d1.x2 - d1.x1) * (d1.y2 - d1.y1);
        final double area2 = (d2.x2 - d2.x1) * (d2.y2 - d2.y1);
        final double union = area1 + area2 - intersection;
        if (union > 0) {
          final double iou = intersection / union;
          if (iou > iouThreshold) {
            suppressed[j] = true;
          }
        }
      }
    }
  }

  return results;
}
