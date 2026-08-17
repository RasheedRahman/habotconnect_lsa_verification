# Slide Deck Outline (15 slides)

## 1. Title
- LSA Profile Verification Screen - HabotConnect
- Your full name / email / phone / candidate role

## 2. Problem Context
- Parents hire Learning Support Assistants for children with learning difficulties
- An LSA profile must be verified before it goes live
- Assessment focus: UI discipline, data lineage, and fail-closed security

## 3. The "Byt" Standard
- Atomic, stateless widgets - one file per field, zero business logic inside
- Controllers for typing are the only widget-tree state; everything else lives in services

## 4. Architecture Overview
- Widget tree -> SubmissionService + FrictionLogger -> model -> HTTP
- Services injected from the composition root; ChangeNotifier drives the UI

## 5. Form Surface (Demo Screen)
- Six Material 3 fields + submit button
- Live status panel shows trace_id, logic_hash, predecessor_id and server echo

## 6. API & Data Governance
- POST JSON to https://httpbin.org/post (real, echoable mock)
- trace_id: fresh v4 UUID per request - correlatable end to end
- logic_hash: SHA-256 hex digest of the exact payload bytes - detects mutation

## 7. Lineage Validation (predecessor_id)
- The payload cannot exist without its ancestry pointer
- Checked BEFORE any network I/O; missing -> request blocked, 0 requests fired
- Enables immutable, append-only version history on the backend

## 8. Fail-Closed Submission
- Five hard halt triggers: empty field, missing lineage, validation exception, non-2xx, system exception
- Single `_halt()` sink; no partial data, no silent retry
- Status panel renders "SUBMISSION HALTED / QUARANTINED"

## 9. Friction Logging
- FrictionLogger owns the Timer; the Full Name byt owns nothing
- 5-second idle window on focus; keystrokes reset it; focus-out cancels it
- Events logged in-memory and to console as `[FRICTION]` lines

## 10. Test Scenario 1 - Valid Submission
- All fields filled, lineage present -> green VERIFIED & SUBMITTED
- httpbin echoes payload + both governance headers back intact

## 11. Test Scenario 2 - Missing Lineage
- predecessor_id empty -> request blocked before firing
- "requests fired: 0" is the visible proof

## 12. Test Scenario 3 - Fail-Closed Errors
- Invalid field / forced 500 -> red QUARANTINED state with reason
- Counters prove no bytes left the device on halted attempts

## 13. Demo Video
- Embedded 2-3 minute recording of scenarios 1 -> 2 -> 3 + friction log
- (See docs/DEMO_SCRIPT.md for the exact take-by-take script)

## 14. Tech Stack & Testability
- Flutter + Material 3; http, uuid, crypto; ChangeNotifier (no heavy state mgmt)
- Injectable client/UUID/clock -> full offline test coverage (`flutter test`)

## 15. Closing & Questions
- Stateless byts, traced + hashed wire format, fail-closed by default
- Thank you - questions welcome
