---
title: 'Story 2.2: Confirm Receipt Once and Retry Safely'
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

**Problem:** The current return receipt dialog pops immediately before calling `confirmReturnReceipt`, has no in-flight guard, has no inspection presets or 500-character limit, and loses the operator's inspection note on failure.

**Approach:** Move receipt submission inside a stateful confirmation dialog with inspection presets, a 500-character limit, hardware-versus-financial consequence labeling, an in-flight guard that blocks duplicate taps and dismissal while active, and inline error preservation for safe retry.

## Boundaries & Constraints

**Always:** Enforce `maxLength: 500` on the inspection note; disable confirm/cancel and block back/barrier dismissal while submission is in flight; preserve the dialog and note on error with the Backend message; reject `success: false` envelopes in `SystemStaffApiService.confirmReturnReceipt`; reload the queue after a confirmed receipt.

**Never:** Change Backend or Web; implement Story 2.3 read-only result mode or financial breakdown rendering; disturb Story 2.1 pagination or unrelated dirty files.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Open confirm dialog | Pending return row | Shows inspection presets, 500-char note field, and hardware-vs-financial label | Disposed controller on close |
| Preset & length limit | Tap preset or type >500 chars | Preset populates note; input is capped at 500 characters | Trimmed note sent on submit |
| In-flight guard | Tap confirm repeatedly or tap cancel/back while pending | Only one `confirmReturnReceipt` call runs; buttons disabled, busy indicator shown, dialog stays open | Back/dismiss blocked while in flight |
| Failure then retry | First call throws `ApiException` or transport error; second succeeds | Dialog stays open with exact note and Backend error message; retry sends the same note once and refreshes list on success | `success: false` throws `ApiException` |

</frozen-after-approval>

## Code Map

- `lib/services/system_staff_api_service.dart` -- normalize `confirmReturnReceipt` via `_requireSuccessfulAction` so `success: false` envelopes surface as `ApiException`.
- `lib/screens/system_staff/system_staff_returns_screen.dart` -- replace immediate-pop `showDialog` with stateful `_ReturnReceiptDialog` owning presets, 500-char limit, in-flight guard, and retryable error state.
- `test/system_staff_returns_flow_test.dart` -- add focused Story 2.2 service/widget tests for presets, 500-char cap, in-flight double-tap/close guard, and failure-then-retry note preservation.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_returns_flow_test.dart` -- add failing tests for Story 2.2 confirmation guard, presets/500-char cap, and failure-then-retry.
- [x] `lib/services/system_staff_api_service.dart` -- route `confirmReturnReceipt` through `_requireSuccessfulAction`.
- [x] `lib/screens/system_staff/system_staff_returns_screen.dart` -- implement `_ReturnReceiptDialog` with presets, 500-char cap, in-flight guard, and retryable error banner.

**Acceptance Criteria:**
- Given a pending receipt, when the confirmation dialog opens, then it provides inspection presets, accepts at most 500 characters, and labels the hardware-versus-financial consequence.
- Given submission is in flight, when the operator taps confirmation again or tries to close the dialog, then no second request is sent and busy/disabled feedback is visible.
- Given Backend rejects or transport fails, when the request completes with error, then the dialog and note remain for retry and the Backend message is shown.
- Given focused widget tests, when failure then retry is simulated, then the same note is submitted once per attempt and duplicate-submit assertions pass.

## Implementation Notes

- Test seam: `SystemStaffReturnsApi.confirmReturnReceipt` via `_FakeReturnsApi` for widget tests and `SystemStaffApiService.confirmReturnReceipt` with `MockClient` for HTTP envelope verification.

## Spec Change Log

## Review Triage Log

- 2026-11-29: Task-scoped diff review on `lib/screens/system_staff/system_staff_returns_screen.dart`, `lib/services/system_staff_api_service.dart` (`confirmReturnReceipt`), and `test/system_staff_returns_flow_test.dart` passed with no blockers.

## Verification

- `flutter test --no-pub test/system_staff_returns_flow_test.dart --reporter expanded`: **PASS** (7 passed / 0 failed, mocked HTTP + fake API).
- Physical device / real Backend verification: **CHƯA XÁC MINH** (deferred to Epic 4).
