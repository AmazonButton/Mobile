---
title: 'Story 1.3: Apply Backend-Supported Warranty Actions Safely'
type: 'feature'
created: '2026-11-29'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - '{project-root}/docs/harness/verification.md'
  - '{project-root}/_bmad-ouput/implementation-artifacts/epic-1-context.md'
story_key: '1-3-apply-backend-supported-warranty-actions-safely'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Mobile exposes only part of the Backend warranty transition policy, executes several mutations without confirmation or a single-flight guard, and cannot reconcile an uncertain multi-call extension. Staff can trigger duplicate or unsupported transitions and receive false confidence after partial failure.

**Approach:** Complete the Backend-authorized action matrix through the existing injectable warranty seam, confirm and serialize every mutation chain, and reconcile device/ticket reads after uncertain extension outcomes before allowing another extension.

## Boundaries & Constraints

**Always:** Backend main `8336825` is authoritative. PENDING Group A offers swap; Group B offers idempotent hold configuration (`PUT /devices/:id/behavior`, `clickBehavior: HOLD`, `holdDurationMs: 2000`) before resolve; Group C/D offers the atomic lock-device action and never swap. Every PENDING ticket may explicitly resolve, reject, or extend six months before resolve; APPROVED_SWAP may resolve only. Require confirmation, disable all action controls for the active ticket while its chain runs, reject HTTP-200 `success:false`, reload only after confirmed success, and remove invented refund-workflow wording.

**Never:** Modify Web/Backend/shared `ApiClient`, Story 1.1 loading/filter logic, Story 1.2 creation behavior, realtime/result presentation reserved for Story 1.4, or unrelated dirty files. Do not resolve after a failed prerequisite, retry an uncertain extension blindly, fabricate `PENDING_APPROVAL`/payout state, offer Group C swap, or announce success from a local assumption.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Policy matrix | PENDING A/B/C/D or APPROVED_SWAP | A swap; B hold; C/D lock; PENDING resolve/reject/extend; APPROVED_SWAP resolve only | Unsupported controls are absent |
| Single mutation | Confirm swap/lock/resolve/reject | One Backend call; ticket controls remain disabled until completion | Cancel = zero calls; failure re-enables retry with no success |
| Group B hold | Confirm PENDING B | Set HOLD/2000, then resolve, in that order | Device failure stops before resolve |
| Extension success | Capture device/ticket, confirm PENDING extension | Extend six months, then resolve | Resolve failure never repeats extension automatically |
| Uncertain extension | Network/408/504 around extend or resolve | Re-read device and ticket; resolved = success; landed+pending = resolve only; unchanged+pending = extension retry allowed | Unreadable/contradictory state blocks mutation until refresh |
| Conflict/duplicate tap | Pending action receives repeat tap or 409 | Exactly one in-flight chain and no fabricated success | Show authoritative error/reconciliation guidance |
| Scaled viewport | 360×800, text scale 1.3 | Confirmations, busy state, and policy controls remain labeled/reachable | No overflow |

</frozen-after-approval>

## Code Map

- `lib/services/system_staff_api_service.dart` — extend `SystemStaffWarrantyApi` with device detail, behavior update, and warranty extension reads/mutations; normalize Backend envelopes and explicit failures for all action methods without changing `ApiClient`.
- `lib/screens/system_staff/system_staff_warranty_screen.dart` — replace direct action handlers with confirmed single-flight chains, complete the group/status matrix, reconcile uncertain extension state from authoritative reads, and remove fabricated refund-status copy while preserving prior story code.
- `test/system_staff_warranty_actions_test.dart` — new focused public-seam contract/widget suite for action visibility, confirmations, ordering, duplicate taps, prerequisite failure, uncertainty reconciliation, conflicts, and scaled layout.
- `lib/services/api_config.dart` — existing warranty/device endpoint builders only; read-only.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_warranty_actions_test.dart` — add one focused red/green behavioral suite that covers every matrix row through public API/widget seams.
- [x] `lib/services/system_staff_api_service.dart` — expose and normalize the exact Backend action/read contracts required by safe chains.
- [x] `lib/screens/system_staff/system_staff_warranty_screen.dart` — implement the confirmed policy matrix, per-ticket single-flight state, ordered chains, and extension reconciliation.

**Acceptance Criteria:**
- Given any rendered ticket group/status, when actions are inspected, then only Backend-supported transitions appear and no refund workflow state is inferred.
- Given a prerequisite or uncertain step fails, when the chain settles, then later steps run only when authoritative state proves they are safe.
- Given rapid repeated interaction, when an action is pending, then one chain runs and the UI exposes a readable busy/recovery state.

## Implementation Notes

- 2026-11-29: Extended `SystemStaffWarrantyApi` with authoritative device reads, idempotent behavior updates, and warranty extension. All warranty action/read envelopes now reject explicit `success: false` locally.
- 2026-11-29: Added confirmed per-ticket single-flight actions for swap, HOLD/2000 then resolve, lock, resolve, reject, and six-month extension. Uncertain outcomes re-read device and ticket state before permitting another extension.
- 2026-11-29: Removed invented refund workflow wording and added a semantic busy state with disabled ticket controls.
- 2026-11-29: Integrated review changed malformed/unknown ticket policy to fail closed, disposed swap-dialog controllers, and expanded focused regression evidence from 6 to 16 cases.

## Spec Change Log

## Review Triage Log

- `medium / patch` — Verification review: uncertain-extension coverage only proved landed + PENDING. Confirmed at `test/system_staff_warranty_actions_test.dart:316`; add focused evidence for RESOLVED, unchanged + PENDING, blocked-until-refresh, resolve uncertainty/failure, and no extension replay.
- `medium / patch` — Verification review: the policy matrix assertion used global key counts and did not bind actions to each ticket. Confirmed at `test/system_staff_warranty_actions_test.dart:212`; assert each ticket's exact controls and exercise swap, lock, reject, and APPROVED_SWAP resolve.
- `medium / patch` — Verification review: the duplicate/conflict row did not perform a second interaction or cover 409 recovery. Confirmed at `test/system_staff_warranty_actions_test.dart:257`; add a rapid-repeat/409 retry-state assertion without fabricated success.
- `medium / patch` — Verification review: Group B covered prerequisite failure but not successful HOLD/2000 then resolve ordering. Confirmed at `test/system_staff_warranty_actions_test.dart:291`; add the successful ordered chain.
- `medium / patch` — Verification review: exact action API contracts and explicit `success:false` rejection were only partially covered. Confirmed at `test/system_staff_warranty_actions_test.dart:165`; extend focused service assertions to swap/lock/resolve/reject/read action paths and bodies.
- `medium / patch` — Blind review: the focused suite omitted several promised matrix branches and conflict recovery. Confirmed independently at `test/system_staff_warranty_actions_test.dart:291`; same direct focused-test correction as the verified coverage findings above.
- `low / patch` — Blind review: swap dialog controllers were not disposed. Confirmed at `lib/screens/system_staff/system_staff_warranty_screen.dart:245`; dispose both controllers after the dialog closes.
- `medium / patch` — Edge review: missing `faultGroup` and `status` defaulted to `GROUP_A` and `PENDING`, exposing fail-open mutations on malformed tickets. Confirmed at `lib/screens/system_staff/system_staff_warranty_screen.dart:690`; use unknown defaults and show no mutation controls unless both values are recognized.
- `medium / patch` — Edge review: uncertainty reconciliation coverage omitted RESOLVED, unchanged, contradictory/unreadable, and refresh recovery. Confirmed at `test/system_staff_warranty_actions_test.dart:316`; same focused-test correction as the first coverage finding.
- `low / patch` — Edge review: swap dialog controllers leaked for the screen lifetime. Confirmed at `lib/screens/system_staff/system_staff_warranty_screen.dart:245`; same direct disposal correction as the blind-review finding.

## Design Notes

Treat `statusCode <= 0`, 408, and 504 as uncertain transport outcomes. Before extension, read device `warrantyUntil` and ticket status. After uncertainty, compare both reads: a later warranty plus PENDING means resolve-only; unchanged warranty plus PENDING permits a full retry; RESOLVED is success; any unavailable or contradictory combination blocks automatic mutation and requires refresh. Backend currently sets warranty to approximately now + six months rather than adding from the old expiry, but Mobile still reconciles before replay.

## Verification

**Post-review evidence (2026-11-29):**
- Focused implementation-workflow run: PASS, 16/16 tests; targeted `git diff --check`: PASS.
- A duplicate coordinator confirmation produced no output for approximately 150 seconds and was stopped; this is inconclusive, not a second pass. Broad analyzer, E2E, regression, and APK remain deferred to the epic/release gate as authorized.

## Retrospective Suggestions

- Give the implementation workflow sole ownership of the focused story test and let the coordinator validate its captured exit/result, avoiding an identical second Flutter invocation after review.
- Add a heartbeat/timeout wrapper for Flutter verification so a silent tool process is reported promptly instead of consuming repeated polling turns.

**Commands:**
- `flutter test --no-pub test/system_staff_warranty_actions_test.dart --reporter expanded` — expected: focused Story 1.3 matrix and chain tests pass.
- `git diff --check -- lib/screens/system_staff/system_staff_warranty_screen.dart lib/services/system_staff_api_service.dart test/system_staff_warranty_actions_test.dart` — expected: no whitespace errors.

Full analyzer, cross-story regression, E2E, and APK are intentionally deferred to the epic/release verification gate per the user's 2026-11-29 instruction; this story still requires its focused behavioral suite before completion.

**Results (2026-11-29):**
- `flutter test --no-pub test/system_staff_warranty_actions_test.dart --reporter expanded` — PASS, 6/6 tests.
- `flutter test --no-pub test/system_staff_warranty_flow_test.dart --reporter expanded` — PASS, 19/19 tests; one non-fatal off-screen tap warning remains in an existing filter fixture.
