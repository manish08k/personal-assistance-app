import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../db/app_db.dart';
import '../providers/reminders_provider.dart';

Future<void> showAddReminderSheet(BuildContext context, WidgetRef ref, {Reminder? existing}) {
  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  DateTime when = existing?.dueAt ?? DateTime.now().add(const Duration(minutes: 30));
  String repeat = existing?.repeat ?? 'none';

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.only(
          left: 20, right: 20, top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: StatefulBuilder(
          builder: (ctx, setState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(existing == null ? 'New Reminder' : 'Edit Reminder',
                    style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Title', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text('${when.month}/${when.day}/${when.year}'),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: when,
                            firstDate: DateTime.now(),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() => when = DateTime(picked.year, picked.month, picked.day, when.hour, when.minute));
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(TimeOfDay.fromDateTime(when).format(ctx)),
                        onPressed: () async {
                          final picked = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(when));
                          if (picked != null) {
                            setState(() => when = DateTime(when.year, when.month, when.day, picked.hour, picked.minute));
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: repeat,
                  decoration: const InputDecoration(labelText: 'Repeat', border: OutlineInputBorder()),
                  items: const ['none', 'daily', 'weekly', 'monthly']
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) => setState(() => repeat = v ?? 'none'),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (titleCtrl.text.trim().isEmpty) return;
                      ref.read(remindersControllerProvider).add(
                            title: titleCtrl.text.trim(),
                            when: when,
                            repeat: repeat,
                          );
                      Navigator.pop(ctx);
                    },
                    child: const Text('Save'),
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}
