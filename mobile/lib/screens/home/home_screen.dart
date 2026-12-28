import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/period_utils.dart';
import '../../models/dashboard.dart';
import '../../models/timetable.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/task_provider.dart';
import '../../widgets/dashboard_card.dart';
import '../../widgets/greeting_header.dart';
import '../leaves/add_leave_screen.dart';
import '../tasks/batch_assignment_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenLeaves;
  final VoidCallback? onOpenTasks;

  const HomeScreen({super.key, this.onOpenLeaves, this.onOpenTasks});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isOpeningBatchPlan = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DashboardProvider>().loadDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();
    final dashboard = provider.dashboard;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Today"),
        actions: [
          IconButton(
            tooltip: "Refresh",
            onPressed: provider.isLoading ? null : provider.loadDashboard,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addLeave,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text("Record leave"),
      ),
      body: provider.isLoading && dashboard == null
          ? const Center(child: CircularProgressIndicator())
          : provider.error != null && dashboard == null
          ? _LoadError(
              message: provider.error!,
              onRetry: provider.loadDashboard,
            )
          : dashboard == null
          ? _LoadError(
              message: "Today's information is not available.",
              onRetry: provider.loadDashboard,
            )
          : RefreshIndicator(
              onRefresh: provider.loadDashboard,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  GreetingHeader(teacherName: dashboard.hm.name),
                  _CurrentCoverageCard(
                    dashboard: dashboard,
                    onOpenTasks: widget.onOpenTasks,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isOpeningBatchPlan
                            ? null
                            : _openBatchAssignment,
                        icon: _isOpeningBatchPlan
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                          _isOpeningBatchPlan
                              ? "Loading today's tasks..."
                              : "Plan today's coverage",
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      DashboardCard(
                        title: "Teachers on leave",
                        value: dashboard.leaveCount.toString(),
                        icon: Icons.person_off_outlined,
                        color: Colors.red,
                        onTap: widget.onOpenLeaves,
                      ),
                      const SizedBox(width: 12),
                      DashboardCard(
                        title: "Tasks to assign",
                        value: dashboard.pendingTasks.toString(),
                        icon: Icons.assignment_outlined,
                        color: Colors.orange,
                        onTap: widget.onOpenTasks,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _TodaysTimetableCard(timetable: dashboard.timetable),
                ],
              ),
            ),
    );
  }

  Future<void> _addLeave() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const AddLeaveScreen()),
    );
    if (mounted) {
      await context.read<DashboardProvider>().loadDashboard();
    }
  }

  Future<void> _openBatchAssignment() async {
    setState(() => _isOpeningBatchPlan = true);
    try {
      final taskProvider = context.read<TaskProvider>();
      await taskProvider.loadTasks();
      if (!mounted) return;

      if (taskProvider.pendingTasks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("There are no pending tasks for today."),
          ),
        );
        return;
      }

      final accepted = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const BatchAssignmentScreen()),
      );
      if (accepted == true && mounted) {
        await context.read<DashboardProvider>().loadDashboard();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Could not open today's plan: $error")),
      );
    } finally {
      if (mounted) setState(() => _isOpeningBatchPlan = false);
    }
  }
}

class _CurrentCoverageCard extends StatelessWidget {
  final Dashboard dashboard;
  final VoidCallback? onOpenTasks;

  const _CurrentCoverageCard({
    required this.dashboard,
    required this.onOpenTasks,
  });

  @override
  Widget build(BuildContext context) {
    final period = PeriodUtils.currentPeriod();
    final task = dashboard.currentPeriodTask;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              child: Icon(
                task == null ? Icons.check : Icons.assignment_late_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    period == null
                        ? PeriodUtils.schoolStatus()
                        : "Period ${period.period}",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  if (task == null)
                    const Text("No cover task scheduled right now.")
                  else ...[
                    Text(
                      "${task.task.classroom} · ${task.task.subject}",
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      task.assignedTeacher == null
                          ? "Needs a substitute"
                          : "Covered by ${task.assignedTeacher!.name}",
                    ),
                  ],
                ],
              ),
            ),
            if (task != null && task.assignedTeacher == null)
              IconButton(
                tooltip: "Open tasks",
                onPressed: onOpenTasks,
                icon: const Icon(Icons.chevron_right),
              ),
          ],
        ),
      ),
    );
  }
}

class _TodaysTimetableCard extends StatelessWidget {
  final List<Timetable?> timetable;

  const _TodaysTimetableCard({required this.timetable});

  @override
  Widget build(BuildContext context) {
    final lessons = timetable.whereType<Timetable>().toList();

    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.calendar_today_outlined),
        title: const Text("HM's timetable"),
        subtitle: Text("${lessons.length} scheduled lessons"),
        children: [
          if (lessons.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text("No timetable lessons for today."),
            )
          else
            for (final entry in lessons)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  child: Text("P${entry.period}"),
                ),
                title: Text(entry.classroom),
                subtitle: Text(entry.subject),
              ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text("Try again"),
            ),
          ],
        ),
      ),
    );
  }
}
