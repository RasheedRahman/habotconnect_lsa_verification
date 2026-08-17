/// ByT (atomic component) - the Full Name field.
///
/// A "Byt" is a stateless, reusable, single-purpose widget. This one can only
/// render a Material 3 [TextFormField]: the typing state lives in the
/// [TextEditingController] (pure UI-local state, owned by the screen), the
/// validation RULES live in SubmissionService, and the friction timer lives in
/// FrictionLogger. The byt holds zero logic - it binds provided pieces.
library;

import 'package:flutter/material.dart';

class NameFieldByt extends StatelessWidget {
  const NameFieldByt({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.validator,
  });

  /// Typing state - owned by the screen's State, disposed there too.
  final TextEditingController controller;

  /// Explicit focus node so FrictionLogger can watch focus without the byt
  /// knowing anything about friction telemetry.
  final FocusNode focusNode;

  /// Validation rule supplied by SubmissionService (same rule the service's
  /// own halt-guard uses - no duplicated logic anywhere).
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.next,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      autocorrect: true,
      decoration: InputDecoration(
        labelText: 'Full Name',
        hintText: 'e.g. Sarah Mitchell',
        prefixIcon: const Icon(Icons.badge_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: validator,
    );
  }
}