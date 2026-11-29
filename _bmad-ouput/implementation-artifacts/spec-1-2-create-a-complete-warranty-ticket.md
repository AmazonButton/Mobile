---
title: 'Story 1.2: Create a Complete Warranty Ticket'
type: 'feature'
created: '2026-11-28'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - '{project-root}/docs/harness/verification.md'
  - '{project-root}/_bmad-ouput/implementation-artifacts/epic-1-context.md'
story_key: '1-2-create-a-complete-warranty-ticket'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Mobile hides most Backend-supported warranty creation inputs behind defaults, closes the dialog before the request finishes, and loses entered values on failure. Staff cannot classify a ticket completely or retry safely.

**Approach:** Replace the current create dialog with a lifecycle-safe form, expose the curated group/fault/financial inputs, normalize the request through the warranty API seam, and keep the form open and immutable only while one request is in flight.

## Boundaries & Constraints

**Always:** Follow Backend main commit `8336825`: send only `deviceId`, `faultGroup`, `faultCode`, optional `storeId`, `depositAmount`, `deductionPercent`, and optional `inspectionNote`; uppercase/trim device ID; omit blank optional strings; allow whole-VND deposit values `>= 0`; lock A/B deduction to 0 and C to 30; accept only integer 70–100 for D. Show that Backend may prefer the active rental deposit snapshot and clamp deduction. Curated codes are A: `LOW_BATTERY`, `BUTTON_STUCK`, `HARDWARE_FAULT`; B: `WIFI_CHANGED`, `CHILD_SPAM_DETECTED`; C: `TIER_C_SHELL_CRACK_30%`; D: `WATER_DAMAGE`, `FIRE_HEAT_DAMAGE`, `PCB_CRUSHED`, `DEVICE_LOST`.

**Never:** Modify Web, Backend, shared `ApiClient`, `ApiConfig`, Story 1.1 list/filter/pagination behavior, warranty action policy, or unrelated dirty files. Do not invent refund workflow state, send unknown DTO fields, close the form on validation/transport/explicit-failure envelopes, or permit duplicate submissions.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Group policy | Staff selects A/B/C/D | Fault options reset to that group; deduction becomes 0/0/30/100, with D editable 70–100 | Invalid D value stays in form with inline validation |
| Valid submit | Trimmed valid form, optional blanks possible | One normalized POST; submit disabled until completion | No duplicate request from repeated taps |
| Local validation | Blank device, negative/non-numeric deposit, or invalid deduction | No API call; labeled inline error and values remain | Staff can correct and retry |
| Transport/API failure | POST throws or returns explicit `success: false` | Dialog and every value remain; readable inline error; submit re-enables | Retry sends the corrected/current values once |
| Success | Backend returns a ticket | Dialog closes, success feedback appears, active warranty list reloads with its current page/filters | No success before response |
| Small viewport | 360×800, text scale 1.3, keyboard/form scrolling | Every field, advisory, error, cancel, and submit action remains labeled and reachable | No overflow exception |

</frozen-after-approval>

## Code Map

- `lib/services/system_staff_api_service.dart` — change `SystemStaffWarrantyApi.createWarrantyTicket` and its implementation from an arbitrary map to named contract fields; normalize the exact body, reject local `success: false`, and return Backend `data`.
- `lib/screens/system_staff/system_staff_warranty_screen.dart` — replace `_showCreateTicketDialog` with a stateful form lifecycle that owns/disposes controllers, group/fault policy, validation, busy/error state, success result, and parent reload; leave Story 1.1 loader and later action handlers intact.
- `test/system_staff_warranty_flow_test.dart` — extend the existing public service/widget seam and fake API; add vertical contract, policy, validation, duplicate-submit, retry-preservation, success-reload, and scaled-viewport slices without weakening Story 1.1 assertions.
- `lib/services/api_client.dart` and `lib/services/api_config.dart` — existing transport and endpoint only; read-only.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_warranty_flow_test.dart` — add red-capable public-seam tests one slice at a time for exact POST normalization and observable form behavior.
- [x] `lib/services/system_staff_api_service.dart` — expose typed/named create inputs, build the whitelist-compatible payload, unwrap success data, and reject explicit failure envelopes locally.
- [x] `lib/screens/system_staff/system_staff_warranty_screen.dart` — implement the complete, scrollable, accessible, single-flight creation form while preserving retry values and existing list state.

**Acceptance Criteria:**
- Given each supported group, when Staff opens its fault selector, then only the curated codes for that group are selectable and the deduction control communicates the enforced range.
- Given a failed attempt followed by correction, when Staff retries, then the same form state is retained and exactly one normalized request is sent per attempt.
- Given the required small viewport and text scale, when Staff enters data, triggers validation, and submits, then controls remain reachable, overflow-free, and expose a busy/disabled state.

## Implementation Notes

- 2026-11-28: Implemented through the existing public `SystemStaffWarrantyApi` and constructor-injected widget seams. The dialog owns and disposes all transient controllers, blocks dismissal and editing during the single in-flight request, and returns success to the parent only after the API completes.
- TDD evidence: the first focused run was interrupted because the sandbox could not write the Flutter SDK lockfile; the first elevated runnable suite exposed a viewport-test finder error (16 passed / 1 failed), which was corrected without changing production behavior. A later coverage expansion initially failed to compile because it reached a non-public Flutter getter; the test was rewritten to operate the rendered dropdown menu.
- Matrix audit added explicit non-numeric deposit coverage and a 240px keyboard inset to the required 360×800 / 1.3 text-scale viewport; the focused suite remained 18/18 green.
- Review patches added live-region error semantics, numeric optional-store validation, a complete non-default Group D submission, both deduction boundaries, pending system-Back protection, and hit-testable keyboard-inset controls.

## Spec Change Log

## Review Triage Log

| ID | Verdict / route | Evidence |
| --- | --- | --- |
| BH-01 | false / reject | The only production caller is the dialog, which validates deposit and deduction and supplies curated group/fault pairs before reaching the service. Backend also enforces/clamps policy; no current invalid caller is reachable. |
| BH-02 | false / reject | Backend main's documented 201 success envelope always contains a mapped ticket object. Missing/non-map `data` is not produced by the established contract. |
| BH-03 | false / reject | Backend errors and the service's explicit-failure fallback provide nonblank messages; ordinary non-API failures take the generic branch. No reachable blank-message producer is established. |
| BH-04 | medium / patch | The asynchronous inline error is visual only. Wrap it in a live semantic region so assistive technology announces failed submission while preserving the form. |
| BH-05 | false / reject | The frozen acceptance requires the curated fault codes to be selectable; displaying the authoritative enum values satisfies that requirement for technical staff. Translated aliases were not part of the approved intent. |
| BH-06 | medium / patch | The scaled test finds widgets even when off-screen. Focus/scroll and hit-test the required controls with keyboard inset to prove reachability. |
| BH-07 | medium / patch | Current submission coverage uses Group A defaults. Submit a non-first Group D fault with non-default deduction and all optional fields to prove selected values reach the API. |
| BH-08 | false / reject | Normalization is deliberately verified at the public service seam and retry preservation at the injected widget seam. Production composes those same public contracts without a separate transformation layer. |
| VG-01 | medium / patch | Same verified gap as BH-07: no valid non-default group/fault submission is asserted. |
| VG-02 | medium / patch | Only the lower invalid boundary 69 is covered. Add 101 to make the inclusive 70–100 rule regression-sensitive. |
| VG-03 | medium / patch | Pending submission tests disable the button but never exercise system Back. Attempt a pop while pending and prove the dialog remains mounted. |
| EC-01 | false / reject | The focused policy test changes through A/B/C/D and opens each new fault menu without an assertion or exception; Flutter updates the FormField value when `initialValue` changes. |
| EC-02 | false / reject | Same claim as EC-01; the passing group-policy interaction directly disproves stale fault state and unusable selection. |
| SELF-01 | medium / patch | Backend converts optional `storeId` with `BigInt`; a nonnumeric value can fail server-side when the device has no store. Validate an optional decimal ID in the form and use numeric store fixtures. |

## Design Notes

Treat the dialog as the owner of transient form state. It returns success to the parent only after the API future completes; the parent then shows success and reloads through Story 1.1's stale-safe loader. Backend response values remain authoritative—Mobile previews policy but does not claim the submitted deposit/deduction survived rental snapshotting or server clamping.

## Retrospective Suggestions

1. Add explicit verification profiles to the harness: a story gate with one focused behavioral suite plus diff check, and an epic/release gate with scoped/full analyze, broader regression, E2E, and APK. Evidence: repeated green focused runs and analyzers consumed time without new signal, while the final post-review 19-test run was the one necessary story-level proof.
2. Persist each completed review layer result before waiting for the others, then retry only failed layers. Evidence: the first review attempt hit a usage-limit failure and its sibling results were unavailable after the session boundary, forcing all three layers to run again.

## Verification

**Commands:**
- `flutter test --no-pub test/system_staff_warranty_flow_test.dart --reporter expanded` — expected: Story 1.1 regressions and all Story 1.2 contract/widget slices pass.
- `flutter analyze --no-pub lib/screens/system_staff/system_staff_warranty_screen.dart lib/services/system_staff_api_service.dart test/system_staff_warranty_flow_test.dart` — expected: no task-scoped issues.
- `git diff --check -- lib/screens/system_staff/system_staff_warranty_screen.dart lib/services/system_staff_api_service.dart test/system_staff_warranty_flow_test.dart` — expected: no whitespace errors.

**2026-11-28 / Codex implementation agent**

- Scope: task-owned changes in `lib/services/system_staff_api_service.dart`, `lib/screens/system_staff/system_staff_warranty_screen.dart`, and the untracked task-owned `test/system_staff_warranty_flow_test.dart`; unrelated dirty files were not modified.
- Environment: Flutter widget/service tests with `MockClient`; no Backend, emulator, or physical device.
- `flutter test --no-pub test/system_staff_warranty_flow_test.dart --reporter expanded` (repo root): **PASS**, exit 0, 18 tests passed. Covers exact create payload/response normalization, explicit failure envelopes, all A/B/C/D curated fault policies, local validation, duplicate-submit protection, retry value preservation, success reload, and 360×800 at text scale 1.3.
- `flutter analyze --no-pub lib/screens/system_staff/system_staff_warranty_screen.dart lib/services/system_staff_api_service.dart test/system_staff_warranty_flow_test.dart` (repo root): **PASS**, exit 0, no issues.
- Post-review focused verification: **PASS**, 19/19 tests; task-scoped analyze **PASS**, no issues; diff check clean.
- Runtime UI, keyboard behavior on a real device, and integration against Backend main remain **UNVERIFIED**; they require a target and isolated authenticated SYSTEM_STAFF fixture.
