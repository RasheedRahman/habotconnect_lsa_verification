/// ByT (atomic component) - the primary submit button.
///
/// Stateless: disabled/label state is passed in; whether submission is allowed
/// is a service decision, not the button's.
library;

import 'package:flutter/material.dart';

class SubmitButtonByt extends StatelessWidget {
  const SubmitButtonByt({
    super.key,
    required this.onPressed,
    required this.isSubmitting,
  });

  final VoidCallback onPressed;
  final bool isSubmitting;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: isSubmitting ? null : onPressed,
        icon: isSubmitting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.shield_outlined),
        label: Text(isSubmitting ? 'Verifying & Posting...' : 'Verify & Submit LSA Profile'),
        style: ElevatedButton.styleFrom(
          textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}