import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';
import '../db/app_db.dart';
import '../services/notification_service.dart';

final dbProvider = Provider<AppDb>((ref) => AppDb.instance());

final activeRemindersProvider = StreamProvider<List<Reminder>>((ref) {
  return ref.watch(dbProvider).watchActiveReminders();
});

final notesProvider = StreamProvider.family<List<Note>, String?>((ref, folder) {
  return ref.watch(dbProvider).watchNotes(folder: folder);
});

class RemindersController {
  RemindersController(this.db);
  final AppDb db;
  final _uuid = const Uuid();

  Future<void> add({
    required String title,
    required DateTime when,
    String repeat = 'none',
    int priority = 0,
    String? label,
    bool vibrate = true,
  }) async {
    final id = _uuid.v4();
    await db.into(db.reminders).insert(RemindersCompanion.insert(
          id: id,
          title: title,
          dueAt: when,
          repeat: Value(repeat),
          priority: Value(priority),
          label: Value(label),
          vibrate: Value(vibrate),
        ));
    await NotificationService().scheduleReminder(
      id: id,
      title: title,
      when: when,
      vibrate: vibrate,
    );
  }

  Future<void> complete(String id) async {
    await (db.update(db.reminders)..where((r) => r.id.equals(id)))
        .write(const RemindersCompanion(completed: Value(true)));
    await NotificationService().cancel(id);
  }

  Future<void> delete(String id) async {
    await (db.delete(db.reminders)..where((r) => r.id.equals(id))).go();
    await NotificationService().cancel(id);
  }

  Future<void> snooze(String id, Duration by) async {
    final r = await (db.select(db.reminders)..where((t) => t.id.equals(id))).getSingle();
    final newTime = DateTime.now().add(by);
    await (db.update(db.reminders)..where((t) => t.id.equals(id)))
        .write(RemindersCompanion(dueAt: Value(newTime)));
    await NotificationService().scheduleReminder(id: id, title: r.title, when: newTime, vibrate: r.vibrate);
  }
}

final remindersControllerProvider = Provider<RemindersController>((ref) {
  return RemindersController(ref.watch(dbProvider));
});
