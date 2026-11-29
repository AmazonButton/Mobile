---
title: 'Story 4.1: Run a Fail-Closed SYSTEM_STAFF E2E Journey'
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

**Problem:** Mobile lacks an isolated, fail-closed `SYSTEM_STAFF` end-to-end journey covering staff workspace routing and the three synchronized workflows (Warranty, Rental Return, Device Warehouse/Templates).

**Approach:** Add a pure fail-closed E2E guard (`StaffE2eGuard`) + unit tests, and `integration_test/system_staff_e2e_test.dart` that fails closed before any login or mutation when mutation opt-in is absent, host is non-local, or any seeded fixture is missing, and never prints secrets.

## Boundaries & Constraints

**Always:** Fail closed before login or mutation if `STAFF_E2E_ALLOW_MUTATION != 'true'`, host is outside `{'127.0.0.1', 'localhost', '10.0.2.2'}`, or required fixtures are empty; never print tokens or secrets; record unrun external steps as `CHƯA XÁC MINH` with exact unlock conditions.

**Never:** Change Backend or Web; run mutations against remote/production hosts; mark unexecuted live-Backend steps as passed.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Missing opt-in / bad host / missing fixture | `allowMutation != true`, remote host, or empty token/IDs | `StaffE2eGuard.validate` throws before login/mutation | Error message contains no secret |
| Valid local config | Localhost/10.0.2.2 + opt-in + seeded IDs | Guard passes; E2E exercises routing, warranty, return, and devices | Bounded waits without infinite settle |
| No local Backend / Android target | Current environment lacks running local Backend & Android device | Guard unit tests pass; live E2E step recorded as `CHƯA XÁC MINH` with unlock condition | Honest status |

</frozen-after-approval>

## Code Map

- `lib/services/staff_e2e_guard.dart` -- pure fail-closed validator for local host allowlist, mutation opt-in, and required fixture keys (no secret echoing).
- `integration_test/system_staff_e2e_test.dart` -- isolated `SYSTEM_STAFF` E2E journey for routing, warranty, return receipt, and device warehouse.
- `test/system_staff_e2e_guard_test.dart` -- focused unit tests for `StaffE2eGuard` fail-closed behavior.

## Tasks & Acceptance

**Execution:**
- [x] `lib/services/staff_e2e_guard.dart` -- implement fail-closed config validator.
- [x] `test/system_staff_e2e_guard_test.dart` -- verify fail-closed guard without echoing secrets.
- [x] `integration_test/system_staff_e2e_test.dart` -- implement isolated `SYSTEM_STAFF` E2E journey.

**Acceptance Criteria:**
- Given mutation opt-in is absent, the API host is outside the local allowlist, or any fixture is missing, when the E2E suite starts, then it fails before login or mutation and prints no secret.
- Given authorized local configuration and seeded data, when the journey runs, then it verifies Staff workspace routing, one representative warranty transition, one return receipt, and one device warehouse/template operation.
- Given a step cannot run because an external fixture is unavailable, when results are recorded, then that step is `CHƯA XÁC MINH` with its exact unlock condition rather than marked passed.

## Implementation Notes

## Spec Change Log

## Review Triage Log

- 2026-11-29: Task-scoped diff review on `lib/services/staff_e2e_guard.dart`, `test/system_staff_e2e_guard_test.dart`, and `integration_test/system_staff_e2e_test.dart` passed with no blockers.

## Verification

- `flutter test --no-pub test/system_staff_e2e_guard_test.dart --reporter expanded`: **PASS** (4 passed / 0 failed).
- Live `integration_test/system_staff_e2e_test.dart` against local Backend + Android device: **CHƯA XÁC MINH** (no Android device/emulator online in `flutter devices` and no running local Backend with seeded `STAFF_E2E_*` fixtures). Unlock condition: start isolated local Backend + Android target, then run `flutter test --no-pub integration_test/system_staff_e2e_test.dart -d <android-id> --dart-define-from-file=<local-staff-e2e-config.json>`.
