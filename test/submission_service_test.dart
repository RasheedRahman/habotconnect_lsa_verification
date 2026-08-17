/// Unit tests for the fail-closed SubmissionService pipeline, using
/// package:http/testing MockClient - no real network, fast, deterministic.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:habotconnect_lsa_verification/models/lsa_profile.dart';
import 'package:habotconnect_lsa_verification/services/submission_service.dart';

LsaProfileSnapshot _validSnapshot() => const LsaProfileSnapshot(
      fullName: 'Sarah Mitchell',
      email: 'sarah@example.com',
      phoneNumber: '+44 7700 900123',
      certificationId: 'NTF-2024-11342',
      yearsOfExperience: '9',
      bio: 'Dyslexia and ADHD support specialist.',
    );

void main() {
  test('valid submission sends trace_id, logic_hash and predecessor_id',
      () async {
    late http.Request captured;
    final http.Client client = MockClient((http.Request request) async {
      captured = request;
      return http.Response('{}', 200);
    });
    final SubmissionService service = SubmissionService(client: client);

    await service.submit(
      snapshot: _validSnapshot(),
      predecessorId: 'rec_2023_LSA_0042',
    );

    expect(service.status, SubmissionStatus.success);
    expect(captured.url.host, 'httpbin.org');

    // trace_id: fresh UUID per request, echoed on the wire as a header.
    expect(captured.headers['trace_id'], service.lastTraceId);
    expect(captured.headers['trace_id'], isNotEmpty);

    // logic_hash: 64-hex-char SHA-256 of the exact payload bytes.
    expect(captured.headers['logic_hash'], service.lastLogicHash);
    expect(captured.headers['logic_hash'], matches(RegExp(r'^[0-9a-f]{64}$')));

    // Lineage anchor must ride inside the payload.
    final Map<String, dynamic> body =
        jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body['predecessor_id'], 'rec_2023_LSA_0042');
    expect(body['years_of_experience'], 9);
  });

  test('missing predecessor_id blocks the request BEFORE it fires', () async {
    int fired = 0;
    final http.Client client = MockClient((http.Request request) async {
      fired++;
      return http.Response('{}', 200);
    });
    final SubmissionService service = SubmissionService(client: client);

    await service.submit(snapshot: _validSnapshot(), predecessorId: '   ');

    expect(service.status, SubmissionStatus.missingLineage);
    expect(fired, 0, reason: 'no request may escape when lineage is missing');
    expect(service.requestsFired, 0);
  });

  test('invalid email halts fail-closed with a ValidationException', () async {
    int fired = 0;
    final http.Client client = MockClient((http.Request request) async {
      fired++;
      return http.Response('{}', 200);
    });
    final SubmissionService service = SubmissionService(client: client);

    await service.submit(
      snapshot: const LsaProfileSnapshot(
        fullName: 'Sarah Mitchell',
        email: 'not-an-email',
        phoneNumber: '+44 7700 900123',
        certificationId: 'NTF-2024-11342',
        yearsOfExperience: '9',
        bio: 'Dyslexia support specialist.',
      ),
      predecessorId: 'rec_2023_LSA_0042',
    );

    expect(service.status, SubmissionStatus.halted);
    expect(service.assertion, contains('Validation exception'));
    expect(fired, 0);
    expect(service.haltedAttempts, 1);
  });

  test('empty required field halts fail-closed', () async {
    int fired = 0;
    final http.Client client = MockClient((http.Request request) async {
      fired++;
      return http.Response('{}', 200);
    });
    final SubmissionService service = SubmissionService(client: client);

    await service.submit(
      snapshot: const LsaProfileSnapshot(
        fullName: '',
        email: 'sarah@example.com',
        phoneNumber: '+44 7700 900123',
        certificationId: 'NTF-2024-11342',
        yearsOfExperience: '9',
        bio: 'Dyslexia support specialist.',
      ),
      predecessorId: 'rec_2023_LSA_0042',
    );

    expect(service.status, SubmissionStatus.halted);
    expect(service.assertion, contains('Full Name'));
    expect(fired, 0);
  });

  test('non-2xx API response halts fail-closed', () async {
    final http.Client client =
        MockClient((http.Request request) async => http.Response('boom', 500));
    final SubmissionService service = SubmissionService(client: client);

    await service.submit(
      snapshot: _validSnapshot(),
      predecessorId: 'rec_2023_LSA_0042',
    );

    expect(service.status, SubmissionStatus.halted);
    expect(service.assertion, contains('non-2xx'));
    expect(service.requestsFired, 1, reason: 'the request fired, then halted');
  });

  test('exception from the server transport halts fail-closed', () async {
    final http.Client client = MockClient(
      (http.Request request) async => throw http.ClientException('reset'),
    );
    final SubmissionService service = SubmissionService(client: client);

    await service.submit(
      snapshot: _validSnapshot(),
      predecessorId: 'rec_2023_LSA_0042',
    );

    expect(service.status, SubmissionStatus.halted);
    expect(service.assertion, contains('System exception'));
  });
}