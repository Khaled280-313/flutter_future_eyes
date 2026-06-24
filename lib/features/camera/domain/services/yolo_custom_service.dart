import 'dart:developer';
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

  Future<List<String>> detectFromCameraImage(CameraImage image) async {
    if (!_isReady || _workerPort == null) return [];
    final rp = ReceivePort();
    _workerPort!.send(_InfReq(
      yB: image.planes[0].bytes, uB: image.planes[1].bytes,
      vB: image.planes[2].bytes, w: image.width, h: image.height,
      yStride: image.planes[0].bytesPerRow,
      uvStride: image.planes[1].bytesPerRow,
      uvPixStride: image.planes[1].bytesPerPixel ?? 1,
      reply: rp.sendPort,
    ));
    final r = await rp.first;
    return r is List<String> ? r : [];
  }

  void dispose() {
    _isolate?.kill(priority: Isolate.immediate);
    _isReady = false;
  }
}

// ─── Worker Isolate ───
void _worker(SendPort main) async {
  final rp = ReceivePort();
  main.send(rp.sendPort);
  Interpreter? interp;
  List<int>? outShape;

  await for (final msg in rp) {
    if (msg is _InitReq) {
      try {
        interp = Interpreter.fromBuffer(msg.modelBytes,
            options: InterpreterOptions()..threads = 4);
        outShape = msg.outShape;
        msg.reply.send('ok');
      } catch (e) { msg.reply.send('error: $e'); }
    } else if (msg is _InfReq) {
      if (interp == null || outShape == null) {
        msg.reply.send(<String>[]);
        continue;
      }
      try {
        // 1. الوصول المباشر لـ Float32List الخاص بـ input tensor لمنع الـ memory allocation (Zero Copy)
        final inputTensor = interp.getInputTensor(0);
        final inputData = inputTensor.data;
        final inputFloat32 = inputData.buffer.asFloat32List(
          inputData.offsetInBytes,
          inputData.lengthInBytes ~/ 4,
        );

        // 2. تحويل الـ YUV إلى RGB مباشرة في الـ buffer
        _fillInputTensor(inputFloat32, msg);

        // 3. استدعاء الموديل
        interp.invoke();

        // 4. قراءة المخرجات مباشرة من الـ output tensor بدون إنشاء مصفوفات جديدة
        final outputTensor = interp.getOutputTensor(0);
        final outputData = outputTensor.data;
        final outputFloat32 = outputData.buffer.asFloat32List(
          outputData.offsetInBytes,
          outputData.lengthInBytes ~/ 4,
        );

        // 5. تحليل المخرجات المسطحة
        final s = outShape;
        final results = _parseFlat(outputFloat32, s[2]);
        msg.reply.send(results);
      } catch (e) {
        log('❌ Inference error: $e');
        msg.reply.send(<String>[]);
      }
    }
  }
}

/// تحويل YUV→RGB وتعبئة الـ Tensor مباشرة دون أي Allocation جديد (O(1) memory)
void _fillInputTensor(Float32List dest, _InfReq d) {
  const sz = 640;
  int destIdx = 0;
  final yBytes = d.yB;
  final uBytes = d.uB;
  final vBytes = d.vB;
  final yStride = d.yStride;
  final uvStride = d.uvStride;
  final uvPixStride = d.uvPixStride;
  final w = d.w;
  final h = d.h;

  for (int y = 0; y < sz; y++) {
    final srcY = (y * h) ~/ sz;
    final yRowOffset = srcY * yStride;
    final pUV = (srcY >> 1) * uvStride;

    for (int x = 0; x < sz; x++) {
      final srcX = (x * w) ~/ sz;
      final yVal = yBytes[yRowOffset + srcX];
      final uvOff = pUV + (srcX >> 1) * uvPixStride;
      final uVal = uBytes[uvOff];
      final vVal = vBytes[uvOff];

      // معادلات تحويل الألوان BT.601
      final rVal = yVal + 1.402 * (vVal - 128);
      final gVal = yVal - 0.344136 * (uVal - 128) - 0.714136 * (vVal - 128);
      final bVal = yVal + 1.772 * (uVal - 128);

      // تقييد القيم بين 0 و 1 وتخزينها مباشرة في الـ Float32List
      dest[destIdx++] = (rVal < 0 ? 0.0 : rVal > 255 ? 1.0 : rVal / 255.0);
      dest[destIdx++] = (gVal < 0 ? 0.0 : gVal > 255 ? 1.0 : gVal / 255.0);
      dest[destIdx++] = (bVal < 0 ? 0.0 : bVal > 255 ? 1.0 : bVal / 255.0);
    }
  }
}

// ─── تحليل مصفوفة المخرجات المسطحة [30, 8400] ───
List<String> _parseFlat(Float32List rows, int nAnchors) {
  final Set<String> found = {};
  const double thr = 0.45;
  const lbl = CustomYoloService.labels;
  
  for (int a = 0; a < nAnchors; a++) {
    double best = 0.0;
    int bc = -1;
    for (int c = 0; c < 26; c++) {
      // الحصول على قيمة الثقة للكلاس الحالي (الصف رقم 4 + c) في العمود a
      // الفهرس المسطح = (الصف * عدد الأعمدة) + العمود
      final s = rows[(4 + c) * nAnchors + a];
      if (s > best) {
        best = s;
        bc = c;
      }
    }
    if (best > thr && bc >= 0) {
      found.add(lbl[bc]);
    }
  }
  return found.toList();
}
