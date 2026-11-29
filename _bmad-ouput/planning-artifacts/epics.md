---
status: final
stepsCompleted: [step-01-validate-prerequisites, step-02-design-epics, step-03-create-stories, step-04-final-validation]
inputDocuments:
  - prds/prd-Mobile-2026-11-28/prd.md
  - architecture/architecture-Mobile-2026-11-28/ARCHITECTURE-SPINE.md
  - Web dev 21aef301777bd0b9b4ceb4001540ab318b127290 (read-only source audit)
  - Backend main 8336825ab2e44e95ce89b01f1f12c8347182b56d (read-only source audit)
---

# Mobile - Epic Breakdown

## Overview

This document decomposes Mobile-only SYSTEM_STAFF parity requirements into implementable stories. Backend main is the authoritative API contract; Web dev is an interaction reference only where it does not conflict. No story may modify Web or Backend.

## Requirements Inventory

### Functional Requirements

- **FR-1:** Provide a server-paginated warranty list with status, group, device, and store filters; reject stale responses and reconcile ticket events.
- **FR-2:** Create warranty tickets with complete Backend-supported fault, store, deposit, deduction, and inspection fields.
- **FR-3:** Expose only Backend-supported warranty transitions and safely sequence composed device-plus-ticket actions.
- **FR-4:** Keep technical ticket state separate from financial/refund state and never fabricate absent refund workflow data.
- **FR-5:** Provide a server-paginated, debounced, stale-safe rental-return list.
- **FR-6:** Confirm return receipt once, enforce the 500-character note contract, preserve failed input, and allow safe retry.
- **FR-7:** Render actual hardware, rental, movement, and deposit-refund results from return confirmation.
- **FR-8:** Paginate/search all unassigned platform inventory.
- **FR-9:** Allocate selected devices with active-store UX validation, one in-flight mutation, and preserved selection on failure.
- **FR-10:** Preview and validate up to 500 bulk-import CSV/text rows before submitting normalized valid rows.
- **FR-11:** Preserve template list/range deployment and partial results while enforcing Backend limits, including `padLength <= 8`.
- **FR-12:** Keep batch-generation copy honest because Backend currently ignores requested prefix/model behavior.
- **FR-13:** Add focused service/widget regression coverage from Backend-main contract fixtures.
- **FR-14:** Add an isolated seeded SYSTEM_STAFF E2E journey for login and all three workflows.
- **FR-15:** Produce a testable debug APK after scoped verification and report external limitations.

### NonFunctional Requirements

- **NFR-1:** Only verified SYSTEM_STAFF sessions can reach these workflows; Backend remains the mutation authority.
- **NFR-2:** UI success requires a successful response or confirming server read.
- **NFR-3:** Duplicate taps and stale responses cannot duplicate mutations or regress visible state.
- **NFR-4:** New controls provide readable labels, loading/disabled states, scrolling, and supported-phone usability.
- **NFR-5:** HTTP behavior remains centralized in `SystemStaffApiService` and paths in `ApiConfig`.
- **NFR-6:** Web, Backend, and unrelated dirty Mobile files remain untouched.
- **NFR-7:** Tests and artifacts preserve contract provenance by commit.

### Additional Requirements

- **AR-1:** Apply Backend-main precedence over conflicting Web behavior; Group C remains lock/settle, not swap.
- **AR-2:** Use the existing layered client: screens own presentation, service owns normalization, client owns transport/auth, config owns endpoints.
- **AR-3:** Each list owns independent pagination metadata and request-generation/cancellation state.
- **AR-4:** Each mutation owns an in-flight guard and preserves retryable input/selection after failure.
- **AR-5:** Multi-call warranty actions mutate the device first, resolve the ticket second, and stop on prerequisite failure.
- **AR-6:** Model technical and financial state independently; no warranty refund badge without a Backend-returned status.
- **AR-7:** Contract fixtures precede production behavior changes and cover pagination, stale response, duplicate submit, partial failure, conflict, and network uncertainty.
- **AR-8:** E2E uses an explicitly authorized isolated target and secret fixture config that is ignored and never printed.
- **AR-9:** Backend `dev` is historical and must not drive implementation because it lacks the current modules.
- **AR-10:** The existing Mobile visual language is retained; this work does not introduce a new design system.

### UX Design Requirements

- **UX-DR1:** Every paginated list exposes current page and previous/next controls with disabled/loading feedback.
- **UX-DR2:** Search is debounced, resets to page 1, and never flashes results from an older query.
- **UX-DR3:** Warranty actions are visible only for supported group/status combinations and use explicit confirmation for destructive/financially significant transitions.
- **UX-DR4:** Form values, inspection notes, and device selections survive retryable failure.
- **UX-DR5:** Return receipt success separates hardware result from financial refund result and shows returned identifiers/statuses.
- **UX-DR6:** Bulk import shows valid/error counts, row-level reasons, editing/removal, and partial-result feedback.
- **UX-DR7:** Template deployment shows total, succeeded, failed, and per-device reasons for partial failure.
- **UX-DR8:** Controls prevent repeated submission while preserving an understandable recovery path.

### FR Coverage Map

- **FR-1:** Epic 1 — complete warranty listing and refresh behavior.
- **FR-2:** Epic 1 — complete contract-compatible ticket creation.
- **FR-3:** Epic 1 — safe Backend-authorized warranty transitions.
- **FR-4:** Epic 1 — truthful technical/financial presentation.
- **FR-5:** Epic 2 — scalable and stale-safe return listing.
- **FR-6:** Epic 2 — safe receipt confirmation and retry.
- **FR-7:** Epic 2 — actual receipt/refund result presentation.
- **FR-8:** Epic 3 — scalable unassigned inventory.
- **FR-9:** Epic 3 — safe device allocation.
- **FR-10:** Epic 3 — validated bulk CSV import.
- **FR-11:** Epic 3 — contract-compatible template deployment.
- **FR-12:** Epic 3 — honest batch-generation behavior/copy.
- **FR-13:** Epics 1–3 — regression coverage is completed with each behavior story.
- **FR-14:** Epic 4 — isolated SYSTEM_STAFF E2E journey.
- **FR-15:** Epic 4 — verified debug APK handoff.

## Epic List

### Epic 1: Contract-Safe Warranty Operations

SYSTEM_STAFF can find, create, and triage warranty tickets on Mobile using Backend-supported policy, complete fault/financial inputs, safe composed actions, and truthful state communication.

**FRs covered:** FR-1, FR-2, FR-3, FR-4, FR-13

### Epic 2: Reliable Rental Return Receipt

SYSTEM_STAFF can find any return request, confirm receipt exactly once, recover from failure, and see the actual hardware and refund outcome returned by Backend.

**FRs covered:** FR-5, FR-6, FR-7, FR-13

### Epic 3: Scalable Device Warehouse and Templates

SYSTEM_STAFF can operate inventory beyond the first page, allocate safely, validate/import large CSV batches, and deploy templates within Backend limits.

**FRs covered:** FR-8, FR-9, FR-10, FR-11, FR-12, FR-13

### Epic 4: Isolated End-to-End Verification and APK Handoff

The team can verify login and all three SYSTEM_STAFF journeys against an explicitly authorized isolated Backend, then install a debug APK with documented evidence and limitations.

**FRs covered:** FR-14, FR-15

## Epic 1: Contract-Safe Warranty Operations

SYSTEM_STAFF can find, create, and triage warranty tickets on Mobile using Backend-supported policy, safe composed actions, and truthful state communication.

### Story 1.1: Find Every Warranty Ticket Reliably

As a SYSTEM_STAFF operator,
I want server-paginated warranty search and filters,
So that I can find the correct ticket without stale results replacing my current view.

**Depends on:** None

**Requirements:** FR-1, FR-13; NFR-2, NFR-3, NFR-4, NFR-5; UX-DR1, UX-DR2

**External dependency:** Backend main warranty list contract at commit `8336825`.

**Acceptance Criteria:**

**Given** Backend returns multiple warranty pages
**When** the operator changes page, status, group, device ID, or store filter
**Then** Mobile sends the supported query fields and renders the returned pagination
**And** only the latest request generation may update items, pagination, error, or loading state.

**Given** the screen is disposed or a newer filter request starts
**When** an older request completes
**Then** it does not change visible state or emit a stale error.

**Given** a focused widget/service fixture with more than 30 records
**When** regression tests navigate pages and rapidly change filters
**Then** all records are reachable and stale-response tests pass at 360×800 with text scale 1.3.

### Story 1.2: Create a Complete Warranty Ticket

As a SYSTEM_STAFF operator,
I want to choose the full fault and financial inputs supported by Backend,
So that the ticket is classified correctly without hidden defaults.

**Depends on:** Story 1.1

**Requirements:** FR-2, FR-13; NFR-2, NFR-3, NFR-4, NFR-5; UX-DR4, UX-DR8

**External dependency:** Backend clamps group deduction rules and may prefer the rental deposit snapshot.

**Acceptance Criteria:**

**Given** the create dialog is open
**When** the operator selects group A, B, C, or D
**Then** Mobile offers the corresponding supported fault codes
**And** constrains deduction to 0%, 0%, 30%, or 70–100% respectively.

**Given** valid device, fault, optional store, deposit, deduction, and inspection data
**When** the operator submits once
**Then** `SystemStaffApiService` sends the Backend-supported payload
**And** the submit control remains disabled until completion.

**Given** validation or transport failure
**When** the request fails
**Then** form values remain available for correction or retry
**And** focused tests prove payload normalization and error preservation.

### Story 1.3: Apply Backend-Supported Warranty Actions Safely

As a SYSTEM_STAFF operator,
I want actions matched to ticket group and status,
So that Mobile never offers a transition the Backend rejects.

**Depends on:** Story 1.2

**Requirements:** FR-3, FR-13; NFR-1, NFR-2, NFR-3, NFR-5; UX-DR3, UX-DR8

**External dependency:** Web Group C swap remains an external mismatch; Backend main is authoritative.

**Acceptance Criteria:**

**Given** a pending Group A ticket
**When** actions render
**Then** approve-swap is available.

**Given** a pending Group C or D ticket
**When** actions render
**Then** lock-device is available and Group C swap is absent.

**Given** a pending Group B ticket
**When** “hold two seconds” is confirmed
**Then** Mobile updates device hold duration to 2000 ms before resolving the ticket
**And** it does not resolve if the device update fails.

**Given** a pending ticket eligible for six-month extension
**When** extension is confirmed
**Then** Mobile extends the device before resolving the ticket
**And** a timeout triggers device/ticket reconciliation before any retry so the additive extension cannot be repeated blindly.

**Given** a pending or approved-swap ticket
**When** generic resolve or reject is selected
**Then** Mobile exposes only Backend-supported status combinations and requires explicit confirmation.

**Given** duplicate taps, HTTP conflict, or uncertain network failure
**When** regression tests exercise each action
**Then** only one mutation chain runs and no local success is fabricated.

### Story 1.4: Reconcile Realtime and Warranty Result State

As a SYSTEM_STAFF operator,
I want warranty updates to refresh safely and display truthful technical/financial data,
So that I can act on current server state.

**Depends on:** Story 1.3

**Requirements:** FR-1, FR-4, FR-13; NFR-2, NFR-3, NFR-5; UX-DR3, UX-DR8

**External dependency:** Backend warranty DTO does not expose refund workflow status.

**Acceptance Criteria:**

**Given** the warranty screen is mounted
**When** a normalized ticket-created or ticket-updated event arrives
**Then** the screen refreshes through the same stale-safe HTTP loader
**And** exactly one subscription is cancelled during disposal.

**Given** realtime transport is unavailable
**When** the operator uses the screen
**Then** manual refresh and HTTP actions remain functional.

**Given** a warranty response contains deposit, deduction, and refund amounts but no refund workflow status
**When** the ticket renders
**Then** Mobile displays the returned amounts and technical state
**And** does not invent `PENDING_APPROVAL`, `PENDING_PAYOUT`, or `REFUNDED`.

**Given** injected fake API and event sources
**When** widget tests emit duplicate and out-of-order events
**Then** the rendered list remains current and listener lifecycle assertions pass.

## Epic 2: Reliable Rental Return Receipt

SYSTEM_STAFF can find any return request, confirm receipt once, recover from failure, and see the actual hardware and refund outcome.

### Story 2.1: Find Every Return Request Reliably

As a SYSTEM_STAFF operator,
I want server pagination and stable return search,
So that records beyond the first 30 are accessible without stale results.

**Depends on:** None

**Requirements:** FR-5, FR-13; NFR-3, NFR-4, NFR-5; UX-DR1, UX-DR2

**External dependency:** Backend main return-list contract at commit `8336825`.

**Acceptance Criteria:**

**Given** more than one page of returns
**When** the operator changes page or status
**Then** Mobile sends `page`, `pageSize`, `status`, and current search and exposes previous/next controls.

**Given** the operator types a search
**When** input changes rapidly
**Then** search is debounced, page resets to 1, and older results/errors/loading completions are ignored.

**Given** a 360×800 viewport with text scale 1.3
**When** widget tests navigate filters and pages
**Then** controls remain reachable and all fixture records can be found.

### Story 2.2: Confirm Receipt Once and Retry Safely

As a SYSTEM_STAFF operator,
I want receipt confirmation to preserve my inspection work and prevent duplicate submission,
So that temporary failures do not cause repeated mutations or lost notes.

**Depends on:** Story 2.1

**Requirements:** FR-6, FR-13; NFR-2, NFR-3, NFR-4, NFR-5; UX-DR4, UX-DR8

**Acceptance Criteria:**

**Given** a pending receipt
**When** the confirmation dialog opens
**Then** it provides inspection presets, accepts at most 500 characters, and labels the hardware-versus-financial consequence.

**Given** submission is in flight
**When** the operator taps confirmation again or tries to close the dialog
**Then** no second request is sent and busy/disabled feedback is visible.

**Given** Backend rejects or transport fails
**When** the request completes with error
**Then** the dialog and note remain for retry and the Backend message is shown.

**Given** focused widget tests
**When** failure then retry is simulated
**Then** the same note is submitted once per attempt and duplicate-submit assertions pass.

### Story 2.3: Display the Actual Receipt and Refund Outcome

As a SYSTEM_STAFF operator,
I want to see the receipt result returned by Backend,
So that I know where the device went and what financial step remains.

**Depends on:** Story 2.2

**Requirements:** FR-7, FR-13; NFR-2, NFR-4, NFR-5; UX-DR5

**Acceptance Criteria:**

**Given** confirmation succeeds
**When** Backend returns button, movement/rental completion, and deposit-refund data
**Then** the dialog remains open in result mode and shows inventory state, receipt state, refund code, amount, and status.

**Given** hardware receipt is complete but refund is `PENDING_APPROVAL`
**When** the result renders
**Then** technical and financial states are visually and semantically separate.

**Given** a received row with result data
**When** the operator reopens it
**Then** Mobile presents a read-only result without exposing confirmation again.

**Given** success fixtures with optional fields absent
**When** widget tests render the result
**Then** missing optional data is handled without fabricated values or crashes.

## Epic 3: Scalable Device Warehouse and Templates

SYSTEM_STAFF can operate inventory beyond the first page, allocate safely, validate/import CSV batches, and deploy templates within Backend limits.

### Story 3.1: Browse and Allocate All Unassigned Devices

As a SYSTEM_STAFF operator,
I want paginated unassigned inventory and safe allocation,
So that no eligible device is hidden and failed allocation does not lose my work.

**Depends on:** None

**Requirements:** FR-8, FR-9, FR-13; NFR-2, NFR-3, NFR-4, NFR-5; UX-DR1, UX-DR2, UX-DR4, UX-DR8

**Acceptance Criteria:**

**Given** more than 40 unassigned devices
**When** the operator searches or changes page
**Then** Mobile requests server pagination and every record is reachable
**And** stale requests cannot update items, errors, pagination, or loading state.

**Given** stores are loaded
**When** the allocation dialog opens
**Then** active stores are selectable and inactive stores are excluded or clearly blocked.

**Given** allocation is submitted
**When** the request is in flight or fails
**Then** duplicate submission is blocked and selected devices remain available after failure.

**Given** successful allocation
**When** Backend responds
**Then** relevant inventory pages/stats refresh and tests verify the normalized result.

### Story 3.2: Validate and Import Device CSV Batches

As a SYSTEM_STAFF operator,
I want one validated preview for file and pasted CSV input,
So that invalid or duplicate device rows are corrected before import.

**Depends on:** Story 3.1

**Requirements:** FR-10, FR-13; NFR-2, NFR-3, NFR-4, NFR-5; UX-DR4, UX-DR6, UX-DR8

**Acceptance Criteria:**

**Given** UTF-8 CSV from `file_picker` or pasted text
**When** it is parsed
**Then** the same pure parser supports comma/semicolon delimiters and supported header aliases.

**Given** up to 500 rows
**When** validation runs
**Then** it identifies missing IDs, invalid code/MAC formats, and duplicate device/button codes with row-level reasons.

**Given** invalid rows exist
**When** preview renders
**Then** submission is disabled and the operator can edit/remove rows or remove all invalid rows.

**Given** all remaining rows are valid
**When** submission succeeds or fails
**Then** normalized rows are sent once, partial result details are shown, and input remains after failure.

**Given** pure parser and widget tests
**When** delimiter, duplicate, limit, edit, and retry fixtures run
**Then** contract behavior and accessibility assertions pass.

### Story 3.3: Deploy Templates Within Backend Limits

As a SYSTEM_STAFF operator,
I want template deployment to enforce the actual Backend limits and report every result,
So that a batch does not fail because Mobile generated an invalid request.

**Depends on:** Story 3.2

**Requirements:** FR-11, FR-12, FR-13; NFR-2, NFR-3, NFR-4, NFR-5; UX-DR7, UX-DR8

**Acceptance Criteria:**

**Given** list-mode deployment
**When** device IDs are entered
**Then** Mobile enforces 1–100 normalized IDs.

**Given** range-mode deployment
**When** prefix, range, and padding are entered
**Then** Mobile enforces a valid range of at most 100 devices and `padLength` from 1 through 8.

**Given** Backend returns total, succeeded, failed, and per-device results
**When** deployment finishes
**Then** full, partial, and total failure states remain visible with per-device reasons.

**Given** batch generation is shown
**When** copy describes the outcome
**Then** it does not promise prefix/model behavior that Backend currently ignores.

**Given** regression fixtures
**When** boundary and partial-failure tests run
**Then** no request outside the Backend deployment contract is sent.

## Epic 4: Isolated End-to-End Verification and APK Handoff

The team can verify login and all three SYSTEM_STAFF journeys against an authorized isolated Backend and install a debug APK with evidence.

### Story 4.1: Run a Fail-Closed SYSTEM_STAFF E2E Journey

As a release tester,
I want an isolated automated Staff journey,
So that Mobile behavior is verified against real API state without risking production data.

**Depends on:** Stories 1.4, 2.3, and 3.3

**Requirements:** FR-14; NFR-1, NFR-2, NFR-6, NFR-7

**External dependency:** Local/isolated Backend, valid SYSTEM_STAFF token, and seeded fixture identifiers.

**Acceptance Criteria:**

**Given** mutation opt-in is absent, the API host is outside the local allowlist, or any fixture is missing
**When** the E2E suite starts
**Then** it fails before login or mutation and prints no secret.

**Given** authorized local configuration and seeded data
**When** the journey runs
**Then** it verifies Staff workspace routing, one representative warranty transition, one return receipt, and one device warehouse/template operation.

**Given** a step cannot run because an external fixture is unavailable
**When** results are recorded
**Then** that step is `CHƯA XÁC MINH` with its exact unlock condition rather than marked passed.

### Story 4.2: Verify and Produce the Debug APK

As a release tester,
I want a verified installable APK,
So that the synchronized Staff flows can be tested on Android hardware.

**Depends on:** Story 4.1

**Requirements:** FR-15; NFR-4, NFR-6, NFR-7

**Acceptance Criteria:**

**Given** task-scoped regression tests exist
**When** verification runs
**Then** targeted tests, relevant analysis, and the authorized E2E command are recorded with pass/fail counts and environment details.

**Given** required checks pass or remaining external blockers are explicitly documented
**When** the debug Android build runs
**Then** an APK is produced using the authorized test configuration and its exact path/hash is reported.

**Given** unrelated dirty files exist
**When** final review and handoff are prepared
**Then** only task-owned Mobile diffs/artifacts are reviewed and no Web/Backend file is modified, committed, or pushed.
