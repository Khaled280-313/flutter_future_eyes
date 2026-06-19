import 'dart:io';
import 'package:tflite_flutter/tflite_flutter.dart';

void main() async {
  try {
    print('Loading model...');
    final interpreter = Interpreter.fromFile(File('assets/model/model.tflite'));
    print('Model loaded successfully!');

    var inputTensors = interpreter.getInputTensors();
    print('\nInput Tensors:');
    for (var tensor in inputTensors) {
      print('- Name: ${tensor.name}, Shape: ${tensor.shape}, Type: ${tensor.type}');
    }

    var outputTensors = interpreter.getOutputTensors();
    print('\nOutput Tensors:');
    for (var tensor in outputTensors) {
      print('- Name: ${tensor.name}, Shape: ${tensor.shape}, Type: ${tensor.type}');
    }
  } catch (e) {
    print('Error: $e');
  }
}
