/// The LSA Profile Verification screen (HabotConnect).
///
/// The ONLY StatefulWidget in the app - and its State is deliberately tiny:
/// it owns exactly the "pure UI-local state" the assessment permits
/// (TextEditingControllers, one FocusNode for friction telemetry, the Form
/// key, two demo toggles) and routes events to the injected services.
///
/// Every decision still lives outside the widget tree:
/// * SubmissionService  - validation, lineage guard, hashing, the POST,
///                        fail-closed halting.
/// * FrictionLogger     - the focus/typing timer and event log.
/// The build method is a pure function of (controllers, services, status).
/// The single point of entry into the service is [_handleSubmit]; the screen
/// never touches http, uuid, crypto or Timer itself.
library;

import 'package:flutter/material.dart';

import '../byts/bio_field_byt.dart';
import '../byts/certification_field_byt.dart';
import '../byts/demo_controls_byt.dart';
import '../byts/email_field_byt.dart';
import '../byts/experience_field_byt.dart';
import '../byts/name_field_byt.dart';
import '../byts/phone_field_byt.dart';
import '../byts/status_panel_byt.dart';
import '../byts/submit_button_byt.dart';
import '../models/lsa_profile.dart';
import '../services/friction_logger.dart';
import '../services/submission_service.dart';

class LsaVerificationScreen extends StatefulWidget {
  const LsaVerificationScreen({
    super.key,
    required this.submissionService,
    required this.frictionLogger,
  });

  /// Services are injected from the composition root (main.dart). The screen
  /// never constructs them, which keeps it replaceable in widget tests.
  final SubmissionService submissionService;
  final FrictionLogger frictionLogger;

  @override
  State<LsaVerificationScreen> createState() => _LsaVerificationScreenState();
}

class _LsaVerificationScreenState extends State<LsaVerificationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // --- Pure UI-local state: typing controllers (owned + disposed here) ------
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _certificationController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();

  // Explicit focus node so FrictionLogger can observe the Full Name field
  // without the byt (or this State) holding any timer logic.
  final FocusNode _nameFocusNode = FocusNode();

  /// Demo artifact: the lineage anchor of the previous profile version.
  static const String _demoPredecessorId = 'rec_2023_LSA_0042';

  // Demo toggles (assessment scenario drivers).
  bool _includeLineage = true;
  bool _forceApiError = false;

  @override
  void initState() {
    super.initState();
    // Pure wiring: hand the logger its inputs. The logger owns all observation
    // and timing; this State only performs the hand-off once.
    widget.frictionLogger.track(
      fieldName: 'Full Name',
      focusNode: _nameFocusNode,
      controller: _nameController,
    );
  }

  @override
  void dispose() {
    // Release owned UI-local state.
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _certificationController.dispose();
    _experienceController.dispose();
    _bioController.dispose();
    _nameFocusNode.dispose();
    widget.frictionLogger.dispose();
    super.dispose();
  }

  /// The only gateway to the service. The Form's validate() merely paints the
  /// SAME service-owned rules as inline field errors; the service itself
  /// re-guards everything fail-closed, so even a bypassed UI cannot leak an
  /// invalid payload to the network.
  Future<void> _handleSubmit() async {
    _formKey.currentState?.validate();

    await widget.submissionService.submit(
      snapshot: LsaProfileSnapshot(
        fullName: _nameController.text,
        email: _emailController.text,
        phoneNumber: _phoneController.text,
        certificationId: _certificationController.text,
        yearsOfExperience: _experienceController.text,
        bio: _bioController.text,
      ),
      // Turning the demo switch OFF passes an empty lineage anchor, which
      // triggers the missing-lineage guard inside the service.
      predecessorId: _includeLineage ? _demoPredecessorId : '',
      forceApiError: _forceApiError,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SubmissionService service = widget.submissionService;

    return Scaffold(
      appBar: AppBar(
        title: const Text('LSA Profile Verification'),
        centerTitle: false,
      ),
      // The entire screen rebuilds only when the service or the friction
      // logger notifies - the widgets stay dumb and reactive.
      body: ListenableBuilder(
        listenable: service,
        builder: (BuildContext context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              // --- Intro ----------------------------------------------------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.support_agent, size: 40, color: theme.colorScheme.primary),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('HabotConnect', style: TextStyle(fontWeight: FontWeight.w800)),
                            Text(
                              'Verify an LSA profile before it goes live. '
                              'Every submit is traced, hashed and lineage-checked.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // --- Live status / quarantine panel --------------------------
              StatusPanelByt(record: service.record),
              const SizedBox(height: 12),

              // --- The form --------------------------------------------------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        NameFieldByt(
                          controller: _nameController,
                          focusNode: _nameFocusNode,
                          validator: service.validateFullName,
                        ),
                        const SizedBox(height: 14),
                        EmailFieldByt(
                          controller: _emailController,
                          validator: service.validateEmail,
                        ),
                        const SizedBox(height: 14),
                        PhoneFieldByt(
                          controller: _phoneController,
                          validator: service.validatePhone,
                        ),
                        const SizedBox(height: 14),
                        CertificationFieldByt(
                          controller: _certificationController,
                          validator: service.validateCertificationId,
                        ),
                        const SizedBox(height: 14),
                        ExperienceFieldByt(
                          controller: _experienceController,
                          validator: service.validateExperience,
                        ),
                        const SizedBox(height: 14),
                        BioFieldByt(
                          controller: _bioController,
                          validator: service.validateBio,
                        ),
                        const SizedBox(height: 18),
                        SubmitButtonByt(
                          onPressed: _handleSubmit,
                          isSubmitting: service.status == SubmissionStatus.submitting,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // --- Demo scenario controls -----------------------------------
              DemoControlsByt(
                includeLineage: _includeLineage,
                forceApiError: _forceApiError,
                onIncludeLineageChanged: (bool value) =>
                    setState(() => _includeLineage = value),
                onForceApiErrorChanged: (bool value) =>
                    setState(() => _forceApiError = value),
              ),
              const SizedBox(height: 12),

              // --- Friction telemetry footer --------------------------------
              ListenableBuilder(
                listenable: widget.frictionLogger,
                builder: (BuildContext context, _) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'Friction events logged: ${widget.frictionLogger.events.length} '
                      '(check the console for [FRICTION] lines)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}