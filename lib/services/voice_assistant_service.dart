import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Result of parsing a spoken phrase into something the app can act on.
class VoiceCommand {
  VoiceCommand(this.type, {this.title, this.minutes});
  final VoiceCommandType type;
  final String? title;
  final int? minutes;
}

enum VoiceCommandType {
  addReminder,
  completeLatest,
  readNotes,
  whatsNext,
  startTimer,
  stop,
  unknown,
}

/// Always-on(ish) voice assistant.
///
/// This keeps listening in a loop for as long as [enabled] is true, so it
/// keeps responding to speech as you move between screens (it lives at the
/// provider/service layer, not inside a single screen's widget tree). True
/// OS-level background listening while the app is fully closed needs a
/// native foreground service + wake word engine, which is outside what a
/// pure-Dart/Flutter package can do — see the README note. While the app
/// process is alive (foreground, or backgrounded but not killed by the OS),
/// this will keep restarting the listener so it behaves like a background
/// assistant from the user's point of view.
class VoiceAssistantService {
  VoiceAssistantService._();
  static final VoiceAssistantService instance = VoiceAssistantService._();

  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _initialized = false;
  bool enabled = false;
  bool isListening = false;
  bool _speaking = false;

  final _transcriptController = StreamController<String>.broadcast();
  final _statusController = StreamController<String>.broadcast();

  Stream<String> get transcriptStream => _transcriptController.stream;
  Stream<String> get statusStream => _statusController.stream;

  Future<bool> _ensureInit() async {
    if (_initialized) return true;
    final available = await _speech.initialize(
      onStatus: (status) {
        _statusController.add(status);
        // speech_to_text stops listening after a pause; if the assistant is
        // still enabled, immediately start listening again so it feels
        // continuous / hands-free. Skip this while we're mid-speak — speak()
        // restarts listening itself once it's done, so restarting here too
        // would fire two overlapping listen sessions.
        if (status == 'done' || status == 'notListening') {
          isListening = false;
          if (enabled && !_speaking) {
            Future.delayed(const Duration(milliseconds: 400), _listenOnce);
          }
        }
      },
      onError: (error) {
        isListening = false;
        if (enabled && !_speaking) {
          Future.delayed(const Duration(seconds: 1), _listenOnce);
        }
      },
    );
    // Without this, speak() returns immediately instead of waiting for the
    // audio to actually finish playing, which is why TTS output used to get
    // cut short or overlap with the next listen cycle.
    await _tts.awaitSpeakCompletion(true);
    await _tts.setSpeechRate(0.48);
    await _tts.setPitch(1.0);
    _initialized = available;
    return available;
  }

  Future<void> speak(String text) async {
    // Stop the mic before talking — otherwise speech_to_text picks up the
    // assistant's own voice through the speaker and treats it as a new
    // command, which is why responses used to sound broken/looped.
    final wasEnabled = enabled;
    _speaking = true;
    await _speech.stop();
    isListening = false;
    await _tts.stop();
    await _tts.speak(text);
    _speaking = false;
    if (wasEnabled && enabled) {
      await _listenOnce();
    }
  }

  Future<void> stopSpeaking() => _tts.stop();

  /// Turn the assistant on: starts the continuous listen loop.
  Future<bool> start({required void Function(VoiceCommand) onCommand}) async {
    final ok = await _ensureInit();
    if (!ok) return false;
    enabled = true;
    _onCommand = onCommand;
    await _listenOnce();
    return true;
  }

  /// Turn the assistant off.
  Future<void> stop() async {
    enabled = false;
    await _speech.stop();
    isListening = false;
  }

  void Function(VoiceCommand)? _onCommand;

  Future<void> _listenOnce() async {
    if (!enabled || isListening) return;
    if (!_speech.isAvailable) {
      final ok = await _ensureInit();
      if (!ok) return;
    }
    isListening = true;
    await _speech.listen(
      onResult: (result) {
        _transcriptController.add(result.recognizedWords);
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          final command = parseCommand(result.recognizedWords);
          _onCommand?.call(command);
        }
      },
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
      partialResults: true,
      cancelOnError: false,
      listenMode: stt.ListenMode.confirmation,
    );
  }

  /// Very small intent parser for hands-free commands. Kept intentionally
  /// simple (keyword matching) so it works fully offline with no extra
  /// dependencies — swap this out for an LLM-backed parser later if needed.
  VoiceCommand parseCommand(String raw) {
    final text = raw.toLowerCase().trim();

    if (text.contains('stop listening') || text == 'stop' || text.contains('cancel')) {
      return VoiceCommand(VoiceCommandType.stop);
    }

    if (text.contains('remind me to') || text.contains('add reminder') || text.contains('new reminder')) {
      var title = text
          .replaceFirst('remind me to', '')
          .replaceFirst('add reminder', '')
          .replaceFirst('new reminder', '')
          .replaceFirst('to', '')
          .trim();
      final minutes = _extractMinutes(text);
      // Strip the trailing time phrase ("in 20 minutes" / "in 1 hour") out of
      // the title — otherwise it ends up baked into the saved reminder name
      // and gets repeated again in the spoken confirmation.
      title = title
          .replaceFirst(RegExp(r'\s*in\s+\d+\s*(minute|minutes|min|hour|hours|hr)\s*$'), '')
          .trim();
      if (title.isEmpty) title = 'New reminder';
      return VoiceCommand(VoiceCommandType.addReminder, title: title, minutes: minutes);
    }

    if (text.contains('mark') && text.contains('done') ||
        text.contains('complete') ||
        text.contains('i did it') ||
        text.contains('finished')) {
      return VoiceCommand(VoiceCommandType.completeLatest);
    }

    if (text.contains('read my notes') ||
        text.contains('read notes') ||
        text.contains('read note')) {
      return VoiceCommand(VoiceCommandType.readNotes);
    }

    if (text.contains("what's next") ||
        text.contains('whats next') ||
        text.contains('next reminder') ||
        text.contains('what do i have')) {
      return VoiceCommand(VoiceCommandType.whatsNext);
    }

    if (text.contains('start timer') || text.contains('set timer')) {
      return VoiceCommand(VoiceCommandType.startTimer, minutes: _extractMinutes(text));
    }

    return VoiceCommand(VoiceCommandType.unknown, title: raw);
  }

  int? _extractMinutes(String text) {
    final match = RegExp(r'(\d+)\s*(minute|minutes|min|hour|hours|hr)').firstMatch(text);
    if (match == null) return null;
    final n = int.tryParse(match.group(1) ?? '');
    if (n == null) return null;
    final unit = match.group(2) ?? '';
    return unit.startsWith('h') ? n * 60 : n;
  }

  void dispose() {
    _transcriptController.close();
    _statusController.close();
  }
}
