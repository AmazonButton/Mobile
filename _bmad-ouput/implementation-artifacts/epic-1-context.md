# Epic 1 Context: Contract-Safe Warranty Operations

<!-- Compiled from planning artifacts. Edit freely. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Enable a SYSTEM_STAFF operator to find, create, and triage warranty tickets on Mobile using the current Backend contract, with complete fault and financial inputs, safe multi-call actions, resilient list behavior, and truthful state communication. Backend main commit `8336825ab2e44e95ce89b01f1f12c8347182b56d` is the business authority; Web dev commit `21aef301777bd0b9b4ceb4001540ab318b127290` is an interaction reference only where it does not conflict. All implementation remains in Mobile; Web and Backend are read-only.

## Stories

- Story 1.1: Find Every Warranty Ticket Reliably
- Story 1.2: Create a Complete Warranty Ticket
- Story 1.3: Apply Backend-Supported Warranty Actions Safely
- Story 1.4: Reconcile Realtime and Warranty Result State

## Requirements & Constraints

- The warranty list must use server pagination and support status, fault-group, device-ID, and store filters. Every page must remain reachable, and a cancelled or stale request must never overwrite a newer page/filter result or expose its error/loading completion.
- Ticket creation must support the complete Backend payload: device ID, group, fault code, optional store, deposit amount, deduction percentage, and inspection note. Supported group policy is A/B at 0%, C at 30%, and D at 70–100%; Backend may prefer the rental deposit snapshot and clamp the submitted deduction.
- Backend-authorized transition policy governs Mobile behavior. Group A pending tickets may approve a swap. Group B may use the composed hold-duration action. Group C and D pending tickets use lock/settle behavior. Pending tickets may reject, explicitly resolve, or extend warranty before resolution; approved swaps may resolve.
- Mobile must not implement Web's Group C swap action because Backend rejects it. The conflict is external to this Mobile scope.
- Technical ticket state and financial/refund state are distinct. Display ticket amounts and technical status returned by the warranty DTO, but never fabricate `PENDING_APPROVAL`, `PENDING_PAYOUT`, or `REFUNDED` when Backend did not return a refund workflow status.
- No UI success is shown before a successful response or confirming server read. Duplicate taps and stale responses cannot duplicate mutations or regress visible state.
- Each behavior change requires contract-driven regression coverage through public service/widget seams. Fixtures must represent Backend-main envelopes and cover multi-page data, stale responses, duplicate submit, HTTP conflict, and uncertain network outcomes.
- New controls must expose readable semantic labels and explicit busy/disabled states. Widget verification must exercise scrolling and actions at a 360×800 logical viewport with text scale 1.3.

## Technical Decisions

- Retain the layered, server-authoritative client. Screens own transient presentation state; `SystemStaffApiService` owns request/response normalization; `ApiClient` owns transport/authentication; `ApiConfig` owns endpoint construction. Screens never construct raw paths.
- `SystemStaffApiService` rejects an explicit `success: false` envelope locally to this feature; do not broaden shared `ApiClient` semantics as part of this epic.
- Warranty screens accept optional constructor-injected API and event-source dependencies while keeping production defaults. Tests use these public seams rather than private-state assertions.
- The warranty list owns page metadata, loading/error state, and a monotonically increasing request generation. Search, filter, page change, refresh, and disposal invalidate the active generation. Only the latest generation may update items, pagination, errors, or loading state.
- Every mutation has a single in-flight guard and preserves retryable form input. For composed actions, mutate the device first and resolve the ticket second; prerequisite failure stops the chain.
- Hold-duration mutation is idempotent at 2000 ms. Warranty extension is additive: capture `warrantyUntil` before mutation, and after an uncertain result re-read device and ticket. If extension landed and the ticket remains pending, resolve only; if neither landed, allow retry; ambiguous state blocks automatic retry and requires refresh.
- `SystemStaffWarrantyEventSource` owns socket transport and emits normalized created/updated hints. The screen subscribes once, refreshes through the same stale-safe HTTP loader, and cancels once on disposal. HTTP remains authoritative, and realtime connection failure must not block manual operation.
- The realtime adapter uses `socket_io_client` 3.1.6. No socket payload shape leaks into widgets.

## UX & Interaction Patterns

- Pagination shows current page with previous/next controls and disables unavailable or loading actions.
- Filter/search changes reset to page 1 and do not flash results from an older query.
- Form values survive validation and transport failures so the operator can correct or retry without re-entry.
- Warranty actions appear only for supported group/status combinations. Destructive or financially significant transitions require explicit confirmation, and controls remain disabled while a request chain is active.
- Technical status and returned monetary values are presented separately; unavailable refund workflow data is not replaced with a guessed badge.
- Realtime is progressive enhancement: manual refresh remains visible and usable when the event transport is unavailable.

## Cross-Story Dependencies

- Story 1.1 establishes the injectable API seam and stale-safe paginated loader used by later warranty stories.
- Story 1.2 builds ticket creation on the established service/widget seam.
- Story 1.3 depends on the complete ticket model and adds guarded transition sequencing and uncertainty reconciliation.
- Story 1.4 depends on the shared stale-safe loader and finalized ticket/action presentation to add event refresh and truthful result-state rendering.
- E2E verification and APK release occur in Epic 4 after this epic and the return/device epics are complete. An isolated Backend and seeded SYSTEM_STAFF fixtures remain external prerequisites for that later work.
