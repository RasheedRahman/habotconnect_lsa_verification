/// HabotConnect - LSA Profile Verification (assessment build).
///
/// Composition root: the ONLY place that constructs the services. They are
/// created once, injected down into the screen, and the widget tree never
/// knows how they work. This mirrors how a real app would get them from a DI
/// container or Riverpod provider without changing any widget code.
library;

import 'package:flutter/material.dart';

import 'screens/lsa_verification_screen.dart';
import 'services/friction_logger.dart';
import 'services/submission_service.dart';

void main() {
  runApp(const HabotConnectApp());
}

class HabotConnectApp extends StatelessWidget {
  const HabotConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HabotConnect - LSA Verification',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Material 3 is the only design language used in this app.
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B5E9A)),
      ),
      // Services are created here (composition root) and injected downwards.
      // The screen is a pure function of them, so widget tests can substitute
      // mocks without touching the screen's code.
      home: LsaVerificationScreen(
        submissionService: SubmissionService(),
        frictionLogger: FrictionLogger(),
      ),
    );
  }
}