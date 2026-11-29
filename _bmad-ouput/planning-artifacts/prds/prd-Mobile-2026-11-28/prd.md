---
title: SmartOrder Mobile SYSTEM_STAFF Workflow Parity
status: final
created: 2026-11-28
updated: 2026-11-28
sources:
  - Mobile working tree at planning time
  - Web dev 21aef301777bd0b9b4ceb4001540ab318b127290 (read-only)
  - Backend main 8336825ab2e44e95ce89b01f1f12c8347182b56d (read-only, authoritative API contract)
  - Backend dev 096b98724a93e1156d703e32bc0a6f10dfa5944a (read-only, historical only)
---

# PRD: SmartOrder Mobile SYSTEM_STAFF Workflow Parity

## 0. Document Purpose

This PRD defines the Mobile-only work required to make the SYSTEM_STAFF device warehouse, warranty, and rental-return workflows contract-compatible with the current Backend and behaviorally consistent with Web where Web does not conflict with Backend. It is the requirements source for architecture, story planning, implementation, regression coverage, and E2E verification. Web and Backend are read-only references and must not be modified.

## 1. Vision

A SYSTEM_STAFF operator must be able to complete the same operational jobs on Mobile that are available on Web without losing records to fixed first-page limits, submitting stale or duplicate actions, or presenting a transition that the Backend rejects. Mobile should consume and display the actual Backend response rather than fabricating financial state.

Backend `main` commit `8336825` is authoritative when Web and Backend disagree. Web `dev` commit `21aef30` remains the interaction reference for pagination, retry safety, form validation, and result presentation.

## 2. Target User and Journeys

### 2.1 Jobs To Be Done

- Operate platform device inventory and allocate valid warehouse devices to active stores.
- Create and triage technical warranty tickets using the Backend-supported fault and transition rules.
- Receive returned rental devices and distinguish hardware receipt from the financial refund queue.
- Recover safely from slow, failed, repeated, or out-of-order requests.

### 2.2 Key User Journeys

- **UJ-1 — Staff allocates warehouse devices.** An authenticated SYSTEM_STAFF operator searches all unassigned pages, selects devices, chooses an active store, submits allocation once, and sees the refreshed inventory.
- **UJ-2 — Staff creates and triages a warranty ticket.** The operator selects a supported fault code, reviews server-compatible deduction values, submits once, and applies only actions supported for the group and current status.
- **UJ-3 — Staff receives a returned rental device.** The operator locates any return across server pages, records an inspection note, confirms receipt once, and sees both the resulting inventory state and the separate refund state returned by Backend.
- **UJ-4 — Staff recovers from uncertainty.** When a request times out or list requests complete out of order, Mobile re-reads server state or ignores stale results and preserves editable input for a safe retry.

## 3. Glossary

- **SYSTEM_STAFF** — Platform technical operator authorized by Backend for device, warranty, and rental-return operations.
- **Technical state** — Warranty or return processing status such as `PENDING`, `APPROVED_SWAP`, `RESOLVED`, `REJECTED`, `PENDING_RECEIPT`, or `RECEIVED`.
- **Refund state** — Separate financial status returned by Backend, such as `PENDING_APPROVAL`; it must not be inferred when absent.
- **Unassigned device** — Device in the platform warehouse with no custody store or customer.
- **Stale response** — An older list request that completes after a newer request and must not overwrite current UI state.
- **Contract source** — Backend `main` commit `8336825`; Web is not authoritative where it conflicts with this source.

## 4. Features and Functional Requirements

### 4.1 Contract-Safe Warranty Operations

#### FR-1: Paginated and filterable warranty list

Mobile shall call `GET /warranty/tickets` with server pagination and support status, fault-group, device-ID, and store filters allowed by Backend.

**Consequences:**
- Page size is at most 100 and all pages are reachable.
- A stale or cancelled request cannot overwrite a newer filter/page result.
- Ticket created/updated events refresh or reconcile the visible list without duplicating rows.

#### FR-2: Complete ticket creation data

Mobile shall let SYSTEM_STAFF select every supported fault code for groups A–D and submit the Backend fields `deviceId`, `faultGroup`, `faultCode`, optional `storeId`, `depositAmount`, `deductionPercent`, and `inspectionNote`.

**Consequences:**
- Group A/B deduction is 0%; Group C is 30%; Group D is constrained to 70–100%.
- The UI communicates that Backend may prefer the rental deposit snapshot and clamp the submitted percentage.
- Failed creation preserves form values.

#### FR-3: Backend-authorized warranty transitions

Mobile shall expose transitions compatible with Backend `main`:

- `GROUP_A + PENDING`: approve swap.
- `GROUP_B + PENDING`: optional Web-parity composed action that updates hold duration to 2000 ms and resolves only after the device update succeeds.
- `GROUP_C/GROUP_D + PENDING`: lock device and display the returned resolved technical state.
- `PENDING`: reject, resolve with an explicit generic-resolution confirmation, or extend warranty by six months followed by resolution only after extension succeeds.
- `APPROVED_SWAP`: resolve.

**Consequences:**
- Mobile must not offer Group C swap while Backend rejects it.
- Multi-call actions never resolve the ticket when the preceding device mutation failed.
- HTTP 409 and uncertain network outcomes trigger a server re-read before retry.

#### FR-4: Separate technical and financial presentation

Mobile shall display warranty ticket technical state and the monetary deduction/refund amounts returned by the warranty DTO. It shall display refund workflow status only when Backend actually returns that status from an applicable response.

**Consequences:**
- Mobile does not fabricate `PENDING_APPROVAL`, `PENDING_PAYOUT`, or `REFUNDED` on warranty list data that lacks `depositRefundStatus`.
- The known Web/Backend mismatch remains documented as an external dependency.

### 4.2 Reliable Rental Return Receipt

#### FR-5: Paginated, cancellable return list

Mobile shall call `GET /rentals/returns` with `status`, `search`, `page`, and `pageSize`, provide server pagination, debounce search, and prevent stale results.

#### FR-6: Safe receipt confirmation

Mobile shall validate an optional inspection note to the Backend maximum of 500 characters, prevent duplicate submission, preserve the note after failure, and allow retry.

#### FR-7: Render the actual receipt result

After `POST /rentals/returns/:returnId/confirm-receipt`, Mobile shall render the returned device inventory state, receipt state, movement/rental completion information when present, and the returned deposit-refund code, amount, and status.

**Consequences:**
- Hardware receipt and financial approval are visibly separate.
- A received record can reopen in a read-only result view when its response/list data supports it.

### 4.3 Scalable Device Warehouse and Templates

#### FR-8: Paginate unassigned inventory

Mobile shall expose every server page from `GET /devices/unassigned` rather than fixing the request to page 1 with 40 items. Search and page changes shall reject stale results.

#### FR-9: Contract-aware allocation

Mobile shall present only active stores when feasible, submit `{storeId, deviceIds}`, disable duplicate submission, and display Backend rejection for inactive stores or ineligible devices without losing the selection.

#### FR-10: Validated bulk import

Mobile shall support CSV/text preview for up to 500 rows, validate required identifiers, duplicate identifiers, code format, and MAC format, allow invalid-row removal/editing, and send only valid normalized rows to `POST /devices/bulk-import`.

#### FR-11: Template deployment contract

Mobile shall retain list/range deployment and partial-result details, enforce 1–100 device IDs, and constrain `padLength` to Backend's 1–8 range.

#### FR-12: Honest batch generation

Mobile may submit Backend-supported batch fields but must not promise a prefix/model outcome that the current Backend service ignores.

### 4.4 Verification and Release Evidence

#### FR-13: Regression coverage

Each behavior change shall have a focused service/widget regression test using public Mobile service/provider/widget seams. Contract fixtures shall model Backend `main` envelopes and pagination.

#### FR-14: Staff E2E journey

A dedicated integration journey shall verify authentication into the SYSTEM_STAFF workspace and the three workflows against an isolated seeded Backend target. Tests that mutate data must not run against production data.

#### FR-15: Testable APK handoff

After relevant tests and Android build checks pass, produce a debug APK configured for the authorized test Backend and report its path and unverified external dependencies.

## 5. Cross-Cutting Non-Functional Requirements

- **NFR-1 — Authorization:** Mobile shall expose these workflows only to a verified SYSTEM_STAFF session and rely on Backend authorization for every mutation.
- **NFR-2 — Data integrity:** No UI success may be shown before a successful response or a server re-read confirms the transition.
- **NFR-3 — Concurrency safety:** Duplicate taps and stale list responses cannot create duplicate mutations or regress visible state.
- **NFR-4 — Accessibility:** New controls must have readable labels, disabled/loading states, and usable scrolling on supported phone viewports.
- **NFR-5 — Maintainability:** Endpoint construction remains in `SystemStaffApiService`/`ApiConfig`; screens do not duplicate raw URL construction.
- **NFR-6 — Scope safety:** Do not modify, commit, or push Web or Backend. Do not change unrelated dirty Mobile files.
- **NFR-7 — Contract provenance:** Tests and planning artifacts identify Backend `main` and Web `dev` source commits used for decisions.

## 6. Non-Goals

- Fixing Web's Group C swap button or its unsupported warranty refund-status display.
- Modifying Backend DTOs, authorization, transitions, or deployment.
- Adding financial refund approval actions to SYSTEM_STAFF.
- Redesigning unrelated Mobile navigation or customer/store-owner workflows.
- Treating Backend `dev` as current; it predates the relevant modules.

## 7. Delivery Order

1. Establish contract fixtures and focused failing tests.
2. Correct and complete warranty behavior without reproducing Web/Backend conflicts.
3. Add return pagination, request safety, retry preservation, and result rendering.
4. Add unassigned-device pagination and allocation request safety.
5. Add bulk CSV validation and correct template deployment limits.
6. Add isolated SYSTEM_STAFF E2E coverage.
7. Run targeted tests, analyze relevant scope, build the debug APK, and record limitations.

## 8. Success Metrics

- **SM-1:** Every Backend-supported warranty transition in FR-3 has a passing regression test; no test expects Group C swap.
- **SM-2:** Fixture datasets with more than one page are fully reachable for warranty, returns, devices, and unassigned devices.
- **SM-3:** Duplicate submit and out-of-order response tests pass for all mutated/listed workflows.
- **SM-4:** The seeded E2E journey completes all three workflows or records an explicit external blocker per step.
- **SM-5:** A debug APK builds successfully after task-scoped tests pass.

## 9. Open External Dependencies

1. Web Group C swap conflicts with Backend main; Mobile follows Backend until those repositories are reconciled by their owners.
2. Backend warranty DTO lacks `depositRefundStatus`; Mobile cannot truthfully reproduce Web's three-stage warranty refund badge.
3. E2E requires an isolated Backend URL, a SYSTEM_STAFF credential/token, and seeded device/warranty/return fixtures.
4. Backend batch generation currently ignores prefix/model; Mobile copy must remain conservative.

## 10. Assumptions Index

- The initiative is internal/pre-release and prioritizes Backend compatibility over pixel-identical Web parity.
- Backend `main` is the deployed or intended contract; Backend `dev` is historical because it lacks the relevant modules.
- Existing Mobile visual language remains in place; this initiative changes behavior and state communication, not brand design.
