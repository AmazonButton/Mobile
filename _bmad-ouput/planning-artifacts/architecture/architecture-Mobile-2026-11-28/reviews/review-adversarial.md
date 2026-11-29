# Adversarial Architecture Review

## Verdict

**FAIL — tighten the spine before dispatching independent implementation stories.** The direction is sound, but compliant story teams can still make incompatible choices at four load-bearing seams: normalized data ownership, realtime refresh ownership, composed-action reconciliation, and E2E environment safety. Two of those gaps can produce incorrect mutations or production-data risk.

## Review Method

The review constructed pairs of independently implemented units that obey every current AD literally, then checked whether their outputs, lifecycle, and safety behavior remain compatible.

## Critical Findings

### C1. Mutating E2E tests can obey the spine and still target production

**Constructed units:**

- The E2E story reads `API_BASE_URL` from the same configuration mechanism used by the app and requires a SYSTEM_STAFF token.
- The APK/build story uses the repository's default remote Backend when no override is supplied.

Both obey AD-1, AD-7, AD-8 and the Deferred statement that E2E consumes an authorized isolated target. Nothing enforceable rejects the default production-like URL, requires a local/staging allowlist, or fails closed when fixture identifiers are absent. The resulting test can mutate device allocation, warranty, and return data on the wrong environment.

**Required tightening:** Add an AD that makes the E2E harness fail closed unless all of the following are true: an explicit test-only opt-in is set; `API_BASE_URL` matches an allowlisted isolated host; fixture token/device/ticket/return identifiers are present; and the host is not the app default. Secrets must be injected from an ignored local file or CI secret and never logged. Define cleanup/idempotency expectations for partially completed journeys.

### C2. Composed warranty actions lack a deterministic reconciliation state machine

**Constructed units:**

- Group-B implementation calls the device mutation, receives a timeout after the server applied it, re-reads the ticket (still `PENDING`), and retries the device mutation before resolving.
- Six-month-extension implementation calls the device mutation, receives the same uncertain outcome, re-reads both records, detects the warranty changed, and proceeds directly to resolve.

Both satisfy AD-4's “re-read server state before exposing retry,” yet they produce different repeat-mutation behavior. A repeated extension can add another six months; a repeated hold update may be harmless, but the spine does not distinguish idempotent from additive prerequisites. It also does not say what to do if prerequisite succeeds and resolve fails, if ticket resolves concurrently, or if the device snapshot cannot prove whether the prerequisite applied.

**Required tightening:** Define one reconciliation table owned by the service/orchestrator for every composed action: initial precondition, prerequisite evidence, retry safety, second-step condition, and terminal UI result. Additive extension must record/compare the pre-action warranty value and never repeat blindly. A ticket already in the intended terminal state is success; a conflicting state is surfaced, not overwritten.

## High Findings

### H1. Raw maps remain a second source of truth despite “response normalization”

**Constructed units:**

- Warranty story reads `pagination['total']` and uses raw ticket maps with optional `depositRefundStatus`.
- Return story reads `pagination['totalItems']` and nested `depositRefund`, while device story falls back to `items.length` when metadata is absent.

All use `SystemStaffApiService` and therefore comply with AD-2 and the Pagination convention. The current service nevertheless returns raw `Map<String, dynamic>` pagination and item maps, so each screen can normalize the same concepts differently. AD-6 similarly requires separate technical/financial state without fixing a shared shape or the owner of absence semantics.

**Required tightening:** Require service-owned immutable result/value types (or one documented normalized map schema) for page metadata, warranty tickets, return rows/results, refund state, deployment results, and bulk-import rows. Fix canonical field names and absence behavior. Screens may format values but may not reinterpret envelopes or nested response shapes.

### H2. Realtime event lifecycle and refresh ownership are unspecified

**Constructed units:**

- Warranty story subscribes to `WARRANTY_TICKET_CREATED/UPDATED` in the warranty screen and reloads the visible page.
- Workspace story subscribes at the staff shell/provider level and also reloads fleet/ticket data.

Both satisfy FR-1 and do not violate any AD. Together they create duplicate listeners, duplicate requests, refreshes after disposal, or inconsistent filtering. Conversely, each team could assume the other owns subscriptions and ship no realtime refresh.

**Required tightening:** Add an AD naming the single subscription owner, lifecycle (authenticate/attach, role/session change, dispose/logout), event-to-cache/list invalidation behavior, deduplication key (`ticketId` plus updated timestamp/version), and fallback behavior when realtime is unavailable. Specify whether events patch normalized state or trigger a generation-safe reload.

### H3. The public test seam is not architecturally fixed

**Constructed units:**

- Warranty tests refactor `SystemStaffApiService` to accept an injected `ApiClient`.
- Returns tests wrap the singleton in a screen-level callback/repository while device tests manipulate global `ApiClient` state.

Each can claim compliance with AD-2 and the Tests convention. Their seams are incompatible and can leak state across tests because the current service is a singleton with a privately constructed client.

**Required tightening:** Decide one public injection seam for all SYSTEM_STAFF screens—prefer a service interface/constructor-injected client or provider-owned service—and one reset/lifecycle rule. Contract fixtures and widget tests must use that seam; production may retain a singleton factory only behind it.

### H4. Generation/cancellation rules are underspecified at lifecycle boundaries

**Constructed units:**

- One screen increments a generation only when a request starts and checks it on success.
- Another increments on filter change/dispose and checks both success and error paths.

Both satisfy AD-5's “monotonically increasing request generation,” yet the first can show an obsolete error after a newer success, clear loading for the wrong generation, or update after disposal. Search debounce timers can also fire after navigation.

**Required tightening:** State the minimum algorithm: increment before every load and when invalidating/disposal; capture generation locally; gate success, error, pagination, and loading-finalization writes; cancel debounce timers on replacement/dispose; reset page before starting the filter/search generation.

## Medium Findings

### M1. Mutation-guard identity is ambiguous

“One busy key per actionable record or one form-level submit guard” allows one story to key by ticket/return/device ID and another by action name. A composed action and a list refresh can re-enable controls between steps. Define a canonical operation key (`resourceType:resourceId:action`) and keep it held for the entire composed action/reconciliation cycle.

### M2. Result persistence after dialog close is not owned

FR-6/FR-7 require preserved retry input and a readable receipt result. The spine does not say whether modal state, screen state, or normalized service state owns the draft/result. Independent implementations can close before mutation or discard success details during list refresh. Bind draft and last-confirmation result to screen-level state until explicit dismissal, with controllers disposed only after the terminal result is dismissed.

### M3. Contract fixture provenance can drift silently

AD-7 says fixtures cite Backend main but does not define a manifest or validation point. Story teams can embed different subsets of commit `8336825` and later update one without the others. Require one fixture manifest containing source commit, endpoint, request, response, and business-rule notes, consumed across service/widget/E2E tests.

### M4. Socket-driven and user-driven reloads have no coalescing rule

Even with a single subscription owner, rapid ticket events and pull-to-refresh can trigger overlapping current-generation requests. Define coalescing or latest-wins behavior and whether a pending refresh flag causes one follow-up load.

## Proposed New/Tightened Decisions

1. **E2E environment gate:** fail closed on non-isolated/non-allowlisted API targets and missing fixture inputs.
2. **Normalized domain/page types:** service owns canonical response shapes; screens never interpret raw envelopes.
3. **Realtime ownership:** exactly one session-scoped event owner with lifecycle, deduplication, and generation-safe invalidation.
4. **Composed-action reconciliation:** service-owned state table per action, including additive-operation evidence and concurrency outcomes.
5. **Unified injection seam:** one testable service/client boundary used by all three screens.
6. **Generation algorithm:** gate every state write—including error/loading—and dispose timers/listeners deterministically.

## Positive Observations

- Backend precedence and read-only external-repository scope are unambiguous.
- The separation of technical and financial state prevents a major class of false-status UI.
- The spine correctly recognizes stale responses and duplicate mutations as cross-story concerns rather than screen-local polish.
- The capability map covers all requested feature areas; the findings above are seam precision issues, not missing scope.
