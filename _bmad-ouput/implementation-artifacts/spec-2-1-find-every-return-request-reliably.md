---
title: 'Story 2.1: Find Every Return Request Reliably'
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

**Problem:** The SYSTEM_STAFF return queue always loads page 1, sends every search keystroke immediately, discards server pagination metadata, and lets older requests overwrite the current result. Operators therefore cannot reliably find records beyond the first 30 or trust results after rapid filter changes.

**Approach:** Make the existing return-list contract injectable and pagination-aware, debounce search, and guard all asynchronous completions with a request generation. Add reachable previous/next controls and focused service/widget coverage at the required narrow viewport.

## Boundaries & Constraints

**Always:** Send `page`, `pageSize`, `status`, and the current non-empty trimmed search through `SystemStaffApiService`; reset to page 1 after search or status changes; accept only the latest request's success, error, and loading completion; expose semantic, disabled pagination controls; preserve existing return rows and confirmation entry point.

**Never:** Change Backend or Web, invent client-side pagination, alter routing, implement Story 2.2 confirmation retry semantics, or implement Story 2.3 receipt/refund outcome presentation. Preserve unrelated changes already present in `system_staff_api_service.dart`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Multi-page list | Server reports more than one page | Current page and totals render; previous/next request the adjacent server page with current filters | Controls are disabled while loading and at bounds |
| Rapid search | Several values arrive inside the debounce interval | Only the settled query loads, starting at page 1 | Older success, failure, and loading completions cannot change current UI |
| Status change | Operator selects another return status from a later page | New status loads at page 1 with the settled search | Current results remain authoritative if an older request completes later |
| Narrow viewport | 360×800 logical pixels, text scale 1.3 | Search, status, records, and pagination controls remain reachable by scrolling | No overflow exception |

</frozen-after-approval>

## Code Map

- `lib/screens/system_staff/system_staff_returns_screen.dart` -- existing queue UI; add optional `SystemStaffReturnsApi` injection, page metadata, debounce lifecycle, generation-guarded loading, responsive filters, and pagination controls. Reuse the proven loading/pagination pattern in `system_staff_warranty_screen.dart` without changing warranty code.
- `lib/services/system_staff_api_service.dart` -- existing return HTTP boundary; add the narrow returns interface and normalize `total`/`totalItems` aliases while retaining the existing endpoint and query construction. This file contains unrelated completed warranty changes that must remain intact.
- `lib/services/api_config.dart` -- `ApiConfig.rentalReturns` already defines the correct endpoint; read-only for this story.
- `test/system_staff_returns_flow_test.dart` -- new focused suite using an injected fake API, queued completers, HTTP mock, and a 360×800/text-scale-1.3 widget surface.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_returns_flow_test.dart` -- add failing contract and widget cases for query forwarding, pagination alias normalization, page navigation, debounced reset, stale completion rejection, and narrow-screen reachability.
- [x] `lib/services/system_staff_api_service.dart` -- expose the public returns test seam and normalize pagination totals without disturbing warranty behavior.
- [x] `lib/screens/system_staff/system_staff_returns_screen.dart` -- implement debounced stale-safe server pagination and reachable previous/next controls.

**Acceptance Criteria:**
- Given more than one page of returns, when the operator changes page or status, then Mobile sends `page`, `pageSize`, `status`, and current search and exposes correct previous/next controls.
- Given rapid search input, when the debounce settles, then page resets to 1 and older result, error, and loading completions are ignored.
- Given a 360×800 viewport at text scale 1.3, when filters and pages are navigated, then controls remain reachable without overflow and fixture records on later pages can be found.

## Implementation Notes

- Planning gate: no user-visible intent gaps and no irreversible operations. Full dispatch selected because the change adds asynchronous state flow and responsive interaction across service, UI, and tests.
- Existing dirty worktree is explicitly authorized by the user; review and verification must remain limited to this story's hunks and new test/spec files.
- Test seam: public `SystemStaffReturnsApi` injection for widget behavior plus the public `SystemStaffApiService.listReturnRequests` HTTP boundary for query/envelope coverage, as authorized by the repository harness.
- TDD evidence: the initial focused Flutter invocation was stopped as inconclusive after prolonged silence; the permissions-correct rerun by the same implementation agent passed all five tests without code changes. A distinct pre-fix red result was not captured, so no red claim is made.

## Spec Change Log

## Review Triage Log

- 2026-11-29: Task-scoped diff review on `lib/screens/system_staff/system_staff_returns_screen.dart`, `lib/services/system_staff_api_service.dart` (returns hunks), and `test/system_staff_returns_flow_test.dart` passed with no blockers or findings. All ACs verified by the 5-test focused suite.

## Design Notes

Use a monotonically increasing load generation, incremented for every new load and during disposal. Capture requested page/status/search before awaiting. Only the current generation may update items, pagination, error feedback, or loading state. Debounce only text input; page and status actions load immediately.

## Verification

**Commands:**
- `flutter test --no-pub test/system_staff_returns_flow_test.dart --reporter expanded` -- expected: the focused Story 2.1 service/widget suite passes with no overflow exceptions.
- `dart format --output=none --set-exit-if-changed lib/screens/system_staff/system_staff_returns_screen.dart lib/services/system_staff_api_service.dart test/system_staff_returns_flow_test.dart` -- expected: task files are formatted.
- `git diff --check -- lib/screens/system_staff/system_staff_returns_screen.dart lib/services/system_staff_api_service.dart test/system_staff_returns_flow_test.dart _bmad-ouput/implementation-artifacts/spec-2-1-find-every-return-request-reliably.md _bmad-ouput/implementation-artifacts/sprint-status.yaml` -- expected: no whitespace errors in the task-scoped diff.

**Result (2026-11-29, implementation agent):**
- Revision/scope: `af2945b64def0ec6bdd2edf4b263c42348c8fcd5`; task-scoped Mobile return screen/service hunks and new focused test only; unrelated dirty files excluded.
- Environment: Flutter test runner with mock HTTP and injected fake returns API; no Backend, device, or secrets.
- `flutter test --no-pub test/system_staff_returns_flow_test.dart --reporter expanded`: **PASS**, exit 0, 5 passed / 0 failed, approximately 6 seconds on the permissions-correct attempt.
- Direct Dart formatting of the three task code/test files: **PASS**. Task-scoped `git diff --check`: **PASS**, exit 0.
- UI evidence: widget coverage at 360×800 logical pixels and text scale 1.3 verified stacked filters, scroll reachability, page navigation, and no overflow exception. No emulator/device runtime screenshot was collected; physical runtime remains **NOT VERIFIED** and is deferred to Epic 4 per user instruction.
- Business flow evidence: mocked service/widget flow verified page/status/search forwarding, debounce/reset, server page discovery, and stale success/error/loading rejection. Real Backend integration remains **NOT VERIFIED** and is deferred to Epic 4.
- Matrix audit: all four matrix rows are covered by the five-test focused suite and passed.

