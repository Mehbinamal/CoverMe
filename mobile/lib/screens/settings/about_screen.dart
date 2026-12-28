import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("About & Help")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.school_outlined, size: 52),
                  const SizedBox(height: 12),
                  Text(
                    "CoverMe",
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Offline teacher cover planning for school administrators",
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text("Version 1.6.0 · Data stays on this device"),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text("Quick help", style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const _HelpTile(
            icon: Icons.event_busy_outlined,
            title: "Record a teacher's leave",
            body:
                "Tap Record leave on Home. Choose the teacher, date, and optional reason, then save. "
                "For a leave dated today, CoverMe creates coverage tasks from that teacher's timetable. "
                "Upcoming leave is saved for reference; its tasks are not generated until it is entered for today.",
          ),
          const _HelpTile(
            icon: Icons.assignment_outlined,
            title: "Assign substitute teachers",
            body:
                "Open Tasks to see today's pending and assigned work. Assign a task individually, or choose "
                "Build today's assignment plan to get suggestions for pending tasks. Review or change every "
                "suggestion before accepting. A task left unassigned stays pending. Suggestions account for "
                "teacher availability, prefer teachers familiar with the class, and try to group consecutive "
                "lessons for the same class.",
          ),
          const _HelpTile(
            icon: Icons.people_outline,
            title: "Check or edit a timetable",
            body:
                "Open Teachers and select a teacher to view their timetable. Tap Edit, then tap a period to "
                "add a lesson or change an existing one; choose Delete in the editor to remove a lesson. "
                "A teacher cannot have two lessons "
                "at the same time. If a classroom is already booked, choose whether to move or replace that "
                "lesson, or cancel. Replacing removes the other lesson from its teacher's timetable.",
          ),
          const _HelpTile(
            icon: Icons.rule_outlined,
            title: "How substitute suggestions work",
            body:
                "A suggested teacher must not be on leave, already assigned, or teaching another class in "
                "that period. The planner prioritizes tasks with fewer eligible teachers, balances the number "
                "of assignments, and favors familiar classes and consecutive same-class lessons. The HM "
                "always reviews the draft; suggestions are not saved until the plan is accepted.",
          ),
          const _HelpTile(
            icon: Icons.offline_bolt_outlined,
            title: "Your data and reset",
            body:
                "CoverMe works offline. Teachers, timetable entries, leave, and tasks are stored locally; "
                "there is no cloud sync or automatic backup. Timetable edits affect this device only. "
                "Adding a leave for today keeps other teachers' assignments, but removes assignments given "
                "to the teacher now marked absent. Settings → Reset Database clears leave and task records "
                "but keeps teachers and timetable.",
          ),
          const _HelpTile(
            icon: Icons.share_outlined,
            title: "Share today's assignments",
            body:
                "On Tasks, use the share menu to share assigned tasks as text or a PDF. Check the recipient "
                "and contents before sending because the shared summary includes class and teacher details.",
          ),
          const _HelpTile(
            icon: Icons.help_outline,
            title: "Troubleshooting",
            body:
                "If today's leave has no coverage tasks, check that the teacher has lessons in the timetable "
                "for today's weekday. If a task has no eligible substitute, available teachers may be on "
                "leave, already assigned, or teaching during that period. Pull down on Home to refresh today's "
                "summary. The timetable re-import action is not currently available.",
          ),
        ],
      ),
    );
  }
}

class _HelpTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _HelpTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ExpansionTile(
        leading: Icon(icon),
        title: Text(title),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(body)],
      ),
    );
  }
}
