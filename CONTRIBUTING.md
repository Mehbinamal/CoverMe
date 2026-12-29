# Contributing to CoverMe

Thank you for your interest in contributing to CoverMe! Contributions that improve reliability, usability, accessibility, and the offline-first experience are welcome.

## Before you start

- Read the project README to understand the app's current architecture and limitations.
- Check the existing issues and pull requests to avoid duplicating work.
- For substantial changes, open an issue or discussion first so the proposed approach can be agreed on.
- Keep in mind that the Flutter app currently works independently of the Django REST Framework project. Do not assume that mobile and backend functionality are connected.

## Development setup

### Flutter application

1. Install the Flutter SDK compatible with the Dart SDK constraint in `mobile/pubspec.yaml`.
2. Clone the repository and move into the mobile directory:

   ```sh
   git clone <repository-url>
   cd CoverMe/mobile
   ```

3. Install dependencies:

   ```sh
   flutter pub get
   ```

4. Run the app:

   ```sh
   flutter run
   ```

5. Run the available checks before submitting changes:

   ```sh
   flutter analyze
   flutter test
   ```

### Django backend

The `backend/` directory contains a separate Django REST Framework project. It is not currently connected to the Flutter application.

If you are contributing to the backend, use the setup instructions and dependency files provided in that directory. Keep backend changes clearly separated from mobile changes unless the work explicitly concerns a future integration.

## What to contribute

Useful contributions include:

- Fixing bugs and improving error handling.
- Improving the teacher, leave, task, and timetable workflows.
- Strengthening offline reliability and local data safety.
- Improving accessibility, responsiveness, and usability.
- Adding tests for repositories, services, providers, and important user workflows.
- Improving documentation and setup instructions.
- Working on clearly documented roadmap items.

Please avoid presenting proposed roadmap features—such as cloud synchronization, remote authentication, or push notifications—as implemented functionality unless they have actually been completed and tested.

## Contribution workflow

1. **Fork** the repository.
2. **Create a branch** for your change:

   ```sh
   git checkout -b feature/short-description
   ```

   Use `fix/short-description` for bug fixes and `docs/short-description` for documentation changes.

3. **Make focused changes.** Keep pull requests small enough to review and avoid unrelated refactoring.
4. **Add or update tests** when changing application behavior.
5. **Run checks** relevant to the files you changed. For Flutter changes, run `flutter analyze` and `flutter test` from `mobile/`.
6. **Commit your work** with a clear message:

   ```sh
   git add .
   git commit -m "Improve substitution assignment flow"
   ```

7. **Push your branch** and open a pull request against the repository's default branch.

## Pull request guidelines

A good pull request should:

- Explain the problem being solved and why the change is useful.
- Summarize the implementation and mention any important design decisions.
- Include steps to test the change.
- Link related issues, if applicable.
- Include screenshots or a short recording for visible UI changes, where useful.
- Mention database or schema changes and any migration or compatibility considerations.
- Clearly state whether the change affects the Flutter app, the separate backend, or both.

Please do not include real school, teacher, student, or other personal data in screenshots, test fixtures, logs, or pull requests. Use fictional sample data.

## Code and design expectations

- Follow the formatting and conventions already used in the relevant part of the project.
- Prefer clear, maintainable code over unnecessary complexity.
- Keep the mobile app's offline-first behavior intact unless a change explicitly and carefully introduces an optional online capability.
- Keep database operations safe and handle failures with understandable user-facing messages.
- Avoid adding dependencies unless they provide a clear benefit.
- Do not commit generated build output, local databases, secrets, credentials, or machine-specific configuration.
- Update documentation when behavior, setup, or limitations change.

## Reporting bugs and suggesting features

When reporting a bug, include:

- A clear description of the issue.
- Steps to reproduce it.
- Expected and actual behavior.
- Device, operating system, and Flutter version, if relevant.
- Relevant logs or screenshots, after removing personal or sensitive information.

For feature requests, describe the use case and the problem the feature would solve. For changes affecting school data or privacy, explain the implications and safeguards.

## Questions

If you are unsure whether a change fits the project's direction, open an issue or discussion before investing in a large implementation.

Thank you for helping make CoverMe better!
