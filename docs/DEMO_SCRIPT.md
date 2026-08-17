# Demo Video - Step-by-Step Recording Guide

Goal: a 2-3 minute video showing all three assessment scenarios in order, plus
the friction log. Target 2:30 - keep narration tight.

## Prerequisites

1. Run the app: `flutter run` (Windows desktop, Chrome, or a phone - whichever
   renders crispest for the camera).
2. Record the app AND the console/IDE output side by side - the `[FRICTION]`
   line and the httpbin echo are visual proof you want on screen. OBS with two
   captures (app window + IDE terminal) works well.
3. Verify httpbin reachability first by doing one successful submit before
   recording. If httpbin is unreachable in your network, you can still record
   scenarios 2 and 3; scenario 1 needs the echo (a retry usually succeeds).
4. Have the three scenario controls visible on screen:
   - Demo controls card: "Include predecessor_id" ON, "Force API failure" OFF.
5. Pre-fill tip: do NOT pre-fill fields - type them on camera, it only takes
   ~20 seconds and shows the form works.

## Recording script (3 scenarios + friction)

### Intro (~15s) - on the empty form
> "This is HabotConnect's LSA Profile Verification screen. Every submit is
> fail-closed, traced with a fresh UUID, and content-hashed with SHA-256."

### Scenario 1 - Valid submission (~45s)
1. Fill all six fields (Full Name, Email, Phone, Certification ID, Years,
   Bio).
2. Confirm "Include predecessor_id" is ON - the anchor is
   `rec_2023_LSA_0042`.
3. Tap **Verify & Submit LSA Profile**.
4. Narrate while the status panel updates: the request goes to
   `https://httpbin.org/post`, which echoes the payload and headers back.
5. Point at the screen: green **VERIFIED & SUBMITTED**, and the trace_id,
   logic_hash, predecessor_id lines, then the server echo showing the
   `"json"` payload arriving intact. Zoom the cursor along the 64-char hash.
6. Say: "The SHA-256 digest is computed over the exact bytes we sent, so a
   verifier can recompute it and detect any mutation."

### Scenario 2 - Missing lineage (~30s)
1. Flip **"Include predecessor_id (lineage)" OFF**.
2. Tap **Verify & Submit** again.
3. Point at the panel: amber **REQUEST BLOCKED - MISSING LINEAGE**, and the
   counter "requests fired: 0".
4. Say: "The lineage guard runs before any network I/O - the counter proves
   zero requests left the device. No ancestry, no submission."

### Scenario 3 - Fail-closed error state (~35s)
Part A - invalid field:
1. Turn lineage back ON. Clear the Email field and type `not-an-email`.
2. Tap **Verify & Submit**.
3. Point at the red **SUBMISSION HALTED / QUARANTINED** panel with the
   "Validation exception" reason and the inline field error.
4. Say: "Any validation exception is a hard halt - no partial data, no silent
   retry."

Part B - API failure (optional, adds ~15s):
1. Flip **"Force API failure" ON** and fix the email to a valid one.
2. Tap **Verify & Submit**.
3. The request fires against `httpbin.org/status/500`, and the panel halts
   with "API responded with non-2xx status 500 - quarantine."

### Friction logging (~20s)
1. Tap into Full Name, wait ~6 seconds, do nothing.
2. The console prints `[FRICTION] Full Name left idle 5s -> ...` and the
   footer counter increments.
3. Say: "FrictionLogger owns the timer; the widget owns nothing - a 5-second
   idle window while focused is flagged, and every keystroke resets it."

### Outro (~5s)
> "Stateless byts, fail-closed submission, traced and hashed wire format -
> that's the HabotConnect verification pipeline."

## Post-production
- Keep one continuous take per scenario so the grader can see the state
  transition (blocked -> halted -> success) without cuts.
- If you pause, cut before the pause and restart on a fresh tap - the service
  is stateless between submits.
- Optional overlay text: "trace_id = fresh UUID per request",
  "logic_hash = SHA-256(payload)", "predecessor_id = lineage anchor".
