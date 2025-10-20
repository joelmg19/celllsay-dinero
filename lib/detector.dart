import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image/image.dart' as img;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:tflite_flutter/tflite_flutter.dart';

class DetectorScreen extends StatefulWidget {
  const DetectorScreen({super.key});

  @override
  State<DetectorScreen > createState() =>
      _DetectorScreenState();
}

class _DetectorScreenState extends State<DetectorScreen > {
  CameraController? _controller;
  late Interpreter _interpreter;
  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _isModelLoaded = false;
  bool _isCameraReady = false;
  bool _isAnalyzing = false;
  bool _hasWelcomed = false;
  bool _isListening = false;
  String _lastResult = "";

  final List<String> _labels = ['1000', '2000', '5000', '10000', '20000'];

  @override
  void initState() {
    super.initState();
    _initAll();
  }

  Future<void> _initAll() async {
    await _initializeCamera();
    await _loadModel();

    await Future.delayed(const Duration(seconds: 1));

    if (!_hasWelcomed) {
      _hasWelcomed = true;
      await _speak(
          "Bienvenido. Di 'Analízalo' cuando quieras identificar el billete.");
      _tts.setCompletionHandler(() => _startListeningLoop());
    }
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    final camera = cameras.first;

    _controller =
        CameraController(camera, ResolutionPreset.medium, enableAudio: false);
    await _controller!.initialize();
    setState(() => _isCameraReady = true);
  }

  Future<void> _loadModel() async {
    try {
      _interpreter =
      await Interpreter.fromAsset('assets/models/dinerocl.tflite');
      setState(() => _isModelLoaded = true);
      debugPrint("✅ Modelo cargado correctamente");
    } catch (e) {
      debugPrint("❌ Error al cargar modelo: $e");
    }
  }

  Future<void> _startListeningLoop() async {
    while (mounted) {
      await _listenForCommand();
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  Future<void> _listenForCommand() async {
    if (!_isModelLoaded || !_isCameraReady || _isListening) return;

    bool available = await _speech.initialize(
      onStatus: (status) async {
        debugPrint("🎤 Estado: $status");
        if (status == "done" || status == "notListening") {
          _isListening = false;
        }
      },
      onError: (err) {
        debugPrint("❌ Error STT: $err");
        _isListening = false;
      },
    );

    if (!available) {
      await _speak("No se pudo activar el micrófono.");
      return;
    }

    _isListening = true;
    debugPrint("🎧 Escuchando...");

    await _speech.listen(
      localeId: "es_CL",
      partialResults: false,
      listenFor: const Duration(seconds: 15),
      pauseFor: const Duration(seconds: 7),
      cancelOnError: false,
      onResult: (result) async {
        final command = result.recognizedWords.toLowerCase().trim();
        debugPrint("🗣 Comando detectado: $command");

        if (command.contains("analízalo") && !_isAnalyzing) {
          await _speech.stop();
          await _speak("Analizando billete...");
          await Future.delayed(const Duration(seconds: 1)); // 🔹 Espera breve
          await _analyzeOnce();
        }
      },
    );
  }

  Future<void> _speak(String text) async {
    await _tts.stop();
    await _tts.setLanguage("es-ES");
    await _tts.setSpeechRate(0.9);
    await _tts.speak(text);
  }

  Future<void> _analyzeOnce() async {
    if (!_isModelLoaded || !_isCameraReady || _controller == null) return;

    setState(() => _isAnalyzing = true);
    try {
      final image = await _controller!.takePicture();
      final bytes = await image.readAsBytes();
      final imgData = img.decodeImage(bytes)!;
      final resized = img.copyResize(imgData, width: 224, height: 224);


      final input = Float32List(1 * 224 * 224 * 3);
      int pixelIndex = 0;
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          final pixel = resized.getPixel(x, y);
          input[pixelIndex++] = (pixel.r / 127.5) - 1.0;
          input[pixelIndex++] = (pixel.g / 127.5) - 1.0;
          input[pixelIndex++] = (pixel.b / 127.5) - 1.0;
        }
      }

      final output = Float32List(_labels.length);


      _interpreter.run(input.buffer.asFloat32List(), output.buffer.asFloat32List());

      debugPrint("📊 Output: $output");


      int resultIndex = 0;
      double maxVal = -9999;
      for (int i = 0; i < output.length; i++) {
        if (output[i] > maxVal) {
          maxVal = output[i];
          resultIndex = i;
        }
      }

      final label = _labels[resultIndex];
      _lastResult = label;

      await _speak(
          "Este billete es de $label pesos. Puedes decir 'Analízalo' para otro billete.");
    } catch (e) {
      debugPrint("❌ Error analizando billete: $e");
      await _speak("Ocurrió un error al analizar el billete.");
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _interpreter.close();
    _tts.stop();
    _speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detección de Billetes por Voz')),
      body: (!_isCameraReady)
          ? const Center(child: CircularProgressIndicator())
          : Stack(
        alignment: Alignment.center,
        children: [
          CameraPreview(_controller!),
          if (_isAnalyzing)
            Container(
              color: Colors.black45,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      "Analizando...",
                      style: TextStyle(color: Colors.white, fontSize: 20),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            bottom: 20,
            child: Text(
              _lastResult.isNotEmpty
                  ? "Billete detectado: $_lastResult"
                  : "Di 'Analízalo' para comenzar",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                backgroundColor: Colors.black54,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


