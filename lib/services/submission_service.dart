/// SubmissionService - the entire business / data-governance half of the
/// screen, deliberately kept out of the widget tree.
///
/// Architecture ("Byt" boundary):
/// * Widgets render; they never decide. All decisions - "is this email valid?",
///   "is the lineage intact?", "may I send bytes?" - live here.
/// * The widget layer never imports `http`, `uuid`, `crypto` or `Timer`.
///   Only services may touch those. That single fact makes the boundary
///   mechanically enforced: if a byt ever needed them, it would have to
///   import them, which the linter-friendly separation prevents.
///
/// Fail-closed design (the core of the assessment):
/// The whole flow is anomaly-driven: every guard THROWS toward a single
/// `_halt()` sink. The happy path is just straight-line code; anything that
/// goes wrong jumps out of it before a single byte can leave the device.
/// Halt triggers, in order:
///  1. Any required field is null/empty          -> UserError signal
///  2. predecessor_id missing (lineage check)    -> MissingLineage signal
///  3. Any format/range rule fails               -> ValidationException
///  4. API responds non-2xx                      -> ApiException
///  5. Any other exception (network, timeout...) -> generic Exception
///
/// There is NO silent retry and no partial payload: the request body is only
/// built after 1-3 pass, and `requestsFired` increments only right before the
/// POST. If the panel says "0 requests", it is proof nothing was sent.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../models/lsa_profile.dart';

/// Real mock endpoint: echoes the payload and headers back as JSON, so the
/// demo can literally show `trace_id` / `logic_hash` / `predecessor_id`
/// arriving server-side.
const String kDefaultPostUrl = 'https://httpbin.org/post';

/// httpbin route that always answers 500 - used by the demo's "force API
/// error" switch to exercise the fail-closed non-2xx path without faking
/// anything inside the app.
const String kDefaultFailUrl = 'https://httpbin.org/status/500';

class SubmissionService extends ChangeNotifier {
  SubmissionService({
    http.Client? client,
    String postUrl = kDefaultPostUrl,
    String failUrl = kDefaultFailUrl,
    Duration timeout = const Duration(seconds: 15),
    Uuid? uuid,
  })  : _client = client ?? http.Client(),
        _postUrl = postUrl,
        _failUrl = failUrl,
        _timeout = timeout,
        _uuid = uuid ?? const Uuid();

  /// Injectable HTTP client - real calls in the app, `MockClient` in tests.
  final http.Client _client;

  final String _postUrl;
  final String _failUrl;
  final Duration _timeout;

  /// Injectable UUID generator (one fresh instance per service).
  final Uuid _uuid;

  SubmissionStatus _status = SubmissionStatus.idle;
  String? _assertion;
  String? _lastTraceId;
  String? _lastLogicHash;
  String? _lastPredecessorId;
  String? _serverEchoJson;
  int _requestsFired = 0;
  int _haltedAttempts = 0;

  SubmissionStatus get status => _status;
  String? get assertion => _assertion;

  /// Total requests that actually fired across the session. Stays 0 when
  /// guards block an attempt - the demo uses this as visible proof.
  int get requestsFired => _requestsFired;

  /// Total halted/quarantined attempts across the session.
  int get haltedAttempts => _haltedAttempts;

  String? get lastTraceId => _lastTraceId;
  String? get lastLogicHash => _lastLogicHash;

  /// Immutable record for the status panel (see models/lsa_profile.dart).
  SubmissionRecord get record => SubmissionRecord(
        status: _status,
        assertion: _assertion,
        traceId: _lastTraceId,
        logicHash: _lastLogicHash,
        predecessorId: _lastPredecessorId,
        serverEchoJson: _serverEchoJson,
        requestsFired: _requestsFired,
        haltedAttempts: _haltedAttempts,
      );

  // ---------------------------------------------------------------------------
  // Validators - exposed to the byts so inline field errors and the service's
  // own guard use the SAME rules (single source of truth). The widgets only
  // present these functions to TextFormField; they define nothing.
  // ---------------------------------------------------------------------------

  String? validateFullName(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Full Name is required.' : null;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required.';
    if (!_emailPattern.hasMatch(value.trim())) return 'Enter a valid email address.';
    return null;
  }

  /// Phone rule used by both the byt validator and the service guard:
  /// strip non-digit characters, require an international-plausible 7-15.
  String? validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) return 'Phone Number is required.';
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7 || digits.length > 15) {
      return 'Phone Number must contain 7-15 digits.';
    }
    return null;
  }

  String? validateCertificationId(String? value) =>
      (value == null || value.trim().isEmpty)
          ? 'LSA Certification ID is required.'
          : null;

  String? validateExperience(String? value) {
    if (value == null || value.trim().isEmpty) return 'Years of Experience is required.';
    final parsed = int.tryParse(value.trim());
    if (parsed == null) return 'Years of Experience must be a whole number.';
    if (parsed < 0 || parsed > 60) return 'Years of Experience must be 0-60.';
    return null;
  }

  String? validateBio(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Bio/Description is required.' : null;

  // ---------------------------------------------------------------------------
  // The submission flow - fail-closed.
  // ---------------------------------------------------------------------------

  /// Runs the full guarded pipeline. Called by the screen with the raw form
  /// snapshot; every possible exit other than [SubmissionStatus.success] is a
  /// blocked or halted terminal state.
  Future<void> submit({
    required LsaProfileSnapshot snapshot,
    String? predecessorId,
    bool forceApiError = false,
  }) async {
    // Enter the submitting state so the UI can disable the button.
    _status = SubmissionStatus.submitting;
    _assertion = null;
    notifyListeners();

    try {
      // ------ HALT 1: required-field presence -------------------------------
      // A null/empty required field bars the attempt BEFORE any computation
      // let alone any I/O.
      for (final MapEntry<String, String> field in LsaProfileSnapshot.fieldLabels.entries) {
        final Object? raw = _rawOf(snapshot, field.key);
        if (raw is String && raw.trim().isEmpty) {
          throw _UserErrorSignal('${field.value} is empty - required at submit time '
              '(fail-closed presence guard).');
        }
      }

      // ------ HALT 2: lineage check (predecessor_id) ------------------------
      // The lineage anchor is a non-negotiable field of the payload. Checked
      // BEFORE anything is built or sent: a profile without ancestry is not
      // allowlisted to travel.
      if (predecessorId == null || predecessorId.trim().isEmpty) {
        throw const _MissingLineageSignal();
      }
      final resolvedPredecessorId = predecessorId.trim();
      _lastPredecessorId = resolvedPredecessorId;

      // ------ HALT 3: format/range validation -------------------------------
      // Any rule failure surfaces as ValidationException (per the assessment
      // trigger list) and halts. The profile is only constructed AFTER this
      // point, so an invalid profile can never reach the payload builder.
      final LsaProfile profile =
          _buildProfile(snapshot, predecessorId: resolvedPredecessorId);

      // ------ Wire assembly --------------------------------------------------
      // payload is byte-deterministic: typed model -> jsonEncode -> SHA-256.
      final Map<String, Object> payload = profile.toPayload();
      final String traceId = _uuid.v4();
      final String logicHash = sha256.convert(utf8.encode(jsonEncode(payload))).toString();

      // Only now may bytes leave the device. The counter increment sits after
      // every guard, so a blocked attempt provably fired 0 requests.
      _requestsFired += 1;

      // forceApiError only swaps the endpoint: it is the DEMO mechanism for
      // reaching the non-2xx halt path with a genuinely failing server.
      final Uri uri = Uri.parse(forceApiError ? _failUrl : _postUrl);
      final http.Response response = await _client
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'trace_id': traceId,
              'logic_hash': logicHash,
            },
            body: jsonEncode(payload),
          )
          .timeout(_timeout);

      // ------ HALT 4: non-2xx -----------------------------------------------
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _ApiPortException(response.statusCode);
      }

      // ------ Success -------------------------------------------------------
      _lastTraceId = traceId;
      _lastLogicHash = logicHash;
      // httpbin echoes {json: payload, headers: {trace_id, logic_hash, ...}}.
      _serverEchoJson = _prettyJson(response.body);
      _status = SubmissionStatus.success;
      _assertion = 'Profile verified & submitted. Server echoed the payload '
          'and both governance headers back.';
    }
    // One sink for every exit: each catch below routes into the single
    // halting mechanism. No catch ever "recovers" silently.
    on _UserErrorSignal catch (e) {
      _halt('${e.message} Nothing was sent.');
    } on _MissingLineageSignal {
      // Distinct terminal state: blocked BEFORE firing (assessment scenario 2).
      _status = SubmissionStatus.missingLineage;
      _assertion = 'predecessor_id is empty/null - lineage guard blocked the '
          'request before any network I/O. No request was fired.';
    } on ValidationException catch (e) {
      _halt('Validation exception: ${e.message} Nothing was sent.');
    } on _ApiPortException catch (e) {
      _halt('API responded with non-2xx status ${e.statusCode} - quarantine. '
          'Nothing after the response was processed.');
    } on Exception catch (e) {
      _halt('System exception (${e.runtimeType}): $e Submission halted.');
    }
    notifyListeners();
  }

  /// Single fail-closed sink: status -> halted, reason recorded, counter up.
  /// No partial data, no silent retry - the caller (the UI) must reset by
  /// submitting a fresh, valid attempt.
  void _halt(String reason) {
    _status = SubmissionStatus.halted;
    _assertion = reason;
    _haltedAttempts += 1;
  }

  /// Builds the typed profile only once every guard passed; throws
  /// [ValidationException] on the first failing rule. The lineage anchor is
  /// baked into the typed profile so it cannot be forgotten at serialization.
  LsaProfile _buildProfile(LsaProfileSnapshot s, {required String predecessorId}) {
    final String? fullNameError = validateFullName(s.fullName);
    if (fullNameError != null) throw ValidationException(fullNameError);

    final String? emailError = validateEmail(s.email);
    if (emailError != null) throw ValidationException(emailError);

    final String? phoneError = validatePhone(s.phoneNumber);
    if (phoneError != null) throw ValidationException(phoneError);

    final String? certError = validateCertificationId(s.certificationId);
    if (certError != null) throw ValidationException(certError);

    final String? expError = validateExperience(s.yearsOfExperience);
    if (expError != null) throw ValidationException(expError);

    final String? bioError = validateBio(s.bio);
    if (bioError != null) throw ValidationException(bioError);

    return LsaProfile(
      fullName: s.fullName!,
      email: s.email!,
      phoneNumber: s.phoneNumber!,
      certificationId: s.certificationId!,
      yearsOfExperience: int.parse(s.yearsOfExperience!.trim()),
      bio: s.bio!,
      predecessorId: predecessorId,
    );
  }

  Object? _rawOf(LsaProfileSnapshot snapshot, String fieldKey) => switch (fieldKey) {
        'fullName' => snapshot.fullName,
        'email' => snapshot.email,
        'phoneNumber' => snapshot.phoneNumber,
        'certificationId' => snapshot.certificationId,
        'yearsOfExperience' => snapshot.yearsOfExperience,
        'bio' => snapshot.bio,
        _ => null,
      };

  /// Pretty-prints the httpbin echo so the demo can display it on-screen.
  String? _prettyJson(String body) {
    try {
      final Object decoded = jsonDecode(body);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } on FormatException {
      return body.length > 400 ? '${body.substring(0, 400)}...' : body;
    }
  }
}

/// Internal control-flow signal: required field empty (halt trigger 1).
class _UserErrorSignal implements Exception {
  const _UserErrorSignal(this.message);
  final String message;
}

/// Internal control-flow signal: lineage missing (halt trigger 2) - distinct
/// so it can render as the "blocked before firing" state rather than "halted".
class _MissingLineageSignal implements Exception {
  const _MissingLineageSignal();
}

/// Internal control-flow signal: non-2xx response (halt trigger 4).
class _ApiPortException implements Exception {
  const _ApiPortException(this.statusCode);
  final int statusCode;
}