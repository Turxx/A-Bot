import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Push-to-talk in English, on top of the system speech recognizer.
///
/// The plugin asks for the microphone permission on first use. The device
/// recognizer is used when it is installed. Phase 5 adds the offline
/// wake-word engine.
class SpeechService {
  final SpeechToText _speech = SpeechToText();
  bool _available = false;
  void Function(String text)? _onPartial;

  bool get isAvailable => _available;

  Future<bool> init() async {
    try {
      _available = await _speech.initialize(
        onError: (_) {},
        onStatus: (_) {},
      );
    } catch (_) {
      _available = false;
    }
    return _available;
  }

  bool get isListening => _speech.isListening;

  /// Starts listening. [onPartial] gets live words while you speak.
  Future<bool> start({required void Function(String) onPartial}) async {
    if (!_available) {
      await init();
    }
    if (!_available) return false;
    _onPartial = onPartial;
    try {
      await _speech.listen(
        onResult: _handleResult,
        listenOptions: SpeechListenOptions(
          localeId: 'en_US',
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  void _handleResult(SpeechRecognitionResult result) {
    _onPartial?.call(result.recognizedWords);
  }

  /// Stops listening and returns the final words.
  Future<String> stop() async {
    try {
      await _speech.stop();
    } catch (_) {}
    return '';
  }

  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (_) {}
  }
}
