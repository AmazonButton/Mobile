---
title: 'Story 1.1: Find Every Warranty Ticket Reliably'
type: 'feature'
created: '2026-11-28'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - '{project-root}/docs/harness/verification.md'
  - '{project-root}/_bmad-ouput/implementation-artifacts/epic-1-context.md'
story_key: '1-1-find-every-warranty-ticket-reliably'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The Mobile warranty screen always loads page 1 with 30 records, exposes only the status filter, and lets an older request overwrite a newer result. Staff cannot reach every ticket or trust rapid page/filter changes.

**Approach:** Add a narrow injectable warranty API seam, complete Backend-supported list filters and pagination, and generation-guard every async completion so only the latest request can update UI state.

## Boundaries & Constraints

**Always:** Follow Backend main commit `8336825`; send `page`, `pageSize`, `status`, `faultGroup`, `deviceId`, and `storeId`; normalize both `total` and `totalItems`; reset page to 1 on filter changes; preserve refresh and current filters after later action reloads; verify at 360×800 and text scale 1.3.

**Never:** Modify Web, Backend, shared `ApiClient`, existing dirty tests, warranty creation/action policy, or unrelated Mobile files. Do not let stale success, error, or loading completion mutate visible state.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Initial list | No filters, page 1 | Requests 20 records and renders returned totals/pages | Latest error only is shown |
| Filter change | Status/group/device/store changes | Resets to page 1 and sends trimmed supported fields | Prior completion is ignored |
| Page navigation | More than one server page | Previous/next reaches every page and disables at bounds/loading | Current page remains stable on failure |
| Out-of-order success | Request A completes after request B | B remains visible; A changes no state | No stale snackbar/loading change |
| Out-of-order failure | Request A fails after request B succeeds | B remains visible | No stale error is shown |
| Disposal | Request completes after screen disposal | No state mutation or exception | Completion is discarded |

</frozen-after-approval>

## Code Map

- `lib/screens/system_staff/system_staff_warranty_screen.dart` — `SystemStaffWarrantyScreen` gains optional API injection; `_load` owns page metadata and request generation; filter area gains group/device/store controls; list tail gains accessible pagination.
- `lib/services/system_staff_api_service.dart` — introduce the narrow `SystemStaffWarrantyApi` public interface, implement it in `SystemStaffApiService`, and extend `listWarrantyTickets` with trimmed `deviceId`/`storeId` query fields. Reuse `_extractPagination`.
- `lib/services/api_client.dart` — existing transport/test-client seam only; do not modify.
- `test/system_staff_warranty_flow_test.dart` — new isolated contract/widget regression file using `MockClient`, an injected fake warranty API, and controllable `Completer` responses.
- `test/mobile_paging_timeline_avatar_test.dart` and `test/account_ui_responsive_test.dart` — read-only pattern references for stale completion and scaled viewport tests.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_warranty_flow_test.dart` — add the first failing public-seam tests for query construction/pagination and stale success/error behavior; then add page/filter/responsive coverage slice by slice.
- [x] `lib/services/system_staff_api_service.dart` — add the narrow warranty interface and supported list query fields so the service contract tests pass without widening shared transport behavior.
- [x] `lib/screens/system_staff/system_staff_warranty_screen.dart` — inject the interface, add page/filter state and controls, generation-guard every completion, dispose controllers, and expose reachable previous/next controls.

**Acceptance Criteria:**
- Given a paginated Backend fixture with more than 30 tickets, when Staff navigates pages, then every record is reachable and the current page/total are visible.
- Given any status, group, device, or store filter change, when loading starts, then page resets to 1 and the exact supported query is sent.
- Given two requests complete out of order, when the older one succeeds or fails last, then it cannot change items, pagination, error feedback, or loading state.
- Given a 360×800 viewport at text scale 1.3, when Staff scrolls and filters, then controls remain labeled, reachable, and overflow-free.
- Given existing mutation handlers call reload later, when they finish, then the active page and filters are preserved.

## Implementation Notes

- Added `SystemStaffWarrantyApi` as the public test seam and kept `SystemStaffApiService` as the production implementation.
- Extended warranty list queries with trimmed Backend-supported filters and normalized `total`/`totalItems` pagination metadata.
- Added page/filter state, labeled controls, bounded pagination, generation-guarded async completion, controller disposal, and page/filter-preserving action reloads.
- Added thirteen focused contract/widget tests covering every matrix row, failure stability, action reload preservation/recovery, filter clearing, pagination control states, and the 360x800 / 1.3 text-scale viewport.
- Review patches clear stale visible results on failed filter reloads, recover a removed last page once after mutations, and keep total alias normalization local to warranty pagination.
- TDD ordering was observed (the new test file existed before production edits), but the implementation subagent did not return a captured red command output. Green verification evidence is recorded below; no red result is claimed.

## Spec Change Log

## Review Triage Log

| ID | Verdict / route | Evidence |
| --- | --- | --- |
| BH-01 | medium / patch | A failed filter reload resets the visible page and changes controls while retaining tickets from the previous query, so the old records can be misread as matching the new filter. Clear visible list metadata when a new filter query starts and cover failure behavior. |
| BH-02 | false / reject | Immediate filter requests are the specified rapid-change path and are generation-guarded; the reviewed Backend contract provides no throttling/rate-limit evidence. Debouncing is not required for correctness in this story. |
| BH-03 | false / reject | Backend main clamps requested pages to at least 1 and always returns `page >= 1` and `totalPages >= 1`; the cited invalid metadata is not produced by the established contract. |
| BH-04 | medium / patch | Backend permits an in-range page to become out of range after an action changes the filtered total. Reconcile an empty successful action reload to the new last page and cover it. |
| BH-05 | false / reject | Backend main always returns `totalPages` for the warranty list, so deriving it from totals is not needed for the implemented contract. |
| BH-06 | false / reject | Every production caller constructs the screen without an injected API, and the injected fake is fixed for each widget-test lifetime. No reachable caller replaces `api` on an existing State. |
| BH-07 | medium / patch | Updating the shared `_extractPagination` helper changes alias precedence for every System Staff list consumer. Keep alias normalization local to warranty list results. |
| BH-08 | low / reject | The formatter-only hunks and null-aware map-element lint cleanup are behavior-neutral. Reverting the whole-file formatting would create a larger maintenance-only patch and provide negligible user/developer benefit. |
| BH-09 | medium / patch | The scaled viewport test only rendered and scrolled; it did not interact with filtering as the acceptance criterion requires. Exercise filtering at 360x800 / 1.3 scale. |
| BH-10 | low / patch | The page test proved page navigation but represented only one item per page. Use 20/20/1 fixtures and assert boundary records to make the >30-ticket claim sensitive to omission. |
| BH-11 | medium / patch | No regression test covered a failed filter request, which is the concrete misleading-state defect in BH-01. Add the test with controlled completion. |
| BH-12 | low / patch | The service test proves `total -> totalItems` only. Add `totalItems -> total` coverage; missing metadata, numeric strings, and conflicting aliases are outside Backend main's warranty contract. |
| EC-01 | false / reject | Same claim as BH-06: no established production or test caller swaps the injected dependency on an existing State. |
| EC-02 | false / reject | Same claim as BH-03: Backend main always emits clamped positive warranty page metadata. |
| EC-03 | false / reject | Same claim as BH-02: generation guarding is the approved rapid-input mechanism and no throttling failure is established. |
| EC-04 | medium / patch | Same shared-helper issue as BH-07; local warranty normalization avoids changing unrelated list consumers. |
| VG-01 | medium / patch | Existing tests do not assert the previous control is disabled on page 1 and enabled on page 2; the lower-bound guard can regress undetected. |
| VG-02 | medium / patch | Existing tests complete navigation requests before inspecting controls, so `_loading` removal would go undetected. Assert both controls are disabled while a page request is pending. |
| VG-03 | medium / patch | Existing filter coverage only activates filters. Clear dropdown and text filters and assert null/remaining exact arguments on page 1. |
| VG-04 | medium / patch | Same scaled-interaction gap as BH-09; perform a filter reload in the required viewport before checking reachability and overflow. |
| VG-05 | medium / patch | Same concrete filter-failure defect as BH-01/BH-11; verify failed new filters never relabel old tickets. |

## Design Notes

Use a monotonically increasing `_loadGeneration`. Capture the generation before awaiting; gate success and catch/finally-style loading updates with `mounted && generation == _loadGeneration`. Increment it in `dispose`. Keep the fake seam narrow so later warranty stories extend one contract instead of implementing the entire staff service.

## Retrospective Suggestions

1. Add a task-diff helper that accepts a baseline and explicit task-owned paths, includes untracked files, and writes one temporary unified patch without touching the Git index. Evidence: this dirty worktree has a read-only `.git` index, so the Build workflow's staging wording failed and the review patch had to be assembled manually.
2. Require the implementation handoff to persist the exact red command/result before production edits when TDD applies. Evidence: test-first ordering was observable, but the implementation subagent stalled before returning the red transcript, leaving the task able to record only green evidence.
3. Establish an automated CI guardrail after resolving or explicitly quarantining the documented baseline failures. Evidence: no `.github` workflow exists, while `docs/harness/verification.md` records a failing full analyze/test baseline; currently no remote check enforces even the task-scoped commands that passed here.
4. Schedule a separate repository-format baseline rather than letting feature tasks absorb formatter churn. Evidence: formatting the two touched legacy files expanded the review patch substantially and produced an explicit low-value review finding, despite the functional change being much smaller.

## Verification

**Commands:**
- `flutter test --no-pub test/system_staff_warranty_flow_test.dart --reporter expanded` — expected: all Story 1.1 contract, stale-response, pagination, and responsive widget tests pass.
- `flutter analyze --no-pub lib/screens/system_staff/system_staff_warranty_screen.dart lib/services/system_staff_api_service.dart test/system_staff_warranty_flow_test.dart` — expected: no errors or warnings in the task-scoped files.
- `git diff --check -- lib/screens/system_staff/system_staff_warranty_screen.dart lib/services/system_staff_api_service.dart test/system_staff_warranty_flow_test.dart` — expected: no whitespace errors.

**Results (2026-11-28):**
- Targeted Flutter test: PASS, 13/13 tests.
- Task-scoped Flutter analyze: PASS, no issues found.
- Task-scoped diff check: PASS, no whitespace errors.
