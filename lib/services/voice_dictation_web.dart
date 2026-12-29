import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Web Speech API wrapper using modern `dart:js_interop` (no deprecated dart:html).
class VoiceDictationController {
  JSObject? _recognition;
  bool _listening = false;

  JSFunction? _constructor() {
    if (globalContext.has('SpeechRecognition')) {
      return globalContext.getProperty<JSFunction?>('SpeechRecognition'.toJS);
    }
    if (globalContext.has('webkitSpeechRecognition')) {
      return globalContext
          .getProperty<JSFunction?>('webkitSpeechRecognition'.toJS);
    }
    return null;
  }

  bool get isSupported => _constructor() != null;
  bool get isListening => _listening;

  void start({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(String message) onError,
    required void Function() onDone,
  }) {
    final ctor = _constructor();
    if (ctor == null) {
      onError(
        'Voice dictation is not supported in this browser. Try Chrome, Edge, or Safari.',
      );
      onDone();
      return;
    }

    stop();

    final recognition = ctor.callAsConstructor<JSObject>();
    _recognition = recognition;
    _listening = true;

    recognition.setProperty('continuous'.toJS, true.toJS);
    recognition.setProperty('interimResults'.toJS, true.toJS);
    recognition.setProperty('lang'.toJS, 'en-US'.toJS);

    recognition.setProperty(
      'onresult'.toJS,
      ((JSObject event) {
        final results = event.getProperty<JSObject?>('results'.toJS);
        if (results == null) return;
        final length =
            results.getProperty<JSNumber?>('length'.toJS)?.toDartInt ?? 0;
        final buffer = StringBuffer();
        var hasFinal = false;

        for (var i = 0; i < length; i++) {
          final result = results.getProperty<JSObject?>(i.toJS);
          if (result == null) continue;
          final isFinal =
              result.getProperty<JSBoolean?>('isFinal'.toJS)?.toDart ?? false;
          if (isFinal) hasFinal = true;
          final alt = result.getProperty<JSObject?>(0.toJS);
          final transcript =
              alt?.getProperty<JSString?>('transcript'.toJS)?.toDart ?? '';
          if (transcript.isNotEmpty) {
            if (buffer.isNotEmpty) buffer.write(' ');
            buffer.write(transcript.trim());
          }
        }
        onResult(buffer.toString().trim(), hasFinal);
      }).toJS,
    );

    recognition.setProperty(
      'onerror'.toJS,
      ((JSObject event) {
        final code =
            event.getProperty<JSString?>('error'.toJS)?.toDart ?? 'unknown';
        _listening = false;
        if (code == 'not-allowed' || code == 'service-not-allowed') {
          onError(
            'Microphone permission was blocked. Allow mic access in your browser settings.',
          );
        } else if (code == 'no-speech') {
          onError('No speech detected. Try speaking closer to the microphone.');
        } else if (code != 'aborted') {
          onError('Voice dictation error: $code');
        }
      }).toJS,
    );

    recognition.setProperty(
      'onend'.toJS,
      (() {
        _listening = false;
        onDone();
      }).toJS,
    );

    try {
      recognition.callMethod<JSAny?>('start'.toJS);
    } catch (error) {
      _listening = false;
      onError('Could not start microphone dictation: $error');
      onDone();
    }
  }

  void stop() {
    final rec = _recognition;
    _recognition = null;
    if (rec != null && _listening) {
      _listening = false;
      try {
        rec.callMethod<JSAny?>('stop'.toJS);
      } catch (_) {}
    }
  }

  void dispose() => stop();
}
