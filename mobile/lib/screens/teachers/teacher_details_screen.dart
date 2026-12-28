import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/teacher.dart';
import '../../models/timetable.dart';
import '../../providers/teacher_details_provider.dart';
import '../../repositories/teacher_repository.dart';
import '../../repositories/timetable_repository.dart';
import '../../widgets/day_timetable_card.dart';

class TeacherDetailsScreen extends StatefulWidget {
  final Teacher teacher;

  const TeacherDetailsScreen({super.key, required this.teacher});

  @override
  State<TeacherDetailsScreen> createState() => _TeacherDetailsScreenState();
}

class _TeacherDetailsScreenState extends State<TeacherDetailsScreen> {
  static const _dayNames = [
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday",
  ];

  final _timetableRepository = TimetableRepository();
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TeacherDetailsProvider>().loadTeacher(widget.teacher);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TeacherDetailsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.teacher.name),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _isEditing = !_isEditing),
            icon: Icon(_isEditing ? Icons.check : Icons.edit_outlined),
            label: Text(_isEditing ? "Done" : "Edit"),
          ),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                if (_isEditing)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      "Tap a period to add or edit a lesson. Tap Done when finished.",
                    ),
                  ),
                for (var index = 0; index < _dayNames.length; index++)
                  DayTimetableCard(
                    dayName: _dayNames[index],
                    timetable: provider.weeklyTimetable[index + 1]!,
                    onPeriodTap: _isEditing
                        ? (period, entry) =>
                              _editPeriod(index + 1, period, entry)
                        : null,
                  ),
              ],
            ),
    );
  }

  Future<void> _editPeriod(int day, int period, Timetable? entry) async {
    final result = await _showLessonEditor(day, period, entry);
    if (!mounted || result == null) return;

    try {
      if (result.delete) {
        final shouldDelete = await _confirmDelete();
        if (!mounted || !shouldDelete) return;
        await _timetableRepository.deleteLesson(entry!.id!);
        await _reloadTimetable();
        _showMessage("Lesson removed.");
        return;
      }

      final lesson = result.lesson!;
      final classroomConflict = await _timetableRepository.getClassroomConflict(
        lesson,
      );
      var replaceConflict = false;
      ({int day, int period})? moveConflictTo;

      if (classroomConflict != null) {
        final resolution = await _resolveClassroomConflict(
          lesson,
          classroomConflict,
        );
        if (!mounted || resolution == null) return;

        replaceConflict = resolution.replace;
        moveConflictTo = resolution.moveTo;
      }

      await _timetableRepository.saveLesson(
        lesson,
        replaceClassroomConflict: replaceConflict,
        moveClassroomConflictTo: moveConflictTo,
        expectedClassroomConflictId: classroomConflict?.id,
      );
      await _reloadTimetable();
      _showMessage("Timetable saved.");
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message.toString());
    } on DatabaseException catch (error) {
      debugPrint("Timetable update failed: $error");
      if (mounted) {
        _showMessage("Could not save the timetable to this device.");
      }
    }
  }

  Future<_EditorResult?> _showLessonEditor(
    int day,
    int period,
    Timetable? entry,
  ) async {
    final formKey = GlobalKey<FormState>();
    final classroomController = TextEditingController(
      text: entry?.classroom ?? "",
    );
    final subjectController = TextEditingController(text: entry?.subject ?? "");
    var selectedDay = entry?.day ?? day;
    var selectedPeriod = entry?.period ?? period;

    try {
      return await showDialog<_EditorResult>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(entry == null ? "Add lesson" : "Edit lesson"),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: classroomController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: "Classroom"),
                      validator: _requiredField,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: subjectController,
                      decoration: const InputDecoration(labelText: "Subject"),
                      validator: _requiredField,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: selectedDay,
                      decoration: const InputDecoration(labelText: "Day"),
                      items: List.generate(
                        _dayNames.length,
                        (index) => DropdownMenuItem(
                          value: index + 1,
                          child: Text(_dayNames[index]),
                        ),
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedDay = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: selectedPeriod,
                      decoration: const InputDecoration(labelText: "Period"),
                      items: List.generate(
                        7,
                        (index) => DropdownMenuItem(
                          value: index + 1,
                          child: Text("Period ${index + 1}"),
                        ),
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedPeriod = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              if (entry != null)
                TextButton.icon(
                  onPressed: () => Navigator.pop(
                    dialogContext,
                    const _EditorResult.delete(),
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text("Delete"),
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text("Cancel"),
              ),
              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;

                  Navigator.pop(
                    dialogContext,
                    _EditorResult.save(
                      Timetable(
                        id: entry?.id,
                        teacherId: widget.teacher.id!,
                        day: selectedDay,
                        period: selectedPeriod,
                        classroom: classroomController.text.trim(),
                        subject: subjectController.text.trim(),
                      ),
                    ),
                  );
                },
                child: const Text("Save"),
              ),
            ],
          ),
        ),
      );
    } finally {
      classroomController.dispose();
      subjectController.dispose();
    }
  }

  String? _requiredField(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "This field is required.";
    }
    return null;
  }

  Future<_ConflictResolution?> _resolveClassroomConflict(
    Timetable lesson,
    Timetable conflict,
  ) async {
    final teacher = await TeacherRepository().getTeacherById(
      conflict.teacherId,
    );
    if (!mounted) return null;
    final teacherName = teacher?.name ?? "another teacher";

    final choice = await showDialog<_ConflictChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Classroom already booked"),
        content: Text(
          "${lesson.classroom} already has a lesson with $teacherName at this time. "
          "Choose how to resolve the conflict. Replacing removes that lesson "
          "from $teacherName's timetable.",
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _ConflictChoice.cancel),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, _ConflictChoice.move),
            child: const Text("Move existing lesson"),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _ConflictChoice.replace),
            child: const Text("Replace existing lesson"),
          ),
        ],
      ),
    );
    if (!mounted || choice == null || choice == _ConflictChoice.cancel) {
      return null;
    }

    if (choice == _ConflictChoice.replace) {
      return const _ConflictResolution.replace();
    }

    final availableSlots = await _timetableRepository.getAvailableMoveSlots(
      conflict,
      excludingTimetableId: lesson.id,
      targetDay: lesson.day,
      targetPeriod: lesson.period,
    );
    if (!mounted) return null;
    if (availableSlots.isEmpty) {
      _showMessage(
        "No free period is available for that teacher and classroom.",
      );
      return null;
    }

    final moveTo = await showDialog<({int day, int period})>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text("Move $teacherName's lesson to"),
        children: [
          for (final slot in availableSlots)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, slot),
              child: Text("${_dayNames[slot.day - 1]} · Period ${slot.period}"),
            ),
        ],
      ),
    );
    return moveTo == null ? null : _ConflictResolution.move(moveTo);
  }

  Future<bool> _confirmDelete() async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text("Remove lesson?"),
            content: const Text(
              "This lesson will be removed from the teacher's timetable.",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text("Keep lesson"),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text("Remove"),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _reloadTimetable() async {
    await context.read<TeacherDetailsProvider>().loadTeacher(widget.teacher);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

enum _ConflictChoice { replace, move, cancel }

class _ConflictResolution {
  final bool replace;
  final ({int day, int period})? moveTo;

  const _ConflictResolution.replace() : replace = true, moveTo = null;
  const _ConflictResolution.move(this.moveTo) : replace = false;
}

class _EditorResult {
  final Timetable? lesson;
  final bool delete;

  const _EditorResult.save(this.lesson) : delete = false;
  const _EditorResult.delete() : lesson = null, delete = true;
}
