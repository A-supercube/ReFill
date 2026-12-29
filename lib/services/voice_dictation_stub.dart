/// Fallback voice dictation controller for non-web platforms and VM tests.
class VoiceDictationController {
  bool get isSupported => false;
  bool get isListening => false;

  void start({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(String message) onError,
    required void Function() onDone,
  }) {
    onError('Voice dictation is available in supported web browsers (Chrome, Edge, Safari).');
    onDone();
  }

  void stop() {}

  void dispose() {}
}
