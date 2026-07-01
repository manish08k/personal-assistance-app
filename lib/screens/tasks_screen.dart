import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/reminders_provider.dart';
import '../widgets/reminder_card.dart';
import 'add_reminder_sheet.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remindersAsync = ref.watch(activeRemindersProvider);
    final controller = ref.watch(remindersControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () {}),
          IconButton(icon: const Icon(Icons.filter_list), onPressed: () {}),
          IconButton(icon: const Icon(Icons.settings), onPressed: () => Navigator.pushNamed(context, '/settings')),
        ],
      ),
      body: remindersAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('No reminders yet', style: TextStyle(color: Colors.grey)));
          }
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) {
              final r = items[i];
              return ReminderCard(
                reminder: r,
                onComplete: () => controller.complete(r.id),
                onDelete: () => controller.delete(r.id),
                onEdit: () => showAddReminderSheet(context, ref, existing: r),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddReminderSheet(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }
}
