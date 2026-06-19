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
        // 1. بناء tensor 4D [1,640,640,3] — مطلوب لـ tflite_flutter
        final input = _buildTensor(msg);

        // 2. output [1, 30, 8400]
        final s = outShape!;
        final out = [List.generate(s[1], (_) => List.filled(s[2], 0.0))];

        // 3. استدلال
        interp!.run(input, out);

        // 4. تحليل
        msg.reply.send(_parse(out[0], s[2]));
      } catch (e) {
        log('❌ Inference error: $e');
        msg.reply.send(<String>[]);
      }
    }
  }
}

/// بناء tensor [1,640,640,3] بتحويل YUV→RGB يدوي + resize + /255
/// tflite_flutter يحتاج nested List لتحديد الأبعاد (4D)
List<List<List<List<double>>>> _buildTensor(_InfReq d) {
  const sz = 640;
  return [List.generate(sz, (y) {
    final srcY = (y * d.h) ~/ sz;
    final pUV = (srcY >> 1) * d.uvStride;
    return List.generate(sz, (x) {
      final srcX = (x * d.w) ~/ sz;
      final yVal = d.yB[srcY * d.yStride + srcX];
      final uvOff = pUV + (srcX >> 1) * d.uvPixStride;
      final u = d.uB[uvOff];
      final v = d.vB[uvOff];
      final rf = yVal + 1.402 * (v - 128);
      final gf = yVal - 0.344136 * (u - 128) - 0.714136 * (v - 128);
      final bf = yVal + 1.772 * (u - 128);
      return [
        (rf < 0 ? 0 : rf > 255 ? 255 : rf) / 255.0,
        (gf < 0 ? 0 : gf > 255 ? 255 : gf) / 255.0,
        (bf < 0 ? 0 : bf > 255 ? 255 : bf) / 255.0,
      ];
    });
  })];
}

// ─── تحليل [30, 8400] ───
List<String> _parse(List<List<double>> rows, int nAnchors) {
  final Set<String> found = {};
  const thr = 0.45;
  const lbl = CustomYoloService.labels;
  for (int a = 0; a < nAnchors; a++) {
    double best = 0; int bc = -1;
    for (int c = 0; c < 26; c++) {
      final s = rows[4 + c][a];
      if (s > best) { best = s; bc = c; }
    }
    if (best > thr && bc >= 0) found.add(lbl[bc]);
  }
  return found.toList();
}
