import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/task_item.dart';
import '../../providers/task_provider.dart';
import '../../repositories/task_repository.dart';
import '../../services/batch_assignment_service.dart';

class BatchAssignmentScreen extends StatefulWidget {
  const BatchAssignmentScreen({super.key});

  @override
  State<BatchAssignmentScreen> createState() => _BatchAssignmentScreenState();
}

class _BatchAssignmentScreenState extends State<BatchAssignmentScreen> {
  final _batchService = BatchAssignmentService();
  final _taskRepository = TaskRepository();
  final _selectedTeacherIds = <int, int>{};

  List<BatchAssignmentSuggestion> _suggestions = [];
  String? _error;
  bool _isLoading = true;
  bool _isSaving = false;
  late final String _date;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now().toIso8601String().split('T').first;
    WidgetsBinding.instance.addPostFrameCallback((_) => _buildDraft());
  }

  Future<void> _buildDraft() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _selectedTeacherIds.clear();
    });

    try {
      final taskProvider = context.read<TaskProvider>();
      final suggestions = await _batchService.buildDailyDraft(
        pendingTasks: List<TaskItem>.from(taskProvider.pendingTasks),
        assignedTasks: List<TaskItem>.from(taskProvider.assignedTasks),
        date: _date,
      );
      if (!mounted) return;

      suggestions.sort((left, right) {
        final byPeriod = left.task.task.period.compareTo(
          right.task.task.period,
        );
        if (byPeriod != 0) return byPeriod;
        return left.task.task.classroom.compareTo(right.task.task.classroom);
      });

      setState(() {
        _suggestions = suggestions;
        for (final suggestion in suggestions) {
          final taskId = suggestion.task.task.id;
          final teacherId = suggestion.recommendedTeacherId;
          if (taskId != null && teacherId != null) {
            _selectedTeacherIds[taskId] = teacherId;
          }
        }
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  int get _assignedCount => _selectedTeacherIds.length;

  Future<void> _acceptPlan() async {
    if (_assignedCount == 0) {
      _showMessage("Assign at least one task before accepting the plan.");
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _taskRepository.acceptDailyAssignments(
        date: _date,
        assignments: Map<int, int>.from(_selectedTeacherIds),
      );
      if (!mounted) return;
      await context.read<TaskProvider>().loadTasks();
      if (!mounted) return;
      Navigator.pop(context, true);
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage(error.message.toString());
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      setState(() => _error = "Could not accept the plan: $error");
    }
  }

  void _selectTeacher(BatchAssignmentSuggestion suggestion, int selectedId) {
    final taskId = suggestion.task.task.id!;
    final teacherId = selectedId == -1 ? null : selectedId;

    if (teacherId != null) {
      final samePeriodAlreadySelected = _suggestions.any((other) {
        return other.task.task.id != taskId &&
            other.task.task.period == suggestion.task.task.period &&
            _selectedTeacherIds[other.task.task.id] == teacherId;
      });
      if (samePeriodAlreadySelected) {
        _showMessage("That teacher is already assigned in this period.");
        return;
      }
    }

    setState(() {
      if (teacherId == null) {
        _selectedTeacherIds.remove(taskId);
      } else {
        _selectedTeacherIds[taskId] = teacherId;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final unassignedCount = _suggestions.length - _assignedCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Batch assignment"),
        actions: [
          IconButton(
            tooltip: "Rebuild suggestions",
            onPressed: _isLoading || _isSaving ? null : _buildDraft,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _buildDraft,
                      child: const Text("Try again"),
                    ),
                  ],
                ),
              ),
            )
          : _suggestions.isEmpty
          ? const Center(child: Text("No pending tasks to plan for today."))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Today's draft",
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "$_assignedCount of ${_suggestions.length} tasks assigned · "
                          "$unassignedCount left unassigned",
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "Suggestions balance workloads, prefer teachers familiar "
                          "with a class, and group consecutive periods when possible. "
                          "Review or change each suggestion before accepting.",
                        ),
                      ],
                    ),
                  ),
                ),
                for (final suggestion in _suggestions)
                  _SuggestionCard(
                    suggestion: suggestion,
                    selectedTeacherId:
                        _selectedTeacherIds[suggestion.task.task.id] ?? -1,
                    onChanged: (value) {
                      if (value != null) _selectTeacher(suggestion, value);
                    },
                  ),
              ],
            ),
      bottomNavigationBar:
          !_isLoading && _error == null && _suggestions.isNotEmpty
          ? SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _acceptPlan,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _isSaving ? "Accepting..." : "Accept plan for today",
                ),
              ),
            )
          : null,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _SuggestionCard extends StatelessWidget {
  final BatchAssignmentSuggestion suggestion;
  final int selectedTeacherId;
  final ValueChanged<int?> onChanged;

  const _SuggestionCard({
    required this.suggestion,
    required this.selectedTeacherId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final task = suggestion.task;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Period ${task.task.period} · ${task.task.classroom}",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text("${task.task.subject} · Absent: ${task.absentTeacher.name}"),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: selectedTeacherId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: "Substitute",
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(
                  value: -1,
                  child: Text("Leave unassigned"),
                ),
                for (final candidate in suggestion.candidates)
                  DropdownMenuItem(
                    value: candidate.teacher.id!,
                    child: Text(
                      candidate.isPreferred
                          ? "${candidate.teacher.name} · familiar with class"
                          : candidate.teacher.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: onChanged,
            ),
            if (suggestion.candidates.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text("No eligible substitute found for this period."),
              ),
          ],
        ),
      ),
    );
  }
}
