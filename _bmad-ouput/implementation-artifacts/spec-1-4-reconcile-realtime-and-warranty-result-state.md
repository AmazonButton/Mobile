---
title: 'Story 1.4: Reconcile Realtime and Warranty Result State'
type: 'feature'
created: '2026-11-29'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - '{project-root}/docs/harness/verification.md'
  - '{project-root}/_bmad-ouput/implementation-artifacts/epic-1-context.md'
story_key: '1-4-reconcile-realtime-and-warranty-result-state'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Mobile warranty data changes only after local actions or manual refresh, and its cards do not present the Backend-returned deposit, deduction, and refund amounts. Staff can therefore act on stale tickets or mistake technical state for an unreported refund workflow.

**Approach:** Add a screen-scoped, injectable Socket.IO event source whose normalized warranty hints trigger the existing generation-safe HTTP loader, then render only authoritative technical state and monetary values from the warranty DTO.

## Boundaries & Constraints

**Always:** Backend main `8336825` is authoritative. Connect to the root Socket.IO namespace/path with the current bearer token in handshake auth; listen only for `WARRANTY_TICKET_CREATED` and `WARRANTY_TICKET_UPDATED`. Subscribe once, treat payloads as refresh hints only, keep HTTP authoritative, preserve active filters/page, cancel once on disposal, and keep manual refresh/actions usable when realtime is unavailable. Display returned `depositAmount`, `deductionPercent`, `deductionAmount`, and `refundAmount` separately from technical ticket status.

**Never:** Modify Backend, Web, shared `ApiClient`, or prior story behavior; patch ticket state directly from socket payloads; infer `PENDING_APPROVAL`, `PENDING_PAYOUT`, or `REFUNDED`; require realtime for screen startup; add global listener ownership; run broad regression, E2E, APK, or release verification before the epic gate.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Created/updated hint | Screen mounted; normalized event arrives | Existing stale-safe loader refreshes the active query | Payload never patches UI directly |
| Duplicate/out-of-order hints | Multiple hints and delayed HTTP responses | Latest authoritative HTTP generation wins | Stale completion cannot overwrite items/error/loading |
| Transport unavailable | Connect/error/disconnect | Screen and manual refresh/actions remain functional | No blocking error state or fabricated success |
| Lifecycle | Mount then dispose | One subscription and exactly one cancellation | No refresh after disposal |
| Financial result | DTO includes some/all monetary fields, no refund status | Show available amounts plus technical status | Missing values show unavailable, never guessed workflow state |

</frozen-after-approval>

## Code Map

- `pubspec.yaml`, `pubspec.lock` — add the architecture-pinned `socket_io_client` 3.1.6 dependency; no unrelated dependency churn.
- `lib/services/system_staff_warranty_events.dart` — new transport boundary: derive socket origin from `ApiConfig.baseUrl` without `/api/v1`, authenticate from `ApiClient().accessToken`, normalize only created/updated hints, and hide socket payload types from widgets.
- `lib/screens/system_staff/system_staff_warranty_screen.dart` — accept an optional event source, subscribe once in `initState`, route hints through `_load`, cancel in `dispose`, and render server monetary values separately from technical status.
- `test/system_staff_warranty_realtime_test.dart` — focused public-seam tests using fake API/event sources for lifecycle, stale/duplicate hints, transport independence, amount rendering, and small scaled viewport.
- `lib/services/api_client.dart`, `lib/services/api_config.dart` — read-only sources for token and base URL.

## Tasks & Acceptance

**Execution:**
- [x] `test/system_staff_warranty_realtime_test.dart` — establish focused failing behavior for the complete edge-case matrix.
- [x] `pubspec.yaml`, `pubspec.lock`, `lib/services/system_staff_warranty_events.dart` — implement the pinned normalized Socket.IO adapter without leaking transport details.
- [x] `lib/screens/system_staff/system_staff_warranty_screen.dart` — integrate one lifecycle-safe subscription and truthful result-state presentation through existing public seams.

**Acceptance Criteria:**
- Given injected fake API and event sources, when duplicate or out-of-order hints arrive, then the newest HTTP response alone controls the rendered list and listener lifecycle is exactly one listen/one cancel.
- Given realtime cannot connect, when staff refreshes or uses an available action, then the existing HTTP workflow remains usable.
- Given a ticket has monetary fields but no refund workflow status, when it renders at 360×800 and text scale 1.3, then available amounts and technical state are readable and no refund status is invented.

## Implementation Notes

- TDD seam: constructor-injected `SystemStaffWarrantyApi` and `SystemStaffWarrantyEventSource`, observed only through rendered widget behavior and subscription lifecycle. The first focused run failed at compilation because the event boundary and `eventSource` constructor parameter did not exist; no existing code was reverted to manufacture the red state.
- Added a screen-scoped Socket.IO adapter pinned to 3.1.6. It removes `/api/v1` by using the configured base URL origin, sends the current access token in handshake auth, listens only for the two warranty events, normalizes payloads to hints, and disposes its socket through an idempotent subscription.
- The screen subscribes once, routes every hint through the existing generation-safe `_load`, ignores subscription failure, and cancels once in `dispose`. Financial rows render only when at least one authoritative amount is present; missing values inside a partial result are shown as `Chưa có`, and no refund workflow status is inferred.
- An initial regression run exposed that rendering an empty financial panel on every legacy ticket pushed existing actions below the test viewport. The panel is now conditional on returned financial data, preserving existing card interaction while still rendering partial authoritative results truthfully.
- Integrated review patches made reconnect auth read the latest `ApiClient` token, reduced the Socket.IO URL to an explicit origin, made cancellation synchronous/idempotent, recovered an invalid last page after event refresh, and added production-adapter plus complete/partial financial coverage.

## Spec Change Log

## Review Triage Log

| Reviewer finding | Verdict | Evidence and route |
|---|---|---|
| Blind: reconnects reuse the token captured at subscription | medium | Verified because HTTP refresh mutates `ApiClient.accessToken` while static Socket.IO auth would remain stale. Patched with `setAuthFn` backed by the current token and a rotation assertion. |
| Blind: event refresh can leave a removed last page active | medium | Verified because `_load()` did not enable existing out-of-range recovery. Patched to call `_load(recoverOutOfRange: true)` and covered the page-shrink case. |
| Blind: every burst hint starts another HTTP request | low | Each finite hint intentionally invalidates the prior generation per the approved matrix; persistent loading requires an unbounded event stream not demonstrated here. Rejected because coalescing adds state beyond the accepted loader design. |
| Blind: production socket adapter was untested | medium | Verified: all original tests injected normalized hints. Patched with a fake socket boundary covering origin, dynamic auth, exact event registration, payload normalization, connect, and idempotent disposal. |
| Blind: synchronous subscription failure does not model asynchronous connect failure | false | Async transport failure has no callback that mutates screen HTTP state; the screen remains usable by construction. The adapter test also proves a connected subscription can exist without delivering events while widget HTTP tests remain independent. |
| Blind: cancellation future can escape disposal | low | The production operation is synchronous `socket.dispose()`. Patched the task-owned subscription contract to synchronous `void cancel()`, removing the unused future and failure channel. |
| Blind: injected dependencies are not swapped in `didUpdateWidget` | low | Production dependencies are fixed for the lifetime of this route; replacement only arises from a test-only parent rebuilding the same State without a key. Rejected because lifecycle resubscription complexity is not justified for normal use. |
| Edge: token rotation leaves reconnect auth stale | medium | Duplicate of the verified reconnect-auth defect; patched and regression-covered with a token rotation assertion. |
| Edge: query/fragment in configured API URL can leak into socket origin | low | `Uri.replace` does not provide an explicit origin-only contract for this use. Patched directly by constructing a URI from scheme, host, and optional port; covered with query/fragment input. |
| Edge: parent replacement of event source is ignored | low | Same test-only dependency-swap scenario as above; production route identity is stable. Rejected because the proposed branch adds lifecycle state without an in-scope caller. |
| Edge: rapid hints can create a request storm | low | Duplicate of the finite-hint amplification observation. The generation-safe loader satisfies the approved behavior; no unbounded production rate was established. Rejected. |
| Edge: asynchronous cancellation error can escape | low | Patched by making the task-owned cancellation contract synchronous and idempotent, matching the actual Socket.IO dispose operation. |
| Edge: non-finite financial values can throw | false | Backend values arrive through standards-compliant JSON, which cannot encode NaN or infinity; no reachable DTO path can produce this input. |
| Edge: edge-case tests bypass adapter/token/lifecycle/malformed paths | medium | Verified for adapter and token paths and patched with direct adapter tests. Dependency replacement and non-finite DTO paths were separately rejected as unreachable/outside normal lifecycle. |
| Verification-gap: real adapter configuration and normalization could regress while tests pass | medium | Pre-verified coverage gap. Patched with the injectable socket connection seam and assertions for origin, rotating auth, both event names, three supported payload envelopes, invalid payload rejection, and disposal. |
| Verification-gap: returned `deductionAmount` was only tested as missing | medium | Pre-verified financial accuracy gap. Patched with a non-null formatted deduction assertion while retaining a separate partial-result test for unavailable labels. |

## Design Notes

Backend emits the full DTO without a sequence number. Normalize each event to a hint containing `ticketId`, event kind, and optional `updatedAt`, but never use it as ticket truth. The screen already owns `_loadGeneration`, so every hint can reuse `_load()`; stale requests remain unable to commit. Socket failures stay inside the adapter and are non-fatal to HTTP operation.

## Verification

**Commands:**
- `flutter test --no-pub test/system_staff_warranty_realtime_test.dart --reporter expanded` — expected: focused lifecycle, stale-response, transport-failure, financial-state, and scaled-widget cases pass.
- `git diff --check -- pubspec.yaml pubspec.lock lib/services/system_staff_warranty_events.dart lib/screens/system_staff/system_staff_warranty_screen.dart test/system_staff_warranty_realtime_test.dart` — expected: no whitespace errors.

Broad analyzer, cross-story regression, E2E, and APK are deferred to the epic/release verification gate per the user's instruction.

**Run evidence (2026-11-29, repository root `D:\Doan\Mobile`):**

- RED — focused test exited 1 with the expected compile failures: missing `system_staff_warranty_events.dart`, event types, and `eventSource` injection.
- GREEN — focused realtime suite exited 0: 3/3 tests passed, including 360×800 at text scale 1.3 and a partial financial DTO.
- Focused Epic 1 regression — exited 0: 38/38 tests passed across `system_staff_warranty_flow_test.dart`, `system_staff_warranty_actions_test.dart`, and `system_staff_warranty_realtime_test.dart`. The first combined run failed because the unconditional financial panel changed legacy card reachability; the conditional rendering correction passed the rerun.
- Targeted static analysis — `dart analyze` exited 0 with no issues for the event service, warranty screen, and realtime test.
- Dependency resolution — `flutter pub get` exited 0 and added only `socket_io_client` 3.1.6 plus its `socket_io_common` and `web_socket` transitives to the lockfile.
- Whitespace audit — `git diff --check` exited 0 for the tracked Story 1.4 files; formatter completed for the service, screen, and test.
- Not verified: no live Backend/socket session, emulator interaction, E2E, APK build, or release verification was run. The production handshake and actual event payloads require the isolated runtime gate planned for Epic 4.
- Post-review focused realtime suite — **PASS**, 6/6 tests. Focused Epic 1 warranty regression — **PASS**, 41/41 tests. Targeted analyzer remained clean for the event service, warranty screen, and realtime test; tracked and untracked whitespace audits reported no whitespace errors (only expected LF/CRLF notices for untracked files).

## Retrospective Suggestions

- Add a repository-local task-diff helper that accepts an explicit owned-file list plus a task-start snapshot. This run had a shared dirty screen whose Git baseline predated Stories 1.1–1.3, so producing a trustworthy Story 1.4-only review diff required reconstructing the pre-story file in a temporary directory.
- Add a Flutter/Dart harness preflight that detects SDK/cache access outside the workspace and selects the approved execution path immediately. Sandboxed `flutter test`, `flutter pub get`, and `dart format` repeatedly waited without output until rerun with SDK/cache permission.
- Add a CI guardrail for the focused warranty suites and targeted analysis, then expand it when the known full-suite baseline is repaired. No `.github` workflow or repository hook currently runs the documented checks, so contract/realtime regressions depend on an interactive harness run.
