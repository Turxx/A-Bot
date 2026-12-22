import 'package:drift/drift.dart';

part 'database.g.dart';

/// To-do items.
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get doneAt => dateTime().nullable()();
}

/// Timed reminders. [taskId] links to a task when there is one.
class Reminders extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get taskId =>
      integer().nullable().references(Tasks, #id, onDelete: KeyAction.setNull)();
  TextColumn get title => text()();
  DateTimeColumn get fireAt => dateTime()();
  BoolColumn get fired => boolean().withDefault(const Constant(false))();
}

/// Activity log: every action the gate saw, with its decision.
class ActionLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get time => dateTime()();
  TextColumn get action => text()();
  TextColumn get decision => text()();
  TextColumn get detail => text()();
}

@DriftDatabase(tables: [Tasks, Reminders, ActionLogs])
class CompanionDb extends _$CompanionDb {
  CompanionDb(super.e);

  @override
  int get schemaVersion => 1;

  Future<int> addTask(String title) {
    return into(tasks).insert(TasksCompanion.insert(
      title: title,
      createdAt: DateTime.now(),
    ));
  }

  Future<int> addReminder(String title, DateTime fireAt, {int? taskId}) {
    return into(reminders).insert(RemindersCompanion.insert(
      title: title,
      fireAt: fireAt,
      taskId: Value(taskId),
    ));
  }

  Future<List<Task>> openTasks() {
    return (select(tasks)
          ..where((t) => t.done.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<List<Task>> completedTasks({int limit = 50}) {
    return (select(tasks)
          ..where((t) => t.done.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.doneAt)])
          ..limit(limit))
        .get();
  }

  Future<List<Reminder>> dueReminders() {
    return (select(reminders)
          ..where((r) => r.fired.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.fireAt)]))
        .get();
  }

  Future<List<ActionLog>> recentLog({int limit = 100}) {
    return (select(actionLogs)
          ..orderBy([(t) => OrderingTerm.desc(t.time)])
          ..limit(limit))
        .get();
  }
}
