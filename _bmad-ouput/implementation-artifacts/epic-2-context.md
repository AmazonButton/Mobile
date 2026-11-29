# Epic 2 Context: Reliable Rental Return Receipt

<!-- Compiled from planning artifacts. Edit freely. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Enable a verified SYSTEM_STAFF operator to locate any rental-return request across server pages, confirm physical receipt safely, recover from slow or failed requests without duplicate mutations or lost inspection work, and understand the actual hardware and deposit-refund outcomes returned by Backend. The workflow must keep physical receipt and financial approval visibly distinct so Mobile never implies that receiving a device also completed a refund.

## Stories

- Story 2.1: Find Every Return Request Reliably
- Story 2.2: Confirm Receipt Once and Retry Safely
- Story 2.3: Display the Actual Receipt and Refund Outcome

## Requirements & Constraints

- The return list calls `GET /rentals/returns` with `status`, `search`, `page`, and `pageSize`, uses server pagination, debounces search, resets search changes to page 1, and prevents stale request completions from replacing current results, errors, or loading state.
- Receipt confirmation calls the Backend-supported return endpoint, accepts an optional inspection note of at most 500 characters, prevents repeated submission while a request is active, preserves the note after retryable failure, and exposes a safe retry path.
- Confirmation success must be server-authoritative. Mobile renders device inventory state, receipt state, movement or rental completion data when present, and the returned deposit-refund code, amount, and status. It does not derive or invent financial state.
- UI success requires a successful response or confirming server read. Duplicate taps and out-of-order completions must not duplicate mutations or regress visible state.
- New controls need readable semantic labels, explicit disabled/loading feedback, reachable scrolling, and supported-phone usability. Focused service/widget regression coverage uses Backend-main pagination and response envelopes through public Mobile seams.
- Backend `main` commit `8336825` is the contract authority. Web may inform interaction quality only where it does not conflict. Web and Backend are read-only, and unrelated dirty Mobile files must remain untouched.

## Technical Decisions

- Keep the existing layered client boundary: the returns screen owns transient presentation and interaction state; `SystemStaffApiService` owns return request/response normalization; `ApiConfig` owns endpoint paths; the shared client owns transport and authentication. Screens do not construct raw URLs.
- Normalize `page`, `pageSize`, `total` or `totalItems`, and `totalPages` in the service response type. Treat API identifiers as strings at the service/UI boundary and reject explicit `success: false` envelopes even when HTTP status is successful.
- The return list owns independent pagination metadata, loading/error state, and a monotonically increasing request generation or equivalent cancellation token. Search, filter, page changes, and disposal invalidate the active generation; only the latest generation may update visible state.
- Receipt mutation owns one in-flight guard. On failure, preserve retryable input. On success, display the returned response or a confirming re-read rather than a locally fabricated transition.
- Model technical receipt state and financial refund state independently. Missing refund state is shown as unavailable or pending verification, never inferred from receipt completion.
- Preserve Backend error messages, distinguishing validation/conflict results from uncertain network outcomes. Regression fixtures cover multiple pages, stale responses, duplicate submission, failure/retry, and Backend-main envelope shapes before changing production behavior.
- Retain production defaults while allowing constructor injection of `SystemStaffApiService` for focused widget tests. Tests assert through public service and widget interactions rather than private state.

## UX & Interaction Patterns

- Paginated results show the current page with previous/next controls and clear disabled/loading feedback.
- Search changes are debounced, reset pagination, and never flash results or errors from an older query.
- Inspection notes and other retryable form values survive failed submission; confirmation remains guarded until the active request completes.
- Receipt result presentation separates the hardware outcome from the financial refund outcome and labels returned identifiers, statuses, and amounts without implying refund approval.
- Widget verification covers interaction and scrolling at a 360×800 logical viewport with text scale 1.3; pagination and dialog actions remain reachable.

## Cross-Story Dependencies

Story 2.1 establishes the stale-safe paginated return dataset used by the later receipt flow. Story 2.2 depends on that discoverability and adds guarded, retryable receipt confirmation. Story 2.3 depends on the confirmed response contract from Story 2.2 and renders its hardware and financial results. The complete Epic 2 flow is later consumed by the isolated SYSTEM_STAFF E2E journey, which additionally requires an authorized local Backend, staff credentials, and seeded return fixtures.
