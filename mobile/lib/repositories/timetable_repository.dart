import '../core/database/database_helper.dart';
import '../models/timetable.dart';
import 'package:sqflite/sqflite.dart';
import 'teacher_repository.dart';

class TimetableRepository {
  Future<void> insert(Timetable timetable) async {
    final db = await DatabaseHelper.instance.database;

    await db.insert(
      "timetable",
      timetable.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<Timetable?> getClassroomConflict(Timetable timetable) async {
    final db = await DatabaseHelper.instance.database;
    final whereArgs = <Object?>[
      timetable.classroom,
      timetable.day,
      timetable.period,
    ];
    var where = "classroom=? COLLATE NOCASE AND day=? AND period=?";

    if (timetable.id != null) {
      where += " AND id != ?";
      whereArgs.add(timetable.id);
    }

    final result = await db.query(
      "timetable",
      where: where,
      whereArgs: whereArgs,
      limit: 1,
    );

    return result.isEmpty ? null : Timetable.fromMap(result.first);
  }

  Future<List<({int day, int period})>> getAvailableMoveSlots(
    Timetable timetable, {
    int? excludingTimetableId,
    required int targetDay,
    required int targetPeriod,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final excludedIds = <int>[?timetable.id, ?excludingTimetableId];
    final exclusion = excludedIds.isEmpty
        ? ""
        : " AND id NOT IN (${List.filled(excludedIds.length, '?').join(',')})";

    final teacherEntries = await db.query(
      "timetable",
      columns: ["day", "period"],
      where: "teacherId=?$exclusion",
      whereArgs: [timetable.teacherId, ...excludedIds],
    );
    final classroomEntries = await db.query(
      "timetable",
      columns: ["day", "period"],
      where: "classroom=? COLLATE NOCASE$exclusion",
      whereArgs: [timetable.classroom, ...excludedIds],
    );

    final teacherSlots = teacherEntries
        .map(
          (entry) => (day: entry["day"] as int, period: entry["period"] as int),
        )
        .toSet();
    final classroomSlots = classroomEntries
        .map(
          (entry) => (day: entry["day"] as int, period: entry["period"] as int),
        )
        .toSet();

    return [
      for (var day = 1; day <= 5; day++)
        for (var period = 1; period <= 7; period++)
          if (!(day == targetDay && period == targetPeriod) &&
              !teacherSlots.contains((day: day, period: period)) &&
              !classroomSlots.contains((day: day, period: period)))
            (day: day, period: period),
    ];
  }

  Future<void> saveLesson(
    Timetable timetable, {
    bool replaceClassroomConflict = false,
    ({int day, int period})? moveClassroomConflictTo,
    int? expectedClassroomConflictId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final teacherWhereArgs = <Object?>[
        timetable.teacherId,
        timetable.day,
        timetable.period,
      ];
      var teacherWhere = "teacherId=? AND day=? AND period=?";
      if (timetable.id != null) {
        teacherWhere += " AND id != ?";
        teacherWhereArgs.add(timetable.id);
      }

      final teacherConflict = await txn.query(
        "timetable",
        columns: ["id"],
        where: teacherWhere,
        whereArgs: teacherWhereArgs,
        limit: 1,
      );
      if (teacherConflict.isNotEmpty) {
        throw StateError("This teacher already has a lesson in that period.");
      }

      final classroomWhereArgs = <Object?>[
        timetable.classroom,
        timetable.day,
        timetable.period,
      ];
      var classroomWhere = "classroom=? COLLATE NOCASE AND day=? AND period=?";
      if (timetable.id != null) {
        classroomWhere += " AND id != ?";
        classroomWhereArgs.add(timetable.id);
      }

      final classroomConflict = await txn.query(
        "timetable",
        where: classroomWhere,
        whereArgs: classroomWhereArgs,
        limit: 1,
      );
      if (classroomConflict.isNotEmpty) {
        final conflictingId = classroomConflict.first["id"] as int;
        if (expectedClassroomConflictId != null &&
            conflictingId != expectedClassroomConflictId) {
          throw StateError(
            "The classroom booking changed. Review the conflict and try again.",
          );
        }

        if (replaceClassroomConflict) {
          await txn.delete(
            "timetable",
            where: "id=?",
            whereArgs: [conflictingId],
          );
        } else if (moveClassroomConflictTo != null) {
          final conflictingLesson = Timetable.fromMap(classroomConflict.first);
          final moveTarget = moveClassroomConflictTo;

          if (moveTarget.day == timetable.day &&
              moveTarget.period == timetable.period) {
            throw StateError(
              "The other lesson cannot be moved into the slot being edited.",
            );
          }

          final moveExclusions = <int>[conflictingId, ?timetable.id];
          final moveExclusion = moveExclusions.isEmpty
              ? ""
              : " AND id NOT IN (${List.filled(moveExclusions.length, '?').join(',')})";
          final occupiedTeacherSlot = await txn.query(
            "timetable",
            columns: ["id"],
            where: "teacherId=? AND day=? AND period=?$moveExclusion",
            whereArgs: [
              conflictingLesson.teacherId,
              moveTarget.day,
              moveTarget.period,
              ...moveExclusions,
            ],
            limit: 1,
          );
          final occupiedClassroomSlot = await txn.query(
            "timetable",
            columns: ["id"],
            where:
                "classroom=? COLLATE NOCASE AND day=? AND period=?$moveExclusion",
            whereArgs: [
              conflictingLesson.classroom,
              moveTarget.day,
              moveTarget.period,
              ...moveExclusions,
            ],
            limit: 1,
          );

          if (occupiedTeacherSlot.isNotEmpty ||
              occupiedClassroomSlot.isNotEmpty) {
            throw StateError(
              "The selected time is no longer available for that lesson.",
            );
          }

          await txn.update(
            "timetable",
            {"day": moveTarget.day, "period": moveTarget.period},
            where: "id=?",
            whereArgs: [conflictingId],
          );
        } else {
          throw StateError(
            "That classroom is already booked in the selected period.",
          );
        }
      }

      if (timetable.id == null) {
        await txn.insert("timetable", timetable.toMap());
      } else {
        final updated = await txn.update(
          "timetable",
          timetable.toMap()..remove("id"),
          where: "id=?",
          whereArgs: [timetable.id],
        );
        if (updated == 0) {
          throw StateError("This timetable entry no longer exists.");
        }
      }
    });
  }

  Future<void> deleteLesson(int id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete("timetable", where: "id=?", whereArgs: [id]);
  }

  Future<List<Timetable>> teacherTimetable(int teacherId) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "timetable",
      where: "teacherId=?",
      whereArgs: [teacherId],
      orderBy: "day,period",
    );

    return result.map(Timetable.fromMap).toList();
  }

  Future<List<Timetable>> getByDay(int day) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "timetable",
      where: "day=?",
      whereArgs: [day],
      orderBy: "period",
    );

    return result.map(Timetable.fromMap).toList();
  }

  Future<List<Timetable>> getByDayAndPeriod(int day, int period) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "timetable",
      where: "day=? AND period=?",
      whereArgs: [day, period],
    );

    return result.map(Timetable.fromMap).toList();
  }

  Future<Timetable?> getTeacherPeriod(
    int teacherId,
    int day,
    int period,
  ) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "timetable",
      where: "teacherId=? AND day=? AND period=?",
      whereArgs: [teacherId, day, period],
    );

    if (result.isEmpty) return null;

    return Timetable.fromMap(result.first);
  }

  Future<bool> teachesClass(int teacherId, String classroom) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "timetable",
      where: "teacherId=? AND classroom=?",
      whereArgs: [teacherId, classroom],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  Future<List<Timetable>> getTeacherDayTimetable(int teacherId, int day) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      "timetable",
      where: "teacherId=? AND day=?",
      whereArgs: [teacherId, day],
      orderBy: "period",
    );

    return result.map(Timetable.fromMap).toList();
  }

  Future<List<Timetable>> getTodayHM(int day) async {
    final hm = await TeacherRepository().getHM();

    if (hm == null) {
      return [];
    }

    return teacherTimetable(hm.id!);
  }

  Future<List<Timetable?>> getCompleteTeacherDay(int teacherId, int day) async {
    final timetable = await teacherTimetable(teacherId);

    final Map<int, Timetable> periodMap = {};

    for (final entry in timetable) {
      if (entry.day == day) {
        periodMap[entry.period] = entry;
      }
    }

    return List.generate(7, (index) => periodMap[index + 1]);
  }
}
