import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/reminders_provider.dart';
import '../services/voice_assistant_service.dart';

class VoiceAssistantScreen extends ConsumerStatefulWidget {
  const VoiceAssistantScreen({super.key});

  @override
  ConsumerState<VoiceAssistantScreen> createState() => _VoiceAssistantScreenState();
}

class _VoiceAssistantScreenState extends ConsumerState<VoiceAssistantScreen> {
  final _assistant = VoiceAssistantService.instance;
  String _transcript = '';
  String _lastResponse = "Tap the mic, or just say \"Hey Manish\" once it's on.";
  bool _busy = false;
  String _mode = 'wake';

  @override
  void initState() {
    super.initState();
    _assistant.transcriptStream.listen((text) {
      if (mounted) setState(() => _transcript = text);
    });
    _assistant.modeStream.listen((mode) {
      if (mounted) setState(() => _mode = mode);
    });
  }

  Future<void> _toggle() async {
    if (_assistant.enabled) {
      await _assistant.stop();
      setState(() {});
      return;
    }
    final ok = await _assistant.start(onCommand: _handleCommand);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone / speech recognition isn\'t available on this device.')),
      );
    }
    setState(() {});
  }

  Future<void> _handleCommand(VoiceCommand cmd) async {
    if (_busy) return;
    _busy = true;
    String response;
    try {
      final reminders = ref.read(remindersControllerProvider);
      final db = ref.read(dbProvider);

      switch (cmd.type) {
        case VoiceCommandType.addReminder:
          final minutes = cmd.minutes ?? 30;
          final when = DateTime.now().add(Duration(minutes: minutes));
          await reminders.add(title: cmd.title ?? 'New reminder', when: when);
          final timeLabel = mounted ? TimeOfDay.fromDateTime(when).format(context) : null;
          response = timeLabel != null
              ? 'Okay, I\'ll remind you to ${cmd.title} at $timeLabel.'
              : 'Okay, I\'ll remind you to ${cmd.title} in $minutes minutes.';
          break;

        case VoiceCommandType.completeLatest:
          final active = await db.watchActiveReminders().first;
          if (active.isEmpty) {
            response = 'You don\'t have any open reminders.';
          } else {
            await reminders.complete(active.first.id);
            response = 'Marked "${active.first.title}" as done.';
          }
          break;

        case VoiceCommandType.whatsNext:
          final active = await db.watchActiveReminders().first;
          if (active.isEmpty) {
            response = 'You\'re all caught up — nothing on your list.';
          } else {
            final next = active.first;
            response = mounted
                ? 'Next up: ${next.title} at ${TimeOfDay.fromDateTime(next.dueAt).format(context)}.'
                : 'Next up: ${next.title}.';
          }
          break;

        case VoiceCommandType.readNotes:
          final notes = await db.watchNotes().first;
          if (notes.isEmpty) {
            response = 'You don\'t have any notes yet.';
          } else {
            final n = notes.first;
            response = '${n.title.isEmpty ? "Untitled note" : n.title}. ${n.content}';
          }
          break;

        case VoiceCommandType.startTimer:
          response = 'Timers run from the Timer tab for now — head there to start one.';
          break;

        case VoiceCommandType.stop:
          await _assistant.stop();
          response = 'Okay, I\'ll stop listening.';
          if (mounted) setState(() {});
          break;

        case VoiceCommandType.unknown:
          response = 'I didn\'t catch a command in that — try "remind me to..." or "what\'s next".';
          break;
      }
    } catch (_) {
      // Never let a failed action (e.g. scheduling error) leave the
      // assistant stuck "busy" forever — that's what made it look like it
      // was listening but doing nothing for every command after the first.
      response = 'Sorry, something went wrong with that — try again.';
    }

    if (mounted) setState(() => _lastResponse = response);
    await _assistant.speak(response);
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final on = _assistant.enabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Voice Assistant')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _toggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                child: Icon(
                  on ? Icons.mic : Icons.mic_none,
                  size: 48,
                  color: on ? Theme.of(context).colorScheme.onPrimary : Colors.grey,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              !on
                  ? 'Tap to start the assistant'
                  : (_assistant.wakeWordEnabled
                      ? (_mode == 'awaiting' ? 'Yes? Go ahead...' : 'Listening for "Hey Manish"')
                      : 'Listening — say a command'),
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Require "Hey Manish"', style: TextStyle(fontSize: 12, color: Colors.grey)),
                Switch(
                  value: _assistant.wakeWordEnabled,
                  onChanged: (v) => setState(() => _assistant.setWakeWordEnabled(v)),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (_transcript.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('"$_transcript"', style: const TextStyle(fontStyle: FontStyle.italic)),
              ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.assistant, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_lastResponse)),
                ],
              ),
            ),
            const Spacer(),
            const Text(
              'Try saying:\n'
              '"Hey Manish, remind me to call mom in 20 minutes"\n'
              '"Hey Manish, what\'s next?"\n'
              '"Hey Manish, mark it done"\n'
              '"Hey Manish, read my notes"\n'
              '"Hey Manish, stop listening"',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
