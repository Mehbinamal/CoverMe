import '../models/task_item.dart';
import '../models/teacher.dart';
import 'availability_service.dart';

class BatchAssignmentCandidate {
  final Teacher teacher;
  final bool isPreferred;

  const BatchAssignmentCandidate({
    required this.teacher,
    required this.isPreferred,
  });
}

class BatchAssignmentSuggestion {
  final TaskItem task;
  final List<BatchAssignmentCandidate> candidates;
  final int? recommendedTeacherId;

  const BatchAssignmentSuggestion({
    required this.task,
    required this.candidates,
    required this.recommendedTeacherId,
  });
}

class BatchAssignmentTask {
  final TaskItem task;
  final List<BatchAssignmentCandidate> candidates;

  const BatchAssignmentTask({required this.task, required this.candidates});
}

class BatchAssignmentService {
  final AvailabilityService _availabilityService = AvailabilityService();

  Future<List<BatchAssignmentSuggestion>> buildDailyDraft({
    required List<TaskItem> pendingTasks,
    required List<TaskItem> assignedTasks,
    required String date,
  }) async {
    final inputs = <BatchAssignmentTask>[];

    for (final item in pendingTasks) {
      final available = await _availabilityService.getAvailableTeachers(
        teacherId: item.task.teacherId,
        classroom: item.task.classroom,
        day: item.task.day,
        period: item.task.period,
        date: date,
      );

      inputs.add(
        BatchAssignmentTask(
          task: item,
          candidates: [
            ...available.$1.map(
              (teacher) =>
                  BatchAssignmentCandidate(teacher: teacher, isPreferred: true),
            ),
            ...available.$2.map(
              (teacher) => BatchAssignmentCandidate(
                teacher: teacher,
                isPreferred: false,
              ),
            ),
          ],
        ),
      );
    }

    final existingLoads = <int, int>{};
    for (final item in assignedTasks) {
      final teacherId = item.assignedTeacher?.id;
      if (teacherId != null) {
        existingLoads.update(teacherId, (load) => load + 1, ifAbsent: () => 1);
      }
    }

    return BatchAssignmentAlgorithm().build(
      inputs: inputs,
      initialLoads: existingLoads,
      fixedAssignments: assignedTasks,
    );
  }
}

class BatchAssignmentAlgorithm {
  List<BatchAssignmentSuggestion> build({
    required List<BatchAssignmentTask> inputs,
    Map<int, int> initialLoads = const {},
    List<TaskItem> fixedAssignments = const [],
  }) {
    final loads = Map<int, int>.from(initialLoads);
    final occupiedSlots = <(int, int)>{};
    final assignedClassrooms = <int, Map<int, String>>{};

    void addFixedAssignment(TaskItem item) {
      final teacherId = item.assignedTeacher?.id;
      if (teacherId == null) return;

      occupiedSlots.add((teacherId, item.task.period));
      (assignedClassrooms[teacherId] ??= {})[item.task.period] = item
          .task
          .classroom
          .toLowerCase();
    }

    for (final item in fixedAssignments) {
      addFixedAssignment(item);
    }

    final result = <BatchAssignmentTask, int?>{};
    final orderedInputs = [...inputs]
      ..sort((left, right) {
        final byCandidateCount = left.candidates.length.compareTo(
          right.candidates.length,
        );
        if (byCandidateCount != 0) return byCandidateCount;
        final byPeriod = left.task.task.period.compareTo(
          right.task.task.period,
        );
        if (byPeriod != 0) return byPeriod;
        return left.task.task.id!.compareTo(right.task.task.id!);
      });

    for (final input in orderedInputs) {
      final task = input.task.task;
      final eligible =
          input.candidates
              .where(
                (candidate) =>
                    candidate.teacher.id != task.teacherId &&
                    !occupiedSlots.contains((
                      candidate.teacher.id!,
                      task.period,
                    )),
              )
              .toList()
            ..sort((left, right) {
              final leftScore = _score(
                left,
                task.period,
                task.classroom,
                loads,
                assignedClassrooms,
              );
              final rightScore = _score(
                right,
                task.period,
                task.classroom,
                loads,
                assignedClassrooms,
              );
              final byScore = leftScore.compareTo(rightScore);
              if (byScore != 0) return byScore;
              return left.teacher.name.compareTo(right.teacher.name);
            });

      final selected = eligible.isEmpty ? null : eligible.first;
      final selectedId = selected?.teacher.id;
      result[input] = selectedId;

      if (selectedId != null) {
        loads.update(selectedId, (load) => load + 1, ifAbsent: () => 1);
        occupiedSlots.add((selectedId, task.period));
        (assignedClassrooms[selectedId] ??= {})[task.period] = task.classroom
            .toLowerCase();
      }
    }

    return [
      for (final input in inputs)
        BatchAssignmentSuggestion(
          task: input.task,
          candidates: input.candidates,
          recommendedTeacherId: result[input],
        ),
    ];
  }

  int _score(
    BatchAssignmentCandidate candidate,
    int period,
    String classroom,
    Map<int, int> loads,
    Map<int, Map<int, String>> assignedClassrooms,
  ) {
    final teacherId = candidate.teacher.id!;
    final loadPenalty = (loads[teacherId] ?? 0) * 10;
    final preferenceBonus = candidate.isPreferred ? 20 : 0;
    final normalizedClassroom = classroom.toLowerCase();
    final nearbyClassBonus =
        (assignedClassrooms[teacherId]?[period - 1] == normalizedClassroom
            ? 12
            : 0) +
        (assignedClassrooms[teacherId]?[period + 1] == normalizedClassroom
            ? 12
            : 0);

    return loadPenalty - preferenceBonus - nearbyClassBonus;
  }
}
