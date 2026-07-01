import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../db/app_db.dart';
import 'reminders_provider.dart';

class NotesController {
  NotesController(this.db);
  final AppDb db;
  final _uuid = const Uuid();

  String newId() => _uuid.v4();

  Future<String> create({String title = '', String content = '', String type = 'text'}) async {
    final id = _uuid.v4();
    await db.into(db.notes).insert(NotesCompanion.insert(
          id: id,
          title: title,
          content: content,
          type: Value(type),
        ));
    return id;
  }

  // Insert-or-update in a single statement. Unlike update(), which runs a
  // SQL UPDATE ... WHERE id = ? and silently affects 0 rows (i.e. saves
  // nothing, with no error) if that row doesn't already exist, this always
  // persists the note whether or not it was created yet. This is what the
  // editor calls on every save, so a note can never fail to save just
  // because its initial row wasn't inserted first.
  Future<void> upsert(String id, {required String title, required String content, String type = 'text'}) async {
    await db.into(db.notes).insertOnConflictUpdate(NotesCompanion.insert(
          id: id,
          title: title,
          content: content,
          type: Value(type),
          lastEdited: Value(DateTime.now()),
        ));
  }

  Future<void> update(String id, {String? title, String? content}) async {
    await (db.update(db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        title: title != null ? Value(title) : const Value.absent(),
        content: content != null ? Value(content) : const Value.absent(),
        lastEdited: Value(DateTime.now()),
      ),
    );
  }

  Future<void> togglePin(String id, bool pinned) =>
      (db.update(db.notes)..where((n) => n.id.equals(id)))
          .write(NotesCompanion(pinned: Value(pinned)));

  Future<void> toggleArchive(String id, bool archived) =>
      (db.update(db.notes)..where((n) => n.id.equals(id)))
          .write(NotesCompanion(archived: Value(archived)));

  Future<void> toggleFavorite(String id, bool fav) =>
      (db.update(db.notes)..where((n) => n.id.equals(id)))
          .write(NotesCompanion(favorite: Value(fav)));

  Future<void> softDelete(String id) =>
      (db.update(db.notes)..where((n) => n.id.equals(id)))
          .write(const NotesCompanion(deleted: Value(true)));

  Future<void> restore(String id) =>
      (db.update(db.notes)..where((n) => n.id.equals(id)))
          .write(const NotesCompanion(deleted: Value(false)));
}

final notesControllerProvider = Provider<NotesController>((ref) {
  return NotesController(ref.watch(dbProvider));
});
