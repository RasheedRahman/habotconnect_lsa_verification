/// ByT (atomic component) - the live status / quarantine panel.
///
/// Renders whatever [SubmissionRecord] says; the record is built by
/// SubmissionService from its own internal state. Mapping a status to colors
/// and icons is presentational-only - the byt interprets nothing else.
library;

import 'package:flutter/material.dart';

import '../models/lsa_profile.dart';

class StatusPanelByt extends StatelessWidget {
  const StatusPanelByt({super.key, required this.record});

  final SubmissionRecord record;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final (Color color, IconData icon, String title) = switch (record.status) {
      SubmissionStatus.idle => (
          theme.colorScheme.surfaceContainerHighest,
          Icons.info_outline,
          'Awaiting verification',
        ),
      SubmissionStatus.submitting => (
          theme.colorScheme.primaryContainer,
          Icons.sync,
          'Submitting...',
        ),
      SubmissionStatus.success => (
          theme.colorScheme.primary,
          Icons.verified_outlined,
          'VERIFIED & SUBMITTED',
        ),
      SubmissionStatus.missingLineage => (
          theme.colorScheme.tertiary,
          Icons.link_off,
          'REQUEST BLOCKED - MISSING LINEAGE',
        ),
      SubmissionStatus.halted => (
          theme.colorScheme.error,
          Icons.gpp_bad_outlined,
          'SUBMISSION HALTED / QUARANTINED',
        ),
    };

    return Card(
      color: color,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon,
                    color: theme.colorScheme.onSurface,
                    size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
                ),
                Badge(
                  label: Text('requests fired: ${record.requestsFired}',
                      style: const TextStyle(fontSize: 11)),
                ),
              ],
            ),
            if (record.assertion != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(record.assertion!,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurface)),
            ],
            const SizedBox(height: 10),
            _MetaLine(label: 'predecessor_id', value: record.predecessorId ?? '(none - never reached wire)'),
            _MetaLine(label: 'trace_id', value: record.traceId ?? '-'),
            _MetaLine(label: 'logic_hash', value: record.logicHash ?? '-'),
            if (record.serverEchoJson != null) ...<Widget>[
              const SizedBox(height: 10),
              Text('Server echo (httpbin.org):',
                  style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  record.serverEchoJson!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text('Halted attempts this session: ${record.haltedAttempts}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                )),
          ],
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: '$label: ',
              style: theme.textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: value,
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontFamily: 'monospace'),
            ),
          ],
        ),
        softWrap: true,
      ),
    );
  }
}