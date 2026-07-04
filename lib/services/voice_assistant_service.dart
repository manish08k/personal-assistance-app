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

  bool wakeWordEnabled = true;
  bool awaitingCommand = false;
  Timer? _wakeTimeout;

  final _transcriptController = StreamController<String>.broadcast();
  final _statusController = StreamController<String>.broadcast();
  final _modeController = StreamController<String>.broadcast();

  Stream<String> get transcriptStream => _transcriptController.stream;
  Stream<String> get statusStream => _statusController.stream;

  /// Emits 'wake' (listening for "Hey Manish") or 'awaiting' (wake word
  /// heard, now listening for the actual command).
  Stream<String> get modeStream => _modeController.stream;

  void _setMode(String m) => _modeController.add(m);

  void setWakeWordEnabled(bool v) {
    wakeWordEnabled = v;
    awaitingCommand = false;
    _wakeTimeout?.cancel();
    _setMode('wake');
  }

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
    awaitingCommand = false;
    _setMode('wake');
    _onCommand = onCommand;
    await _listenOnce();
    return true;
  }

  /// Turn the assistant off.
  Future<void> stop() async {
    enabled = false;
    awaitingCommand = false;
    _wakeTimeout?.cancel();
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
          _handleFinalUtterance(result.recognizedWords);
        }
      },
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
      partialResults: true,
      cancelOnError: false,
      listenMode: stt.ListenMode.confirmation,
    );
  }

  /// Gates raw speech through the "Hey Manish" wake word before any command
  /// is acted on. If wake word is off, every final utterance is treated as
  /// a direct command (old behavior).
  void _handleFinalUtterance(String raw) {
    if (!wakeWordEnabled) {
      _onCommand?.call(parseCommand(raw));
      return;
    }

    final text = raw.toLowerCase().trim();

    if (awaitingCommand) {
      _wakeTimeout?.cancel();
      awaitingCommand = false;
      _setMode('wake');
      _onCommand?.call(parseCommand(raw));
      return;
    }

    final match = _findWakeMatch(text);
    if (match == null) return;

    final remainder = text.substring(match).trim();
    if (remainder.isNotEmpty) {
      _setMode('wake');
      _onCommand?.call(parseCommand(remainder));
      return;
    }

    awaitingCommand = true;
    _setMode('awaiting');
    _wakeTimeout = Timer(const Duration(seconds: 8), () {
      awaitingCommand = false;
      _setMode('wake');
    });
    speak('Yes?');
  }

  /// Speech recognition frequently mishears "Manish" (not a common English
  /// word) as "manage", "vanish", "banish", "man is", etc. Instead of one
  /// exact phrase list, this looks for a leading greeting word followed
  /// within a couple words by anything close enough to "manish" (edit
  /// distance <= 2), and returns the index right after that name token —
  /// or null if no wake phrase was said.
  static const List<String> _greetings = ['hey', 'hi', 'ok', 'okay', 'yo'];

  int? _findWakeMatch(String text) {
    final words = text.split(RegExp(r'\s+'));
    for (var i = 0; i < words.length; i++) {
      final w = words[i].replaceAll(RegExp(r'[^a-z]'), '');
      if (!_greetings.contains(w)) continue;
      // Look at the next 1-2 words for something close to "manish".
      for (var j = i + 1; j < words.length && j <= i + 2; j++) {
        final candidate = words[j].replaceAll(RegExp(r'[^a-z]'), '');
        if (candidate.isEmpty) continue;
        if (_levenshtein(candidate, 'manish') <= 2) {
          // Find where this word ends in the original string to slice the
          // remainder of the sentence (the actual command) after it.
          final wordEnd = text.indexOf(words[j], text.indexOf(words[i])) + words[j].length;
          return wordEnd;
        }
      }
    }
    return null;
  }

  int _levenshtein(String a, String b) {
    final dp = List.generate(a.length + 1, (_) => List.filled(b.length + 1, 0));
    for (var i = 0; i <= a.length; i++) dp[i][0] = i;
    for (var j = 0; j <= b.length; j++) dp[0][j] = j;
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        dp[i][j] = [
          dp[i - 1][j] + 1,
          dp[i][j - 1] + 1,
          dp[i - 1][j - 1] + cost,
        ].reduce((v, e) => v < e ? v : e);
      }
    }
    return dp[a.length][b.length];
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
    _wakeTimeout?.cancel();
    _transcriptController.close();
    _statusController.close();
    _modeController.close();
  }
}
