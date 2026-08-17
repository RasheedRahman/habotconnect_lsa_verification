# LSA Profile Verification - Architecture Explanation

*Narration for the slide deck (400-600 words).*

## 1. Statelessness and the "Byt" boundary

Every visible element of the screen is a small, reusable, stateless widget in
the `byts/` folder - one per form field plus the status panel, demo controls
and submit button. A Byt can only render: it receives its controller, its
validator function, and its callbacks as constructor arguments, and holds no
state. The one StatefulWidget in the app is the screen container, and its
State owns exactly the "pure UI-local state" the standard permits: six
TextEditingControllers for typing, one FocusNode, a Form key, and two demo
toggles.

The boundary is mechanically enforced, not just stylistic. The widget layer
never imports `http`, `uuid`, `crypto`, or `Timer`. Validation, hashing,
lineage checks, and the POST all live in `SubmissionService`; the focus/typing
timer lives in `FrictionLogger`. Widgets route events to services and render
their results; they never interpret them. The screen's only entry point into
the service is a single `submit()` call with the raw form snapshot.

## 2. trace_id, logic_hash, and predecessor_id

Every outbound request carries three governance artifacts.

- **trace_id** is a fresh v4 UUID generated per request inside the service.
  Each attempt is individually correlatable across app logs, gateway logs,
  and server logs, with no reuse across retries.
- **logic_hash** is the SHA-256 hex digest of the exact JSON bytes sent. It is
  computed inside the service on the serialized payload, so either side can
  independently recompute it; any mutation in transit or at rest is
  detectable. Payloads are serialized from the typed `LsaProfile` model with
  stable key order, so the digest is byte-deterministic.
- **predecessor_id** is the lineage anchor: a pointer to the profile version
  this verification supersedes. It is validated non-null/non-empty **before**
  any network I/O. A profile without ancestry is not allowlisted to travel -
  the request is blocked and the UI shows the "missing lineage" state, with
  the request counter still at zero as visible proof nothing fired.

## 3. Fail-closed halting

The submission flow is anomaly-driven: every guard throws toward a single
`_halt()` sink, and no catch path ever recovers silently. Halts, in order:

1. any required field null/empty at submit time,
2. `predecessor_id` missing,
3. any format/range rule failing (thrown as `ValidationException`),
4. a non-2xx API response,
5. any other exception (network error, timeout).

Example halt path: a user pastes "abc" into Years of Experience. The presence
guard passes, the lineage guard passes, then `_buildProfile` throws
`ValidationException`; the `on ValidationException` catch routes into
`_halt()`, the status flips to `halted`, and the UI renders the red
"SUBMISSION HALTED / QUARANTINED" panel with the reason. The request counter
increments only immediately before the POST, so a halted attempt provably
sent nothing. There is no silent retry; a fresh valid submit is the only way
out.

## 4. Friction logging

`FrictionLogger` owns a Timer, not the widget. The screen hands it the Full
Name field's FocusNode and controller once in `initState`. On focus-in the
logger starts a 5-second window; the controller listener (active only while
focused) resets the window on every keystroke; focus-out cancels it. If the
window ever expires, a `{fieldName, timestamp}` event is appended to an
in-memory list and printed as `[FRICTION]` to the console. The Full Name byt
knows nothing about this.

## 5. Why the seams are injectable

`SubmissionService` takes an `http.Client`, UUID generator, clock and
endpoints via its constructor, so the same class runs against httpbin in the
demo and a `MockClient` in tests - which is also why `flutter test` covers
every halt path offline.
