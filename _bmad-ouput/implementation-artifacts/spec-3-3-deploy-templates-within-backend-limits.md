---
title: 'Story 3.3: Deploy Templates Within Backend Limits'
type: 'feature'
created: '2026-11-29'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - 'docs/harness/verification.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Template deployment allows `padLength` up to 12 instead of Backend's `1–8` limit, lacks list-mode ID normalization, lacks an in-flight duplicate-submit guard, omits `total` in result summary, and batch generation does not honestly state that Backend currently ignores custom prefix/model behavior.

**Approach:** Enforce `1–100` normalized IDs in list mode, `<= 100` range and `padLength` `1–8` in range mode, add a stateful `_DeployTemplateDialog` with in-flight guard and inline error/result reporting (`total`, `succeeded`, `failed`, per-device reasons), and add honest copy in `_showBatchGenerateDialog`.

## Boundaries & Constraints

**Always:** Enforce `1 <= ids.length <= 100` normalized IDs in list mode; enforce `1 <= (end - start + 1) <= 100` and `1 <= padLength <= 8` in range mode before calling `deployTemplate`; block duplicate submission while in flight; display `total`, `succeeded`, `failed`, and per-device reasons for full, partial, and total failure; keep batch-generation copy honest about Backend prefix/model behavior.

**Never:** Change Backend or Web; send any `deployTemplate` request outside Backend bounds; disturb Story 3.1/3.2 or unrelated dirty files.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| List mode bounds | 0 or >100 IDs vs valid 1–100 IDs | Normalizes (trim/uppercase/dedup); blocks <1 or >100 with inline error | No API call when invalid |
| Range mode bounds | `padLength` 0 or 9..12, `end < start`, or range >100 | Blocks with inline validation error | No API call when invalid |
| Deploy results | Full, partial, or total failure response | Shows `total`, `succeeded`, `failed`, and per-device reasons | In-flight guard blocks double-tap |
| Batch generate copy | Open batch-generate dialog | Displays honest note that server may ignore requested prefix/model | Preserves existing generate call |

</frozen-after-approval>

## Code Map

- `lib/services/system_staff_api_service.dart` -- normalize `deployTemplate` response while preserving per-device `results` on total failure.
- `lib/screens/system_staff/system_staff_devices_screen.dart` -- replace `_showDeployTemplateDialog` with `_DeployTemplateDialog` enforcing bounds, in-flight guard, and full/partial/total-failure display; add honest copy to `_showBatchGenerateDialog`.
- `test/system_staff_devices_flow_test.dart` -- add Story 3.3 boundary, duplicate-submit, partial/total-failure, and batch-copy tests.

## Tasks & Acceptance

**Execution:**
- [x] `lib/services/system_staff_api_service.dart` -- normalize `deployTemplate`.
- [x] `lib/screens/system_staff/system_staff_devices_screen.dart` -- implement `_DeployTemplateDialog` and honest batch-generation copy.
- [x] `test/system_staff_devices_flow_test.dart` -- add Story 3.3 tests.

**Acceptance Criteria:**
- Given list-mode deployment, when device IDs are entered, then Mobile enforces 1–100 normalized IDs.
- Given range-mode deployment, when prefix, range, and padding are entered, then Mobile enforces a valid range of at most 100 devices and `padLength` from 1 through 8.
- Given Backend returns total, succeeded, failed, and per-device results, when deployment finishes, then full, partial, and total failure states remain visible with per-device reasons.
- Given batch generation is shown, when copy describes the outcome, then it does not promise prefix/model behavior that Backend currently ignores.
- Given regression fixtures, when boundary and partial-failure tests run, then no request outside the Backend deployment contract is sent.

## Implementation Notes

- Test seam: `SystemStaffApiService.deployTemplate` via `_FakeDevicesApi` in `test/system_staff_devices_flow_test.dart`.

## Spec Change Log

## Review Triage Log

- 2026-11-29: Task-scoped diff review on `lib/screens/system_staff/system_staff_devices_screen.dart` (template deploy & batch generate hunks), `lib/services/system_staff_api_service.dart` (`deployTemplate`), and `test/system_staff_devices_flow_test.dart` passed with no blockers.

## Verification

- `flutter test --no-pub test/system_staff_devices_flow_test.dart --reporter expanded`: **PASS** (9 passed / 0 failed, pure parser + mocked HTTP + fake API).
- Physical device / real Backend verification: **CHƯA XÁC MINH** (deferred to Epic 4).
