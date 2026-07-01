import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/notes_provider.dart';
import '../providers/reminders_provider.dart';

class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, required this.noteId, this.isNew = false});
  final String noteId;
  // True when this note doesn't exist in the database yet (just tapped "+").
  // No row is written until the user actually types something, so leaving
  // immediately without typing correctly results in no note being created.
  final bool isNew;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen>
    with WidgetsBindingObserver {
  late TextEditingController titleCtrl;
  late TextEditingController contentCtrl;
  late NotesController _controller;
  Timer? _debounce;
  bool _dirty = false;
  bool _everSaved = false; // becomes true once a row actually exists in the db
  bool _suppressAutosave = false;

  @override
  void initState() {
    super.initState();
    // Lets us catch the app being backgrounded/killed while this screen is
    // open and save immediately, instead of only relying on dispose() (which
    // the OS may not give Flutter time to call if the process is killed).
    WidgetsBinding.instance.addObserver(this);
    titleCtrl = TextEditingController();
    contentCtrl = TextEditingController();
    _controller = ref.read(notesControllerProvider);
    if (widget.isNew) {
      _everSaved = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final db = ref.read(dbProvider);
    final note = await (db.select(db.notes)..where((n) => n.id.equals(widget.noteId))).getSingleOrNull();
    if (note == null) return; // note was deleted elsewhere; nothing to load
    _everSaved = true;
    // Don't clobber anything the user already typed while this was loading,
    // and don't let programmatically setting .text below fire onChanged /
    // mark the note dirty when nothing was actually edited.
    if (!_dirty) {
      _suppressAutosave = true;
      titleCtrl.text = note.title;
      contentCtrl.text = note.content;
      _suppressAutosave = false;
    }
    if (mounted) setState(() {});
  }

  void _autosave() {
    if (_suppressAutosave) return;
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _flush);
  }

  bool get _hasContent => titleCtrl.text.trim().isNotEmpty || contentCtrl.text.trim().isNotEmpty;

  // Writes whatever is currently in the text fields to the database right
  // now (instead of waiting for the debounce timer). Called on every exit
  // path so nothing typed is ever lost. Uses upsert so it always succeeds
  // whether or not a row was created yet — a plain UPDATE would silently
  // save nothing if the row didn't already exist.
  Future<void> _flush() async {
    _debounce?.cancel();
    if (!_dirty) return;
    _dirty = false;
    if (!_hasContent) {
      // Never save a completely empty note.
      return;
    }
    await _controller.upsert(widget.noteId, title: titleCtrl.text, content: contentCtrl.text);
    _everSaved = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flush();
    titleCtrl.dispose();
    contentCtrl.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  // Small popup with basic options shown whenever the user tries to leave
  // the note (back arrow or system back gesture), instead of leaving
  // silently. Returns true once it's safe to actually pop the screen.
  Future<bool> _confirmLeave() async {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 60, vertical: 24),
        title: const Text('Note'),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    switch (action) {
      case 'save':
        await _flush();
        _toast(_everSaved ? 'Note saved' : 'Note was empty, nothing saved');
        return true;
      case 'delete':
        _debounce?.cancel();
        _dirty = false;
        if (_everSaved) {
          await _controller.softDelete(widget.noteId);
          _toast('Note deleted');
        } else {
          _toast('Discarded');
        }
        return true;
      case 'cancel':
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _confirmLeave();
        if (shouldPop && mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () async {
              final shouldPop = await _confirmLeave();
              if (shouldPop && mounted) Navigator.of(context).pop();
            },
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.archive_outlined),
              onPressed: () async {
                await _flush();
                if (_everSaved) {
                  await _controller.toggleArchive(widget.noteId, true);
                  _toast('Note archived');
                  if (mounted) Navigator.pop(context);
                } else {
                  _toast('Note was empty, nothing to archive');
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                _debounce?.cancel();
                _dirty = false;
                if (_everSaved) {
                  await _controller.softDelete(widget.noteId);
                  _toast('Note deleted');
                } else {
                  _toast('Discarded');
                }
                if (mounted) Navigator.pop(context);
              },
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              TextField(
                controller: titleCtrl,
                onChanged: (_) => _autosave(),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                decoration: const InputDecoration(hintText: 'Title', border: InputBorder.none),
              ),
              Expanded(
                child: TextField(
                  controller: contentCtrl,
                  onChanged: (_) => _autosave(),
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(hintText: 'Note', border: InputBorder.none),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
