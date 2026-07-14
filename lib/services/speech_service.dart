import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:permission_handler/permission_handler.dart';

class SpeechService {
  final SpeechToText _speech = SpeechToText();
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;
  bool get isListening => _speech.isListening;
  bool get isAvailable => _speech.isAvailable;

  Future<bool> initialize() async {
    if (_isInitialized) return true;
    final hasPermission = await requestPermissions();
    if (!hasPermission) return false;
    _isInitialized = await _speech.initialize(
      onError: (error) => debugPrint('Speech recognition error: $error'),
      onStatus: (status) => debugPrint('Speech recognition status: $status'),
    );
    return _isInitialized;
  }

  Future<bool> hasPermissions() async {
    final mic = await Permission.microphone.isGranted;
    // Speech is required on iOS, on Android it might return true or isGranted
    final speech = await Permission.speech.isGranted;
    return mic && speech;
  }

  Future<bool> isPermanentlyDenied() async {
    final mic = await Permission.microphone.isPermanentlyDenied;
    final speech = await Permission.speech.isPermanentlyDenied;
    return mic || speech;
  }

  Future<bool> requestPermissions() async {
    final micStatus = await Permission.microphone.request();
    final speechStatus = await Permission.speech.request();
    return micStatus.isGranted && speechStatus.isGranted;
  }

  Future<bool> startListening({required Function(String) onResult}) async {
    if (!_isInitialized) {
      final initialized = await initialize();
      if (!initialized) return false;
    }
    if (!_speech.isAvailable) return false;

    try {
      await _speech.listen(
        onResult: (result) => onResult(result.recognizedWords),
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 5),
        localeId: 'tr_TR',
        listenOptions: SpeechListenOptions(
          cancelOnError: true,
          partialResults: true,
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Error starting speech recognizer listen: $e');
      return false;
    }
  }

  Future<void> stopListening() async {
    await _speech.stop();
  }

  Future<void> cancel() async {
    await _speech.cancel();
  }
}

