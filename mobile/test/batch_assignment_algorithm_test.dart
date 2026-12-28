import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/task.dart';
import 'package:mobile/models/task_item.dart';
import 'package:mobile/models/teacher.dart';
import 'package:mobile/services/batch_assignment_service.dart';

void main() {
  final algorithm = BatchAssignmentAlgorithm();

  test('does not assign one substitute to two tasks in the same period', () {
    final sharedTeacher = Teacher(id: 20, name: 'Alex');
    final input = [
      _input(1, 1, [
        BatchAssignmentCandidate(teacher: sharedTeacher, isPreferred: false),
      ]),
      _input(2, 1, [
        BatchAssignmentCandidate(teacher: sharedTeacher, isPreferred: false),
      ]),
    ];

    final draft = algorithm.build(inputs: input);

    expect(draft[0].recommendedTeacherId, 20);
    expect(draft[1].recommendedTeacherId, isNull);
  });

  test('prefers a teacher familiar with the class when workload is equal', () {
    final preferred = Teacher(id: 20, name: 'Alex');
    final other = Teacher(id: 30, name: 'Blair');
    final input = [
      _input(1, 1, [
        BatchAssignmentCandidate(teacher: other, isPreferred: false),
        BatchAssignmentCandidate(teacher: preferred, isPreferred: true),
      ]),
    ];

    final draft = algorithm.build(inputs: input);

    expect(draft.single.recommendedTeacherId, 20);
  });

  test('groups consecutive same-class lessons when workload is close', () {
    final groupedTeacher = Teacher(id: 20, name: 'Alex');
    final otherTeacher = Teacher(id: 30, name: 'Blair');
    final fixedTask = _taskItem(5, 2, classroom: '10A');
    final input = [
      _input(1, 1, [
        BatchAssignmentCandidate(teacher: groupedTeacher, isPreferred: false),
        BatchAssignmentCandidate(teacher: otherTeacher, isPreferred: false),
      ], classroom: '10A'),
    ];

    final draft = algorithm.build(
      inputs: input,
      initialLoads: const {20: 1},
      fixedAssignments: [
        TaskItem(
          task: fixedTask.task,
          absentTeacher: fixedTask.absentTeacher,
          assignedTeacher: groupedTeacher,
        ),
      ],
    );

    expect(draft.single.recommendedTeacherId, 20);
  });

  test('plans tasks with fewer candidates before flexible tasks', () {
    final onlyOption = Teacher(id: 20, name: 'Alex');
    final alternative = Teacher(id: 30, name: 'Blair');
    final flexibleTask = _input(1, 1, [
      BatchAssignmentCandidate(teacher: onlyOption, isPreferred: false),
      BatchAssignmentCandidate(teacher: alternative, isPreferred: false),
    ]);
    final constrainedTask = _input(2, 1, [
      BatchAssignmentCandidate(teacher: onlyOption, isPreferred: false),
    ]);

    final draft = algorithm.build(inputs: [flexibleTask, constrainedTask]);

    expect(draft[0].recommendedTeacherId, 30);
    expect(draft[1].recommendedTeacherId, 20);
  });
}

BatchAssignmentTask _input(
  int id,
  int period,
  List<BatchAssignmentCandidate> candidates, {
  String classroom = '10A',
}) {
  return BatchAssignmentTask(
    task: _taskItem(id, period, classroom: classroom),
    candidates: candidates,
  );
}

TaskItem _taskItem(int id, int period, {String classroom = '10A'}) {
  return TaskItem(
    task: Task(
      id: id,
      teacherId: id + 100,
      day: 1,
      date: '2026-12-28',
      period: period,
      classroom: classroom,
      subject: 'Math',
      status: 'PENDING',
    ),
    absentTeacher: Teacher(id: id + 100, name: 'Absent $id'),
  );
}
