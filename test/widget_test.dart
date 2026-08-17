/// Widget-level smoke + scenario tests.
///
/// The screen is injected with a mocked http client, so these tests exercise
/// the real UI->service wiring (including the fail-closed paths) with zero
/// network. `flutter test` runs them all offline.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:habotconnect_lsa_verification/models/lsa_profile.dart';
import 'package:habotconnect_lsa_verification/screens/lsa_verification_screen.dart';
import 'package:habotconnect_lsa_verification/services/friction_logger.dart';
import 'package:habotconnect_lsa_verification/services/submission_service.dart';

/// Pumps the real screen wired to services backed by a MockClient.
Future<SubmissionService> _pumpScreen(
  WidgetTester tester, {
  required FrictionLogger logger,
}) async {
  final SubmissionService service = SubmissionService(
    client: MockClient((http.Request request) async => http.Response('{}', 200)),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: LsaVerificationScreen(submissionService: service, frictionLogger: logger),
    ),
  );
  return service;
}

/// Scrolls the screen's ListView until [finder] is visible. The ListView
/// builds children lazily, so off-screen widgets (demo controls, submit
/// button) must be scrolled into view before tapping. Negative [delta] scrolls
/// up again (e.g. to re-check the status panel after a failed submit).
Future<void> _scrollTo(WidgetTester tester, Finder finder,
    {double delta = 200}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders the form with all six fields', (WidgetTester tester) async {
    final FrictionLogger logger = FrictionLogger();
    await _pumpScreen(tester, logger: logger);

    expect(find.text('LSA Profile Verification'), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('LSA Certification ID'), findsOneWidget);
    expect(find.text('Years of Experience'), findsOneWidget);
    expect(find.text('Bio/Description'), findsOneWidget);
    expect(find.text('Verify & Submit LSA Profile'), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // dispose tree, cancel timers
  });

  testWidgets('missing lineage blocks before firing and shows the block state',
      (WidgetTester tester) async {
    final FrictionLogger logger = FrictionLogger();
    final SubmissionService service = await _pumpScreen(tester, logger: logger);

    // Fill every field, then turn the lineage switch OFF.
    final List<String> values = <String>[
      'Sarah Mitchell',
      'sarah@example.com',
      '+44 7700 900123',
      'NTF-2024-11342',
      '9',
      'Dyslexia and ADHD support specialist.',
    ];
    for (int i = 0; i < values.length; i++) {
      await tester.enterText(find.byType(TextFormField).at(i), values[i]);
    }
    await _scrollTo(tester, find.text('Include predecessor_id (lineage)'));
    await tester.tap(find.text('Include predecessor_id (lineage)'));
    await tester.pump();

    await _scrollTo(tester, find.text('Verify & Submit LSA Profile'));
    await tester.tap(find.text('Verify & Submit LSA Profile'));
    await tester.pump();

    expect(service.status, SubmissionStatus.missingLineage);
    expect(service.requestsFired, 0);
    await _scrollTo(
        tester, find.text('REQUEST BLOCKED - MISSING LINEAGE'), delta: -200);
    expect(find.text('REQUEST BLOCKED - MISSING LINEAGE'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('invalid field halts fail-closed and shows the quarantine state',
      (WidgetTester tester) async {
    final FrictionLogger logger = FrictionLogger();
    final SubmissionService service = await _pumpScreen(tester, logger: logger);

    // Fill everything except Email, which stays empty -> presence halt.
    final List<String> values = <String>[
      'Sarah Mitchell',
      '',
      '+44 7700 900123',
      'NTF-2024-11342',
      '9',
      'Dyslexia support specialist.',
    ];
    for (int i = 0; i < values.length; i++) {
      await tester.enterText(find.byType(TextFormField).at(i), values[i]);
    }

    await _scrollTo(tester, find.text('Verify & Submit LSA Profile'));
    await tester.tap(find.text('Verify & Submit LSA Profile'));
    await tester.pump();

    expect(service.status, SubmissionStatus.halted);
    expect(service.requestsFired, 0);
    await _scrollTo(
        tester, find.text('SUBMISSION HALTED / QUARANTINED'), delta: -200);
    expect(find.text('SUBMISSION HALTED / QUARANTINED'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('friction logger fires after 5 idle seconds and resets on typing',
      (WidgetTester tester) async {
    final FrictionLogger logger = FrictionLogger();
    await _pumpScreen(tester, logger: logger);

    // Focus the Full Name field (first TextFormField).
    await tester.tap(find.byType(TextFormField).first);
    await tester.pump();
    expect(logger.events, isEmpty);

    // 4 idle seconds: still inside the window, nothing logged.
    await tester.pump(const Duration(seconds: 4));
    expect(logger.events, isEmpty);

    // Crossing the 5s boundary logs one event.
    await tester.pump(const Duration(seconds: 2));
    expect(logger.events, hasLength(1));
    expect(logger.events.single.fieldName, 'Full Name');

    // A keystroke resets the window: 3s after typing -> no new event...
    await tester.enterText(find.byType(TextFormField).first, 'a');
    await tester.pump(const Duration(seconds: 3));
    expect(logger.events, hasLength(1));

    // ...6s with no typing -> a second event.
    await tester.pump(const Duration(seconds: 6));
    expect(logger.events, hasLength(2));

    await tester.pumpWidget(const SizedBox());
  });
}