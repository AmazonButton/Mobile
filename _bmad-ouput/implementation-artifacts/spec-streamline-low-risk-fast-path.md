---
title: 'Streamline the low-risk fast path'
type: 'chore'
created: '2026-11-27'
status: 'done'
route: 'oneshot'
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
---

<frozen-after-approval reason="human-owned intent - do not modify unless human renegotiates">

## Intent

**Problem:** Small, low-risk changes currently invoke the full BMAD Build, multi-layer review, task-record, and retrospective sequence, consuming disproportionate time and tokens.

**Approach:** Add an explicit lightweight route with objective eligibility and escalation criteria. Eligible work should use direct inspection, a minimal edit, proportionate verification, and a concise handoff; meaningful behavior, bug, business, security, dependency, or cross-layer changes must continue through the existing BMAD routes.

</frozen-after-approval>

## Implementation Notes

- Added a pre-workflow lightweight gate to `AGENTS.md` so eligible changes avoid loading BMAD and auxiliary skills entirely.
- Kept the gate intentionally narrow and objective: at most three existing files, mechanical scope, no runtime/data/contract/high-risk domains, no unexplained regression, and one focused verification path.
- Updated `docs/harness/workflow.md` with the exact four-step lightweight execution route and immediate escalation conditions; the existing short route is now named Build-short to distinguish it.
- Added a positive lightweight example and a regression counterexample to `docs/harness/routing-examples.md`.
- Review fixes count all added/deleted files in the footprint, exclude harness policy and accessibility/semantic-color changes, remove stale UI-001 policy from `AGENTS.md`, clarify pre-Build task initialization, and disambiguate BMAD planning Fast path from the harness lightweight route.

## Verification

- `git diff --check -- AGENTS.md docs/harness/workflow.md docs/harness/routing-examples.md`: PASS; no whitespace error in tracked diff.
- Internal Markdown link check across the three routing documents: PASS; no missing relative target.
- Targeted terminology search for `lightweight`, `Build ngắn`, `bmad-build`, `retro`, full-test, and APK rules: PASS; lightweight exclusions and escalation rules are present and the regression example remains outside lightweight.

## Review Triage Log

- Initial broad review: `false` for this task -- its 14 findings cited unrelated mobile and diagram files because the dirty worktree was reviewed instead of the task-scoped diff; none described the harness change.
- `medium` -- The file ceiling counted only existing files. Fixed by counting the total footprint, including additions and deletions.
- `medium` -- New Build-short work had no authorized pre-Build task owner. Fixed by retaining routing evidence in session context until Build creates or reuses the single BMAD task.
- `medium` -- Diagnosis-first work had the same pre-Build ownership gap. Fixed by applying the same initialization rule to diagnosis evidence.
- `low` -- The repository entry point contained a stale UI-001-specific draft rule. Removed the task-specific policy from `AGENTS.md`.
- `high` -- Harness policy files could appear to be documentation and pass lightweight. Fixed by explicitly excluding harness/workflow policy changes.
- `defer` -- Routing examples are narrative rather than executable conformance tests. A repeatable routing test is useful but is a separate implementation beyond this documentation-scoped change.
- `low` -- Verification evidence was missing from the task record. Added exact targeted checks and results.
- `false` -- The one-shot task intentionally starts with a minimal spec, but completion evidence was missing at review time; verification and disposition are now recorded without changing the frozen intent.
- `medium` -- BMAD planning “Fast path” overlapped with harness `lightweight`. Clarified the BMAD-specific name and stated that the routes are distinct.
- `medium` -- A color-value example could bypass accessibility review. Restricted lightweight presentation changes to nonsemantic established tokens and explicitly excluded accessibility and semantic color/state cues.

## Retrospective

- The first built-in reviewer scanned approximately 28 MB of unrelated dirty-worktree content instead of the roughly 27 KB task diff, producing 14 irrelevant findings. Added a task-scoped review-input rule to `AGENTS.md` and `workflow.md`; future BMAD reviews must include only task-owned diffs/untracked files.
