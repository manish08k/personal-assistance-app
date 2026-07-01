import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/notes_provider.dart';
import '../providers/reminders_provider.dart';
import 'note_editor_screen.dart';
import 'notes_listen_screen.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(notesProvider(null));
    final controller = ref.watch(notesControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notes'), actions: [
        IconButton(
          icon: const Icon(Icons.headphones),
          tooltip: 'Read notes aloud',
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const NotesListenScreen())),
        ),
        IconButton(icon: const Icon(Icons.search), onPressed: () {}),
      ]),
      body: notesAsync.when(
        data: (notes) {
          if (notes.isEmpty) {
            return const Center(child: Text('No notes yet', style: TextStyle(color: Colors.grey)));
          }
          return GridView.builder(
            padding: const EdgeInsets.all(10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.9,
            ),
            itemCount: notes.length,
            itemBuilder: (context, i) {
              final n = notes[i];
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorScreen(noteId: n.id))),
                onLongPress: () => controller.togglePin(n.id, !n.pinned),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (n.pinned) const Icon(Icons.push_pin, size: 14),
                          Expanded(
                            child: Text(n.title.isEmpty ? 'Untitled' : n.title,
                                maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Text(n.content, maxLines: 5, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ),
                      Text(DateFormat('MMM d').format(n.lastEdited),
                          style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // Don't write a blank row to the database yet — generate the id
          // locally and let the editor create it only once the user
          // actually types something. This is also what makes "go straight
          // back without typing" correctly leave no empty note behind.
          final id = controller.newId();
          Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorScreen(noteId: id, isNew: true)));
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
