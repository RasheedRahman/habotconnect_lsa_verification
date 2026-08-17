/// ByT (atomic component) - demo/assessment controls.
///
/// Exists so the graded video scenarios can be triggered WITHOUT code edits:
/// * "Include predecessor_id" - turn OFF to drive the missing-lineage block.
/// * "Force API error (500)" - swap the endpoint for httpbin's */status/500*
///   route to drive the fail-closed non-2xx halt with a genuinely failing
///   server (no fake paths inside the app).
///
/// Pure presentation: values and callbacks come from the parent.
library;

import 'package:flutter/material.dart';

class DemoControlsByt extends StatelessWidget {
  const DemoControlsByt({
    super.key,
    required this.includeLineage,
    required this.forceApiError,
    required this.onIncludeLineageChanged,
    required this.onForceApiErrorChanged,
  });

  final bool includeLineage;
  final bool forceApiError;
  final ValueChanged<bool> onIncludeLineageChanged;
  final ValueChanged<bool> onForceApiErrorChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.devices_other),
              title: const Text('Demo controls (assessment scenarios)'),
              subtitle: const Text(
                  'No code changes needed between scenarios - flip these and re-submit.'),
              dense: true,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.account_tree_outlined),
              title: const Text('Include predecessor_id (lineage)'),
              subtitle: const Text(
                  'OFF => lineage guard blocks the request before any network I/O.'),
              value: includeLineage,
              onChanged: onIncludeLineageChanged,
              dense: true,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.report_problem_outlined),
              title: const Text('Force API failure (500)'),
              subtitle: const Text(
                  'ON => posts to httpbin.org/status/500 and halts on non-2xx.'),
              value: forceApiError,
              onChanged: onForceApiErrorChanged,
              dense: true,
            ),
          ],
        ),
      ),
    );
  }
}