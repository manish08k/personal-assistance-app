import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

part 'app_db.g.dart';

class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  // Named `dueAt` (not `dateTime`) because a column getter can't share its
  // name with the inherited `Table.dateTime()` column-builder method.
  DateTimeColumn get dueAt => dateTime()();
  TextColumn get repeat => text().withDefault(const Constant('none'))();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  TextColumn get label => text().nullable()();
  TextColumn get alarmTone => text().nullable()();
  BoolColumn get vibrate => boolean().withDefault(const Constant(true))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get content => text()();
  TextColumn get type => text().withDefault(const Constant('text'))(); // text|checklist
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  TextColumn get folder => text().nullable()();
  TextColumn get tags => text().nullable()(); // comma separated
  DateTimeColumn get lastEdited => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Reminders, Notes])
class AppDb extends _$AppDb {
  AppDb() : super(_open());

  static AppDb? _instance;
  factory AppDb.instance() => _instance ??= AppDb();

  @override
  int get schemaVersion => 1;

  Stream<List<Reminder>> watchActiveReminders() =>
      (select(reminders)..where((r) => r.completed.equals(false))
        ..orderBy([(r) => OrderingTerm.asc(r.dueAt)])).watch();

  Stream<List<Note>> watchNotes({String? folder, bool archived = false}) =>
      (select(notes)
            ..where((n) => n.deleted.equals(false) & n.archived.equals(archived))
            ..orderBy([
              (n) => OrderingTerm.desc(n.pinned),
              (n) => OrderingTerm.desc(n.lastEdited),
            ]))
          .watch();
}

LazyDatabase _open() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'app.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
