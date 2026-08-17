/// ByT (atomic component) - the Years of Experience field.
///
/// Keyboard hints numeric input, but the RULE (whole number, 0-60) lives in
/// SubmissionService (validateExperience) so a pasted "abc" still fails the
/// service's own halt-guard, not just the keyboard's.
library;

import 'package:flutter/material.dart';

class ExperienceFieldByt extends StatelessWidget {
  const ExperienceFieldByt({super.key, required this.controller, required this.validator});

  /// Typing state only - owned by the screen's State.
  final TextEditingController controller;

  /// Validation rule supplied by SubmissionService (single source of truth).
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textInputAction: TextInputAction.next,
      keyboardType: const TextInputType.numberWithOptions(decimal: false),
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: 'Years of Experience',
        suffixText: 'yrs',
        prefixIcon: const Icon(Icons.history_edu_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: validator,
    );
  }
}