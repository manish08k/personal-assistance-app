import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../db/app_db.dart';
import '../providers/reminders_provider.dart';

/// A dedicated "listen" page for notes: turns each note's text into speech
/// so the user can have their notes read aloud instead of reading them,
/// with simple play / pause / skip controls — like flipping to an audio
/// version of the notes page.
class NotesListenScreen extends ConsumerStatefulWidget {
  const NotesListenScreen({super.key});

  @override
  ConsumerState<NotesListenScreen> createState() => _NotesListenScreenState();
}

class _NotesListenScreenState extends ConsumerState<NotesListenScreen> {
  final FlutterTts _tts = FlutterTts();
  String? _playingNoteId;
  bool _paused = false;
  String _currentText = '';
  int _pauseIndex = 0;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    // Required for pause()/resume to behave correctly and for awaits below
    // to actually wait until the audio finishes instead of returning early.
    await _tts.awaitSpeakCompletion(true);
    _tts.setStartHandler(() {
      if (mounted) setState(() => _paused = false);
    });
    _tts.setCompletionHandler(() {
      if (mounted) setState(() {
        _playingNoteId = null;
        _paused = false;
        _pauseIndex = 0;
      });
    });
    _tts.setPauseHandler(() {
      if (mounted) setState(() => _paused = true);
    });
    _tts.setContinueHandler(() {
      if (mounted) setState(() => _paused = false);
    });
    _tts.setErrorHandler((msg) {
      if (mounted) setState(() {
        _playingNoteId = null;
        _paused = false;
        _pauseIndex = 0;
      });
    });
    _tts.setProgressHandler((text, start, end, word) {
      _pauseIndex = start;
    });
  }

  Future<void> _play(Note note) async {
    if (_playingNoteId == note.id && !_paused) {
      // Already playing this note: treat tap as pause.
      await _tts.pause();
      setState(() => _paused = true);
      return;
    }
    if (_playingNoteId == note.id && _paused) {
      // Resume from where playback left off rather than restarting the
      // whole note from the beginning.
      final remaining = (_pauseIndex > 0 && _pauseIndex < _currentText.length)
          ? _currentText.substring(_pauseIndex)
          : _currentText;
      setState(() => _paused = false);
      await _tts.speak(remaining);
      return;
    }
    await _tts.stop();
    _currentText = _speechFor(note);
    _pauseIndex = 0;
    setState(() {
      _playingNoteId = note.id;
      _paused = false;
    });
    await _tts.speak(_currentText);
  }

  String _speechFor(Note note) {
    final title = note.title.trim().isEmpty ? 'Untitled note' : note.title.trim();
    final content = note.content.trim().isEmpty ? 'This note is empty.' : note.content.trim();
    return '$title. $content';
  }

  Future<void> _stop() async {
    await _tts.stop();
    setState(() {
      _playingNoteId = null;
      _paused = false;
      _pauseIndex = 0;
    });
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notesAsync = ref.watch(notesProvider(null));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Listen to Notes'),
        actions: [
          if (_playingNoteId != null)
            IconButton(icon: const Icon(Icons.stop), tooltip: 'Stop', onPressed: _stop),
        ],
      ),
      body: notesAsync.when(
        data: (notes) {
          if (notes.isEmpty) {
            return const Center(
              child: Text('No notes to read yet', style: TextStyle(color: Colors.grey)),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: notes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final n = notes[i];
              final playingThis = _playingNoteId == n.id;
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: playingThis
                      ? Theme.of(context).colorScheme.primaryContainer
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(playingThis && !_paused ? Icons.pause_circle_filled : Icons.play_circle_fill),
                      iconSize: 34,
                      onPressed: () => _play(n),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.title.isEmpty ? 'Untitled' : n.title,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            n.content.isEmpty ? '(empty note)' : n.content,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}
