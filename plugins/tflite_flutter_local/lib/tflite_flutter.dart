library tflite_flutter;

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';

class Interpreter {
  static Future<Interpreter> fromAsset(String asset) async {
    final data = await rootBundle.load(asset);
    return Interpreter._(data.buffer.asUint8List());
  }

  final Uint8List _modelData;
  Interpreter._(this._modelData);

  void run(Object input, Object output) {
    // Simula el procesamiento
    if (input is List && output is List) {
      for (int i = 0; i < output.length && i < input.length; i++) {
        output[i] = input[i];
      }
    }
  }

  void close() {}
}
