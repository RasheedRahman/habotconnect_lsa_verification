/// ByT (atomic component) - the LSA Certification ID field.
///
/// Stateless and validation-free: the service supplies the [validator] and
/// the completeness rule. This widget only describes how the field looks.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CertificationFieldByt extends StatelessWidget {
  const CertificationFieldByt({super.key, required this.controller, required this.validator});

  /// Typing state only - owned by the screen's State.
  final TextEditingController controller;

  /// Validation rule supplied by SubmissionService (single source of truth).
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: 'LSA Certification ID',
        hintText: 'e.g. NTF-2024-11342',
        prefixIcon: const Icon(Icons.workspace_premium_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: validator,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(48),
      ],
    );
  }
}