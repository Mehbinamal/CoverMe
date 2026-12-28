import '../core/database/database_helper.dart';
import 'package:sqflite/sqflite.dart';
import '../models/task.dart';
import '../core/constants/task_status.dart';
import '../core/constants/app_constants.dart';

class TaskRepository {
  Future<List<Task>> getPendingTasks({required String date}) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "task",
      where: "status=? AND date=?",
      whereArgs: [TaskStatus.pending, date],
      orderBy: "period",
    );

    return result.map(Task.fromMap).toList();
  }

  Future<List<Task>> getTasksForDateAndPeriod({
    required String date,
    required int period,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "task",
      where: "date=? AND period=?",
      whereArgs: [date, period],
      orderBy: "period",
    );

    return result.map(Task.fromMap).toList();
  }

  Future<void> assignTeacher({
    required int taskId,
    required int teacherId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.update(
      "task",
      {"assignedTeacherId": teacherId, "status": "ASSIGNED"},
      where: "id=?",
      whereArgs: [taskId],
    );
  }

  Future<void> acceptDailyAssignments({
    required String date,
    required Map<int, int> assignments,
  }) async {
    if (assignments.isEmpty) {
      throw StateError("Choose at least one substitute before accepting.");
    }

    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final selectedSlots = <(int, int)>{};
      final selectedTasks =
          <({int taskId, int teacherId, int day, int period})>[];

      for (final assignment in assignments.entries) {
        final taskRows = await txn.query(
          "task",
          where: "id=? AND date=? AND status=?",
          whereArgs: [assignment.key, date, TaskStatus.pending],
          limit: 1,
        );
        if (taskRows.isEmpty) {
          throw StateError(
            "A task in this draft has changed. Reload the plan and try again.",
          );
        }

        final task = Task.fromMap(taskRows.first);
        final teacherId = assignment.value;
        if (teacherId == task.teacherId) {
          throw StateError("A teacher cannot cover their own absent lesson.");
        }
        if (!selectedSlots.add((teacherId, task.period))) {
          throw StateError(
            "A teacher cannot cover two tasks in the same period.",
          );
        }

        final teacherRows = await txn.query(
          "teacher",
          columns: ["id", "name"],
          where: "id=?",
          whereArgs: [teacherId],
          limit: 1,
        );
        if (teacherRows.isEmpty ||
            teacherRows.first["name"] == AppConstants.hmCode) {
          throw StateError("The selected substitute is not available.");
        }

        final leaveRows = await txn.query(
          "leave_table",
          columns: ["id"],
          where: "teacherId=? AND date=?",
          whereArgs: [teacherId, date],
          limit: 1,
        );
        final timetableRows = await txn.query(
          "timetable",
          columns: ["id"],
          where: "teacherId=? AND day=? AND period=?",
          whereArgs: [teacherId, task.day, task.period],
          limit: 1,
        );
        final assignedRows = await txn.query(
          "task",
          columns: ["id"],
          where: "assignedTeacherId=? AND date=? AND period=? AND status=?",
          whereArgs: [teacherId, date, task.period, TaskStatus.assigned],
          limit: 1,
        );

        if (leaveRows.isNotEmpty ||
            timetableRows.isNotEmpty ||
            assignedRows.isNotEmpty) {
          throw StateError(
            "A selected substitute is no longer available. Reload the plan.",
          );
        }

        selectedTasks.add((
          taskId: task.id!,
          teacherId: teacherId,
          day: task.day,
          period: task.period,
        ));
      }

      for (final assignment in selectedTasks) {
        final updated = await txn.update(
          "task",
          {
            "assignedTeacherId": assignment.teacherId,
            "status": TaskStatus.assigned,
          },
          where: "id=? AND date=? AND status=?",
          whereArgs: [assignment.taskId, date, TaskStatus.pending],
        );
        if (updated != 1) {
          throw StateError(
            "A task changed while accepting the plan. No assignments were saved.",
          );
        }
      }
    });
  }

  Future<List<Task>> getAssignedTasks({required String date}) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "task",

      where: "status=? AND date=?",

      whereArgs: [TaskStatus.assigned, date],

      orderBy: "period",
    );

    return result.map(Task.fromMap).toList();
  }

  Future<void> createTask(Task task) async {
    final db = await DatabaseHelper.instance.database;

    await db.insert(
      "task",
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<int> pendingCount() async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.rawQuery(
      """

        SELECT COUNT(*)

        FROM task

        WHERE status=?

        """,
      [TaskStatus.pending],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> deleteTasksForLeave({
    required int teacherId,
    required String date,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.delete(
      "task",
      where: "teacherId=? AND date=?",
      whereArgs: [teacherId, date],
    );
  }

  Future<bool> isTeacherAssigned({
    required int teacherId,
    required String date,
    required int period,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "task",
      where: "assignedTeacherId=? AND date=? AND period=?",
      whereArgs: [teacherId, date, period],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  Future<void> unassignTask(int taskId) async {
    final db = await DatabaseHelper.instance.database;

    await db.update(
      "task",
      {"assignedTeacherId": null, "status": TaskStatus.pending},
      where: "id=?",
      whereArgs: [taskId],
    );
  }

  Future<void> deleteOldTasks() async {
    final db = await DatabaseHelper.instance.database;

    final today = DateTime.now().toIso8601String().split('T').first;

    await db.delete("task", where: "date < ?", whereArgs: [today]);
  }

  Future<void> deleteTasksForDate(String date) async {
    final db = await DatabaseHelper.instance.database;

    await db.delete("task", where: "date = ?", whereArgs: [date]);
  }

  Future<void> unassignTasksForTeacherOnDate({
    required int teacherId,
    required String date,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.update(
      "task",
      {"assignedTeacherId": null, "status": TaskStatus.pending},
      where: "assignedTeacherId=? AND date=? AND status=?",
      whereArgs: [teacherId, date, TaskStatus.assigned],
    );
  }

  Future<void> deleteAllTasks() async {
    final db = await DatabaseHelper.instance.database;

    await db.delete("task");
  }
}
