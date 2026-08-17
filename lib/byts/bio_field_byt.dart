/// ByT (atomic component) - the Bio/Description multiline field.
///
/// Stateless, no logic: the required-rule lives in SubmissionService.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BioFieldByt extends StatelessWidget {
  const BioFieldByt({super.key, required this.controller, required this.validator});

  /// Typing state only - owned by the screen's State.
  final TextEditingController controller;

  /// Validation rule supplied by SubmissionService (single source of truth).
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      minLines: 3,
      maxLines: 5,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      decoration: InputDecoration(
        labelText: 'Bio/Description',
        hintText: 'Describe qualifications, experience and approach...',
        alignLabelWithHint: true,
        prefixIcon: const Icon(Icons.notes_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: validator,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(600),
      ],
    );
  }
}