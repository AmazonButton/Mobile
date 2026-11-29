---
name: 'SmartOrder Mobile SYSTEM_STAFF Workflow Parity'
type: architecture-spine
purpose: build-substrate
altitude: feature
paradigm: 'Layered client with server-authoritative state'
scope: 'Mobile-only device warehouse, warranty, rental-return, regression, and E2E work'
status: final
created: '2026-11-28'
updated: '2026-11-28'
binds: [FR-1, FR-2, FR-3, FR-4, FR-5, FR-6, FR-7, FR-8, FR-9, FR-10, FR-11, FR-12, FR-13, FR-14, FR-15]
sources:
  - '../../prds/prd-Mobile-2026-11-28/prd.md'
  - 'Mobile working tree at planning time'
  - 'Backend main 8336825ab2e44e95ce89b01f1f12c8347182b56d (read-only)'
  - 'Web dev 21aef301777bd0b9b4ceb4001540ab318b127290 (read-only)'
companions: []
---

# Architecture Spine — SmartOrder Mobile SYSTEM_STAFF Workflow Parity

## Design Paradigm

Use the existing layered Flutter client with server-authoritative state:

```mermaid
flowchart LR
  UI[System Staff Screens] --> SVC[SystemStaffApiService]
  SVC --> CLIENT[ApiClient]
  CLIENT --> CFG[ApiConfig]
  CLIENT --> API[Backend main contract]
  API --> SVC
  SVC --> UI
  FIX[Contract Fixtures] --> TEST[Widget and Service Tests]
  TEST --> UI
  TEST --> SVC
```

Screens own transient presentation state and user interaction. `SystemStaffApiService` owns request/response normalization. `ApiClient` owns transport, authentication, and shared error behavior. `ApiConfig` owns endpoint construction. Backend owns business truth and transition validity.

## Invariants & Rules

### AD-1 — Backend-main contract precedence [ADOPTED]

- **Binds:** FR-2, FR-3, FR-4, FR-7, FR-9, FR-11, FR-12
- **Prevents:** Mobile reproducing a Web action or state that the deployed Backend rejects or does not return.
- **Rule:** Backend `main` commit `8336825` is authoritative. Web `dev` may define interaction quality only where it does not conflict. Contract conflicts become explicit external dependencies, not Mobile workarounds.

### AD-2 — Single API boundary [ADOPTED]

- **Binds:** all implementation stories
- **Prevents:** screens constructing inconsistent paths, envelopes, pagination, or error parsing.
- **Rule:** New or changed SYSTEM_STAFF HTTP behavior is implemented in `SystemStaffApiService` using `ApiConfig`; screens call service methods and never construct raw endpoint URLs. `SystemStaffApiService` also rejects an explicit `success: false` envelope so this initiative does not need to change shared `ApiClient` semantics.

### AD-3 — Server-authoritative mutations

- **Binds:** FR-3, FR-6, FR-7, FR-9
- **Prevents:** false success, duplicate mutation, and locally fabricated financial state.
- **Rule:** Each mutation has one in-flight guard. UI success and result state come from the response or a confirming server re-read. Failure preserves user input and selection where retry is safe.

### AD-4 — Ordered composed actions

- **Binds:** FR-3
- **Prevents:** a warranty ticket being resolved after its prerequisite device mutation failed.
- **Rule:** Composed actions execute device mutation first and ticket resolution second. A failure stops the chain. Hold-duration mutation is idempotent (`2000 ms`). Before additive warranty extension, capture `warrantyUntil`; after uncertainty, re-read device and ticket: if extension landed and ticket is pending, resolve only; if neither landed, allow extension retry; if the observed state is ambiguous, block automatic retry and require refresh. Never repeat an additive extension without reconciliation.

### AD-5 — Paginated-loader generation ownership

- **Binds:** FR-1, FR-5, FR-8
- **Prevents:** slow older requests overwriting current page, filter, or search results.
- **Rule:** Each independently paginated dataset owns its page metadata, loading state, and monotonically increasing request generation (or equivalent cancellation token). Only the latest generation may update items, pagination, error, or loading state. Search/filter/page changes and `dispose` invalidate the active generation.

### AD-6 — Separate technical and financial state

- **Binds:** FR-4, FR-7
- **Prevents:** implying refund approval or payout from a technical transition.
- **Rule:** Technical state and refund state are modeled and rendered separately. Refund badges require a Backend-returned status; absence is displayed as unavailable/pending verification rather than invented.

### AD-7 — Contract fixtures before behavioral repair

- **Binds:** FR-13, FR-14
- **Prevents:** tests encoding Web-only behavior or accidental response-shape assumptions.
- **Rule:** Screens accept optional constructor-injected `SystemStaffApiService` and event-source dependencies while retaining production defaults. Regression fixtures cite Backend `main` envelopes and cover multi-page, duplicate-submit, stale-response, partial-failure, HTTP conflict, and uncertain-network cases before the corresponding production behavior is changed.

### AD-8 — Read-only external repositories [ADOPTED]

- **Binds:** all work
- **Prevents:** scope expansion into Web or Backend and accidental cross-repository mutation.
- **Rule:** Web and Backend clones are inspection-only. All code, tests, configuration, planning records, and build artifacts created by this initiative live in the Mobile workspace or temporary ignored locations.

### AD-9 — Warranty realtime lifecycle ownership

- **Binds:** FR-1
- **Prevents:** leaked listeners, duplicate refreshes, and transport-specific code inside widgets.
- **Rule:** An injectable `SystemStaffWarrantyEventSource` owns socket transport and exposes normalized created/updated events. `SystemStaffWarrantyScreen` subscribes once in `initState`, refreshes through its stale-safe loader, and cancels in `dispose`. Events are refresh hints only; HTTP remains the source of ticket truth. Connection failure never blocks manual use.

### AD-10 — Bulk import ownership and acquisition

- **Binds:** FR-10
- **Prevents:** CSV parsing/validation rules diverging between dialog state, tests, and file acquisition.
- **Rule:** A pure Mobile-owned parser/validator module owns delimiter/header aliases, normalization, duplicate/code/MAC validation, and the 500-row limit. UI may acquire UTF-8 CSV through `file_picker` or pasted text, but both paths feed the same pure module and preview model.

### AD-11 — Mutating E2E fail-closed gate

- **Binds:** FR-14, FR-15
- **Prevents:** an integration test mutating the default remote or production-like Backend.
- **Rule:** Mutating E2E refuses to start unless `ALLOW_MUTATING_STAFF_E2E=true`, the base URL host is `127.0.0.1`, `localhost`, or `10.0.2.2`, and all required staff token and seeded fixture identifiers are non-empty. Secrets remain in an ignored local define file and are never logged.

### AD-12 — Accessibility verification floor

- **Binds:** NFR-4, UX-DR1 through UX-DR8
- **Prevents:** new controls being visually present but unlabeled, unreachable, or clipped on supported phones.
- **Rule:** Every new actionable control has a semantic label/tooltip and explicit busy/disabled feedback. Widget verification covers scrolling and interaction at a 360×800 logical viewport with text scale 1.3; pagination and dialog actions remain reachable.

## Consistency Conventions

| Concern | Convention |
| --- | --- |
| IDs | Treat API IDs as strings at the UI/service boundary; uppercase device IDs/codes only where the contract defines normalization. |
| Pagination | Normalize `page`, `pageSize`, `total`/`totalItems`, and `totalPages` inside the service response type. |
| Envelopes | Parse `success`, `message`, `data`, and `pagination`; do not treat HTTP 2xx with explicit failure as success. |
| Errors | Preserve `ApiException` messages; distinguish validation/conflict from uncertain network outcomes. |
| Mutation state | One busy key per actionable record or one form-level submit guard; controls remain disabled until completion. |
| Search | Debounce text input, reset page to 1, and invalidate prior request generations. |
| Financial display | Format server-returned amounts; never derive refund workflow state from ticket technical status. |
| Tests | Use public service and widget seams with contract fixtures; avoid private-state assertions. |
| Realtime | Normalize transport events through `SystemStaffWarrantyEventSource`; widgets never depend directly on socket payloads. |
| CSV | Pure parser/validator is the single owner; file and paste inputs share it. |
| E2E | Local-only allowlist plus explicit mutation opt-in; missing config is a test failure before login or mutation. |

## Stack

| Name | Version |
| --- | --- |
| Flutter | 3.47.7 stable |
| Dart SDK constraint | ^3.11.5 |
| provider | ^6.1.2 |
| http | ^1.6.0 |
| flutter_test | Flutter SDK 3.47.7 |
| integration_test | Flutter SDK 3.47.7 |
| socket_io_client | 3.1.6 |
| file_picker | 13.4.1 |

## Structural Seed

```text
lib/
  screens/system_staff/            # transient UI and interaction state
  services/system_staff_api_service.dart  # SYSTEM_STAFF API boundary
  services/system_staff_warranty_events.dart # normalized realtime event source
  services/api_config.dart         # endpoint paths/base URL
  services/api_client.dart         # transport/auth/error behavior
  utils/system_staff_bulk_import.dart # pure CSV parser and validator
test/
  system_staff_*_test.dart         # contract-driven widget/service regressions
integration_test/
  system_staff_workflows_test.dart # isolated seeded end-to-end journey
```

## Capability → Architecture Map

| Capability / Area | Lives in | Governed by |
| --- | --- | --- |
| Warranty list/create/actions | warranty screen + staff service + event source | AD-1 through AD-9, AD-12 |
| Return list/receipt/result | returns screen + staff service | AD-2, AD-3, AD-5, AD-6, AD-7 |
| Device inventory/allocation | devices screen + staff service | AD-1, AD-2, AD-3, AD-5, AD-7, AD-12 |
| Bulk import/templates | devices screen + staff service + pure import module | AD-1, AD-2, AD-3, AD-7, AD-10, AD-12 |
| Runtime journey | integration test + isolated fixture config | AD-1, AD-7, AD-8, AD-11 |

## Deferred

- Web correction for Group C swap and unsupported warranty refund badges is owned outside this Mobile scope.
- Backend exposure of warranty deposit-refund workflow status is deferred until Backend owners publish a contract.
- Shared pagination/search widgets are optional refactoring after story-specific behavior is green; stories may keep local state if they obey AD-5.
- Production/staging deployment and Backend seeding are external operational dependencies; Mobile E2E consumes an explicitly authorized isolated target.
