/// ByT (atomic component) - the Phone Number field.
///
/// Validation lives in SubmissionService (format is validated by its
/// digit-count rule), so this widget stays stateless and logic-free.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PhoneFieldByt extends StatelessWidget {
  const PhoneFieldByt({super.key, required this.controller, required this.validator});

  /// Typing state only - owned by the screen's State.
  final TextEditingController controller;

  /// Validation rule supplied by SubmissionService (single source of truth).
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textInputAction: TextInputAction.next,
      keyboardType: TextInputType.phone,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: 'Phone Number',
        hintText: 'e.g. +44 7700 900123',
        prefixIcon: const Icon(Icons.phone_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: validator,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(20),
      ],
    );
  }
}