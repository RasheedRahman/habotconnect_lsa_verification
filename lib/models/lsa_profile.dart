/// Domain layer for the LSA verification flow.
///
/// This file deliberately contains NO Flutter widget code. It holds the pure
/// value objects that cross the boundary between the UI (widget tree) and the
/// submission service:
///
/// * [LsaProfileSnapshot] - raw strings exactly as the user typed them.
///   The snapshot is what the widget tree hands over. It is unvalidated by
///   design: validation is the service's job, never the widgets'.
/// * [LsaProfile]         - a typed, immutable profile. Only the service may
///   build one, and only from an already-guarded snapshot.
/// * [ValidationException]- the "validation exception" from the assessment's
///   fail-closed list: if any is thrown inside the submission flow, execution
///   halts and the UI shows the quarantine state.
/// * [SubmissionStatus]   - the set of observable terminal states the UI can
///   render (idle / submitting / success / missing lineage / halted).
/// * [SubmissionRecord]   - an immutable snapshot of the LAST attempt's audit
///   metadata (trace_id, logic_hash, predecessor_id, request counters) which
///   the status panel renders. Keeping this as a value object lets the widget
///   stay a dumb renderer of data, instead of holding interpretation logic.
library;

/// Raw, unvalidated form values exactly as typed by the user.
///
/// All fields are nullable because a freshly opened form is empty. The service
/// treats `null` / empty the same way: a fail-closed halt.
class LsaProfileSnapshot {
  const LsaProfileSnapshot({
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.certificationId,
    required this.yearsOfExperience,
    required this.bio,
  });

  final String? fullName;
  final String? email;
  final String? phoneNumber;
  final String? certificationId;
  final String? yearsOfExperience;
  final String? bio;

  /// Ordered field labels are used for two purposes:
  /// 1. Presence guard error messages ("Full Name is empty - required").
  /// 2. The friction-logger "fieldName" attribute on Full Name.
  static const Map<String, String> fieldLabels = <String, String>{
    'fullName': 'Full Name',
    'email': 'Email',
    'phoneNumber': 'Phone Number',
    'certificationId': 'LSA Certification ID',
    'yearsOfExperience': 'Years of Experience',
    'bio': 'Bio/Description',
  };
}

/// Typed, immutable profile built by [SubmissionService] only AFTER the
/// fail-closed guards have passed. This immutable, non-nullable shape makes it
/// impossible for "half a profile" to ever reach the payload builder: you
/// cannot construct one with missing data, so the wire format cannot be wrong.
class LsaProfile {
  const LsaProfile({
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.certificationId,
    required this.yearsOfExperience,
    required this.bio,
    required this.predecessorId,
  });

  final String fullName;
  final String email;
  final String phoneNumber;
  final String certificationId;
  final int yearsOfExperience;
  final String bio;

  /// Lineage anchor: the id of the profile version this verification
  /// supersedes. Only the service may set it (after its lineage guard), and
  /// once set it is part of the immutable payload - a profile cannot travel
  /// without its ancestry.
  final String predecessorId;

  /// Serializes the typed profile to the exact JSON map that gets posted.
  ///
  /// Note: the key order below is lexically deliberate and stable. `logic_hash`
  /// must be computed over byte-identical serialization on the consumer side,
  /// so a deterministic shape (same keys, same order, same `jsonEncode` rules)
  /// is a governance requirement, not cosmetics.
  Map<String, Object> toPayload() => <String, Object>{
        'bio': bio.trim(),
        'certification_id': certificationId.trim(),
        'email': email.trim().toLowerCase(),
        'full_name': fullName.trim(),
        'phone_number': phoneNumber.trim(),
        'predecessor_id': predecessorId.trim(),
        'years_of_experience': yearsOfExperience,
      };
}

/// The "validation exception" from the assessment rubric. Thrown by the
/// submission service whenever any field fails its format / range rules. Any
/// occurrence inside the flow is caught by the service's single error sink and
/// becomes a halting ("quarantined") state - never a silent retry.
class ValidationException implements Exception {
  const ValidationException(this.message);

  final String message;

  @override
  String toString() => 'ValidationException: $message';
}

/// Observable statuses the screen renders. `missingLineage` and `halted` are
/// the two "blocked / quarantined" terminals; `success` is the only green one.
enum SubmissionStatus {
  idle,
  submitting,
  success,
  missingLineage,
  halted,
}

/// Immutable audit record of the last submission attempt, used by the status
/// panel. It decouples the widgets from service internals: the panel only
/// knows how to *render* a record, never how records are made.
class SubmissionRecord {
  const SubmissionRecord({
    required this.status,
    required this.assertion,
    required this.traceId,
    required this.logicHash,
    required this.predecessorId,
    required this.serverEchoJson,
    required this.requestsFired,
    required this.haltedAttempts,
  });

  final SubmissionStatus status;

  /// Human-readable explanation of the current state (halt reason, echo
  /// summary, etc.). Null while idle/submitting.
  final String? assertion;

  /// `trace_id` header value of the last request that actually fired.
  final String? traceId;

  /// `logic_hash` header value of the last request that actually fired.
  final String? logicHash;

  /// `predecessor_id` payload field of the last attempt.
  final String? predecessorId;

  /// Decoded JSON echoed back by httpbin.org (or null before any request).
  final String? serverEchoJson;

  /// Total number of requests that escaped this device (guards sit BEFORE the
  /// counter increments, so 0 is proof that a blocked attempt never fired).
  final int requestsFired;

  /// Total number of halted/quarantined attempts.
  final int haltedAttempts;
}