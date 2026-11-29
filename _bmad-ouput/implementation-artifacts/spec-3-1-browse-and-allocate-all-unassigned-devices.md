---
title: 'Story 3.1: Browse and Allocate All Unassigned Devices'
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

**Problem:** The unassigned devices tab hardcodes `page: 1, pageSize: 40` with no pagination controls, no search debounce, no stale-request guard, no active-store filtering in allocation, and pops the allocation dialog before submitting without an in-flight guard.

**Approach:** Add `SystemStaffDevicesApi` test seam, server pagination/debounce/generation-guard to unassigned devices, active-store filtering and stateful in-flight-guarded allocation dialog that preserves selected devices on failure and refreshes inventory/stats on success.

## Boundaries & Constraints

**Always:** Send `page`, `pageSize`, and trimmed `search` to `listUnassignedDevices`; reset to page 1 on search change; ignore stale completions; filter inactive stores out of selectable allocation targets; block duplicate allocation submissions while in flight; preserve `_selectedAllocateIds` on failure; refresh unassigned, devices, and fleet stats on success.

**Never:** Change Backend or Web; implement Story 3.2 CSV import or Story 3.3 template deployment limits; disturb unrelated dirty files.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Multi-page unassigned | >40 unassigned devices | Current page/totals render; previous/next fetch adjacent server pages | Controls disabled while loading or at bounds |
| Debounced stale search | Rapid search input + slow older call | Only settled query loads at page 1; older success/error/loading ignored | Stale errors suppressed |
| Active store filter | Mix of active and inactive stores | Only active stores selectable in allocation dialog | Clear message if no active stores |
| Allocation guard & retry | Tap confirm twice or first call fails | Only one `allocateToStore` call runs; failure keeps dialog & selection intact; success clears selection & refreshes | `success: false` throws `ApiException` |

</frozen-after-approval>

## Code Map

- `lib/services/system_staff_api_service.dart` -- add `SystemStaffDevicesApi` interface, normalize `listUnassignedDevices` pagination aliases, and route `allocateToStore` through `_requireSuccessfulAction`.
- `lib/screens/system_staff/system_staff_devices_screen.dart` -- inject optional `SystemStaffDevicesApi`, add unassigned pagination/debounce/generation-guard, and replace `_showAllocateDialog` with stateful `_AllocateDevicesDialog`.
- `test/system_staff_devices_flow_test.dart` -- new focused service/widget suite for Story 3.1.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_devices_flow_test.dart` -- add failing tests for unassigned pagination/debounce/stale guard, active-store filter, and allocation in-flight guard/retry.
- [x] `lib/services/system_staff_api_service.dart` -- add `SystemStaffDevicesApi`, normalize `listUnassignedDevices`, and guard `allocateToStore`.
- [x] `lib/screens/system_staff/system_staff_devices_screen.dart` -- implement Story 3.1 unassigned pagination and `_AllocateDevicesDialog`.

**Acceptance Criteria:**
- Given more than 40 unassigned devices, when the operator searches or changes page, then Mobile requests server pagination and every record is reachable, and stale requests cannot update items, errors, pagination, or loading state.
- Given stores are loaded, when the allocation dialog opens, then active stores are selectable and inactive stores are excluded or clearly blocked.
- Given allocation is submitted, when the request is in flight or fails, then duplicate submission is blocked and selected devices remain available after failure.
- Given successful allocation, when Backend responds, then relevant inventory pages/stats refresh and tests verify the normalized result.

## Implementation Notes

- Test seam: `SystemStaffDevicesApi` injected into `SystemStaffDevicesScreen` plus `SystemStaffApiService` with `MockClient`.

## Spec Change Log

## Review Triage Log

- 2026-11-29: Task-scoped diff review on `lib/screens/system_staff/system_staff_devices_screen.dart` (unassigned/allocation hunks), `lib/services/system_staff_api_service.dart` (`listUnassignedDevices`, `allocateToStore`), and `test/system_staff_devices_flow_test.dart` passed with no blockers.

## Verification

- `flutter test --no-pub test/system_staff_devices_flow_test.dart --reporter expanded`: **PASS** (4 passed / 0 failed, mocked HTTP + fake API).
- Physical device / real Backend verification: **CHƯA XÁC MINH** (deferred to Epic 4).
