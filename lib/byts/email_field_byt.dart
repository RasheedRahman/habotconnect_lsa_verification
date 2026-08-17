/// ByT (atomic component) - the Email field.
///
/// Format validation becomes a `TextInputFormatter` to keep the widget free of
/// business logic ([TextFormField.validator] only checks completeness here).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class EmailFieldByt extends StatelessWidget {
  const EmailFieldByt({super.key, required this.controller, required this.validator});

  /// Typing state only - owned by the screen's State.
  final TextEditingController controller;

  /// Validation rule supplied by SubmissionService (single source of truth).
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textInputAction: TextInputAction.next,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: 'Email',
        hintText: 'e.g. sarah.mitchell@example.com',
        prefixIcon: const Icon(Icons.email_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: validator,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(120),
      ],
    );
  }
}