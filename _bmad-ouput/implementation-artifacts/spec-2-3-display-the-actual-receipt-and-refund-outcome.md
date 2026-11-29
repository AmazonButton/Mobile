---
title: 'Story 2.3: Display the Actual Receipt and Refund Outcome'
type: 'feature'
created: '2026-11-29'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - 'docs/harness/verification.md'
  - '_bmad-ouput/implementation-artifacts/epic-2-context.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** After confirming receipt, the dialog closes immediately and hides the returned device inventory state, movement/rental completion data, and deposit-refund details. Received rows also cannot be reopened in read-only result mode.

**Approach:** Keep `_ReturnReceiptDialog` open in a read-only result mode after confirmation succeeds, render hardware/inventory outcome separately from financial deposit-refund outcome without fabricating missing fields, and allow received rows to reopen the same read-only result view.

## Boundaries & Constraints

**Always:** Separate hardware/inventory state from financial deposit-refund state visually and semantically; render returned `button`, `movement`, `rental`, and `depositRefund` fields when present; handle absent optional fields without crashes or fabricated statuses; keep confirmation controls hidden in result mode and on received rows.

**Never:** Change Backend or Web; fabricate `PENDING_APPROVAL` or other refund statuses when `depositRefund` is absent; disturb Story 2.1/2.2 behavior or unrelated dirty files.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Confirmation succeeds | Backend returns `button`, `movement`, `rental`, `depositRefund` | Dialog stays open in result mode showing hardware/inventory section and separate financial refund section | Queue refreshes on close |
| Pending approval refund | Hardware received, `depositRefund.status == 'PENDING_APPROVAL'` | Technical and financial sections are visibly and semantically separate | No implication that refund is completed |
| Reopen received row | Row with `status != 'PENDING_RECEIPT'` | Button opens read-only result dialog with no confirm action | Missing nested fields handled safely |
| Absent optional fields | Success or received payload omits `button`/`movement`/`rental`/`depositRefund` | Displays available fields and honest unavailable fallback without crash or fabricated status | No null exceptions |

</frozen-after-approval>

## Code Map

- `lib/screens/system_staff/system_staff_returns_screen.dart` -- extend `_ReturnReceiptDialog` to transition into result mode on confirmation success and support `initialResult` read-only viewing from received rows.
- `test/system_staff_returns_flow_test.dart` -- update Story 2.2 close expectation for result mode and add Story 2.3 tests for result-mode rendering, hardware/financial separation, received-row read-only reopen, and absent optional fields.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_returns_flow_test.dart` -- add failing tests for Story 2.3 result mode, hardware-vs-financial separation, received-row read-only reopen, and missing optional fields.
- [x] `lib/screens/system_staff/system_staff_returns_screen.dart` -- implement result mode in `_ReturnReceiptDialog` and read-only view trigger on received rows.

**Acceptance Criteria:**
- Given confirmation succeeds, when Backend returns button, movement/rental completion, and deposit-refund data, then the dialog remains open in result mode and shows inventory state, receipt state, refund code, amount, and status.
- Given hardware receipt is complete but refund is `PENDING_APPROVAL`, when the result renders, then technical and financial states are visually and semantically separate.
- Given a received row with result data, when the operator reopens it, then Mobile presents a read-only result without exposing confirmation again.
- Given success fixtures with optional fields absent, when widget tests render the result, then missing optional data is handled without fabricated values or crashes.

## Implementation Notes

- Test seam: `SystemStaffReturnsApi` via `_FakeReturnsApi` in `test/system_staff_returns_flow_test.dart`.

## Spec Change Log

## Review Triage Log

- 2026-11-29: Task-scoped diff review on `lib/screens/system_staff/system_staff_returns_screen.dart` and `test/system_staff_returns_flow_test.dart` passed with no blockers.

## Verification

- `flutter test --no-pub test/system_staff_returns_flow_test.dart --reporter expanded`: **PASS** (9 passed / 0 failed, mocked HTTP + fake API).
- Physical device / real Backend verification: **CHƯA XÁC MINH** (deferred to Epic 4).
