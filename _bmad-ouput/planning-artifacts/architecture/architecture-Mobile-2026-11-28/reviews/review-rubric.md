# Architecture Spine Rubric Review

**Artifact:** `ARCHITECTURE-SPINE.md`  
**Driving requirements:** `prd-Mobile-2026-11-28/prd.md`  
**Verdict:** CONCERNS  
**Date:** 2026-11-28

## Summary

The spine is mechanically clean, correctly treats Backend main as authoritative, ratifies the repository's layered API boundary, and covers the central mutation, pagination, financial-state, test, and external-repository divergence risks. It is suitable as a draft build substrate, but four consistency decisions remain underspecified enough that independently implemented stories can comply with every current AD and still diverge.

## Findings

### High — Realtime warranty ownership is absent

**Evidence:** PRD FR-1 requires `WARRANTY_TICKET_CREATED/UPDATED` reconciliation, but the dependency diagram, structural seed, capability map, and ADs name no socket/event boundary or lifecycle owner.

**Why it matters:** One story can subscribe inside the screen while another adds behavior to a shared socket/notification service. Both can obey the current spine yet differ on authentication, disposal, duplicate events, foreground lifecycle, and list reconciliation.

**Required disposition:** Add an AD that fixes subscription ownership and lifecycle. It should bind FR-1, require reuse of the existing authenticated socket boundary where available, require disposal on screen lifecycle, and define event handling as an invalidation/re-read or stable-ID upsert that cannot duplicate tickets.

### High — The public test seam is not architecturally fixed

**Evidence:** AD-7 requires public service/widget seams, but AD-2 does not say how `SystemStaffApiService` or screens receive a test transport/service. The current structural seed only names concrete files.

**Why it matters:** Independent stories can introduce constructor injection, global singleton replacement, static overrides, or direct `HttpOverrides`. All can claim public-seam coverage but create incompatible and leaking test infrastructure.

**Required disposition:** Add an AD selecting constructor injection: `SystemStaffApiService` accepts an `ApiClient` (with production default), and affected screens accept an optional service/factory for widget tests without changing production callers. Forbid global mutable test overrides.

### High — E2E environment safety is deferred rather than governed

**Evidence:** PRD FR-14 and NFR-6 prohibit mutation of production/external systems. The spine only defers Backend seeding and says the E2E consumes an authorized isolated target; it does not define an enforceable runtime guard or secret-handling rule.

**Why it matters:** A future E2E can obey all current ADs yet point `API_BASE_URL` at the default remote backend and execute destructive warranty/return/device mutations.

**Required disposition:** Add an AD that makes the test fail closed unless explicit fixture defines are present and the target host is locally/staging allowlisted. Tokens remain in ignored local config, never logs/artifacts. Mutation tests must use unique seeded identifiers and record cleanup/fixture reset ownership.

### Medium — Bulk import parsing and validation ownership is ambiguous

**Evidence:** FR-10 spans parsing, normalization, validation, editable preview, and transport. The capability map assigns the entire area to “devices screen + staff service,” without deciding which layer owns pure parsing/validation.

**Why it matters:** CSV rules may be embedded in widget state in one story and duplicated in service/request code in another, producing inconsistent validation between preview and submitted payload.

**Required disposition:** Add a convention or AD: pure parser/normalizer/validator lives in a reusable, side-effect-free Mobile helper/model; UI owns editing and presentation; service owns only final contract serialization. The same validated rows feed preview and submission tests.

### Medium — Accessibility requirement has no governing rule

**Evidence:** PRD NFR-4 requires labels, disabled/loading states, and scrolling. The spine mentions mutation controls but does not bind semantics, focus/keyboard behavior, or viewport verification.

**Why it matters:** Stories can satisfy business AC while independently producing inaccessible dialogs and controls.

**Required disposition:** Add a consistency convention binding all new controls to semantic labels/tooltips, visible loading/disabled states, scroll-safe dialogs, and widget verification at the repository's supported narrow viewport.

### Low — Capability map is broad rather than FR-traceable

**Evidence:** The frontmatter binds all FRs, but the map groups several capabilities and does not explicitly show FR-10, FR-11, FR-12, FR-13, or FR-15 ownership.

**Required disposition:** Add FR IDs to each capability-map row or separate verification/release and CSV/template rows, improving story readiness and review traceability.

## Checklist Disposition

| Rubric area | Result | Notes |
| --- | --- | --- |
| Real divergence points fixed | CONCERNS | Socket, test injection, E2E safety, and CSV validation ownership remain open. |
| AD rules enforceable | PASS | Existing ADs have clear Binds/Prevents/Rule structures and actionable rules. |
| Deferred safe for lower-level work | CONCERNS | E2E environment safety cannot remain merely deferred. |
| Named technology verified/current | PASS | Versions are pinned to repository metadata and dependency constraints. |
| Brownfield conventions ratified | PASS | Layering and endpoint ownership match current Mobile structure. |
| Driving PRD coverage | CONCERNS | Core FR coverage is strong; FR-1 realtime, FR-10 validation ownership, FR-14 environment safety, NFR-4 accessibility need stronger binding. |
| Parent invariants | N/A | No parent spine is declared. |
| Operational/environmental envelope | CONCERNS | External dependency is identified but mutation-target guard and secret policy are not fixed. |

## Recommended Gate Outcome

Apply the five high/medium fixes before using the spine to generate implementation stories. No user/product decision is required: each fix ratifies the PRD and existing repository safety constraints rather than changing scope.
