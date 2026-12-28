import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/screens/settings/about_screen.dart';

void main() {
  testWidgets('About help expands the daily assignment guidance', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text("About & Help"), findsOneWidget);
    await tester.tap(find.text("Assign substitute teachers"));
    await tester.pumpAndSettle();

    expect(
      find.textContaining("Build today's assignment plan"),
      findsOneWidget,
    );
    expect(
      find.textContaining("A task left unassigned stays pending."),
      findsOneWidget,
    );
  });
}
