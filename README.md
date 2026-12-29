# CoverMe

CoverMe is an offline-first Flutter app for a school Headmaster/Headmistress (HM) to manage teacher absences and arrange class coverage. The app keeps its timetable, leaves, and substitution tasks on the device so its main workflow does not require an internet connection.

## Current version

The Flutter package currently declares **1.6.0** in [`mobile/pubspec.yaml`](mobile/pubspec.yaml).

## How it works

1. On first launch, the app reads the bundled `mobile/assets/data/teachers_timetable.csv` file.
2. It imports the teachers and timetable rows into a SQLite database on the device. Shared Preferences records that the initial import has run.
3. The HM uses the app to view the dashboard and teacher list, record leave, generate substitution tasks from an absent teacher's timetable, and assign available teachers.
4. Availability checks exclude the absent teacher, teachers on leave, teachers who already have a task in that period, and teachers who have a scheduled class then. Teachers who teach the same classroom are listed as preferred.
5. Assigned tasks can be shared as text or as a generated PDF. Settings can clear leaves and tasks while retaining teachers and timetable data.
6. From a teacher's details, the HM can add, edit, move, or remove timetable lessons. The app prevents a teacher from being assigned two lessons in the same period. If the classroom is already booked, the HM can cancel, replace the existing lesson, or move it to an available period for that teacher and classroom.
7. On the Tasks screen, the HM can build a batch draft for today's pending coverage. Suggestions account for substitute availability and existing workload, prefer teachers familiar with the class, and group consecutive lessons for the same class when practical. The HM can change or leave suggestions unassigned, then accept the selected assignments together for the day.
8. The Home screen focuses on current coverage, leave/task counts, quick navigation, and a collapsed view of the HM's timetable. About & Help explains the daily workflow, offline storage, task suggestions, and common troubleshooting steps.
9. Home also provides a direct shortcut to build and review today's batch assignment plan.

The main navigation contains Home, Teachers, Leaves, Tasks, and Settings. Local data access is organized through Provider state, services, repositories, and SQLite.

## Offline and cloud integration status

**The Flutter app has no active cloud or backend integration in its current implementation.** Its operational data is stored locally in SQLite (`coverme.db`); the timetable is bundled with the app and imported on-device. The Flutter source has no active HTTP request call sites or configured cloud service. Although `dio` appears in the package dependencies, it is not used by the app's Dart code.

There is a separate Django REST Framework project under `backend/`, with API routes for teachers, leaves, task generation, pending tasks, teacher availability, and the dashboard. It uses its own SQLite database (`backend/db.sqlite3`). The mobile app does not currently call those endpoints, and no hosted/cloud deployment or sync configuration is present. The backend is therefore a separate development component, not a cloud service currently used by the installed app.

Without a connection, the mobile app's local workflow remains available. Cloud backup, cross-device synchronization, remote accounts, and push notifications are not implemented.

## Repository structure

```text
CoverMe/
├── backend/                 # Separate Django REST Framework project and local DB
│   ├── backend/             # Django configuration and URL routing
│   └── core/                # API, models, serializers, and domain services
├── docs/                    # Additional design notes
└── mobile/                  # Flutter application
    ├── assets/data/         # Bundled timetable CSV
    ├── lib/
    │   ├── core/            # Database, routing, theme, constants, utilities
    │   ├── models/          # App data models
    │   ├── providers/       # Provider state management
    │   ├── repositories/    # Local SQLite access
    │   ├── screens/         # App screens
    │   ├── services/        # Offline workflows and sharing
    │   └── widgets/         # Reusable UI components
    └── test/                # Flutter tests
```

## Technology

- Flutter and Dart
- Provider for app state
- SQLite through `sqflite` for on-device data
- Shared Preferences for the first-run import flag
- CSV for the bundled timetable
- `share_plus` and `pdf` for sharing assigned tasks
- Separate, currently unconnected backend: Django REST Framework and SQLite

## Run the Flutter app

Install the Flutter SDK compatible with the Dart constraint in `mobile/pubspec.yaml`, then run:

```sh
cd mobile
flutter pub get
flutter run
```

Useful checks from the `mobile/` directory:

```sh
flutter analyze
flutter test
```

The mobile app does not require the Django backend to run.

## Current limitations

- The timetable is bundled as an app asset; importing a replacement timetable from Settings is not currently available.
- Timetable edits are stored on this device and do not update the bundled CSV or the separate Django database.
- Existing generated substitution tasks are not recalculated after a timetable edit; changes affect future task generation.
- Batch assignment only proposes assignments for the selected day; it does not persist suggestions until the HM accepts the reviewed plan.
- When a teacher is newly marked absent for today, any tasks assigned to that teacher are returned to pending; existing assignments to other teachers are preserved.
- Device data is local to that installation. There is no server backup or synchronization.
- The database reset action removes leaves and tasks but keeps teacher and timetable records.
- Backend APIs and mobile UI behavior are not connected; backend availability does not change the app's offline behavior.

## Proposed roadmap

These are possible future milestones, not promises or currently implemented features. The current Flutter package version is 1.6.0, so the next planned minor releases begin at 1.7.0.

### 1.7.0 — Offline workflow hardening

- Implement timetable re-import with CSV validation and a safe replacement flow.
- Improve recovery and user-facing error states around local data operations.
- Add focused tests for import, leave, availability, generation, and assignment workflows.

### 1.8.0 — History and data portability

- Add useful leave and substitution history views.
- Support local export and restore/backup workflows.
- Improve task summaries and operational reporting.

### 2.0.0 — Optional multi-device synchronization

- If school workflows require it, connect the app to a securely deployed backend.
- Add authentication, explicit sync behavior, and conflict handling while retaining offline-first operation.
- Clearly indicate which data is local and which has synchronized.

### 3.0.0 — School-wide operations

- Explore role-based access for HMs and teachers, a web administration view, notifications, and school-level reporting.
- Design for multiple schools only if deployment and privacy requirements are defined.

## License

CoverMe is licensed under the **MIT License**.
See the [LICENSE](LICENSE) file for the full license text.
