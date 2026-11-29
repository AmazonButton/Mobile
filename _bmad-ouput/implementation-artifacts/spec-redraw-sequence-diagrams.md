---
title: 'Correct UML sequence diagrams in the draw.io artifact'
type: 'chore'
created: '2026-11-25'
status: 'done'
route: 'dispatch'
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The 24 `[SEQ 01]`–`[SEQ 24]` pages in `ERD_Level_3_Editable.drawio` contain nonstandard UML create/reply notation, ambiguous combined flows, mixed guard syntax, broken code identifiers, invalid HTTP reason phrases, and inconsistent Vietnamese/English wording.

**Approach:** Preserve the original artifact and produce a separate corrected `.drawio` file. Restrict edits to the 24 sequence pages, apply high-confidence wording and notation corrections, make page-specific structural corrections only where the intended flow is unambiguous, and validate the resulting XML and page invariants.

## Boundaries & Constraints

**Always:** Read and write the artifact as UTF-8 XML; preserve all 86 page IDs, all non-SEQ pages, existing cell IDs, and unrelated geometry. Keep literal API routes, code roles, class names, enum values, and provider names unchanged unless correcting a proven split token. Preserve `ERD_Level_3_Editable.drawio` as the untouched source and write the result to `ERD_Level_3_Editable_seq_fixed.drawio`.

**Never:** Modify Flutter/application files, commit or stage Git changes, upload to Google Drive, invent business conditions, globally rewrite Boolean operators, or retarget role-specific messages without evidence.

**Approved scope:** Conservative correction. Correct safe labels, the five pseudo-create messages, guards with unambiguous replacements, and the page-specific SEQ 12 outer `alt`; preserve composite roles, long multi-trigger diagrams, and the current overall layout.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Correctable token or label | Exact page-qualified known-bad value | Exact safe replacement with readable wrapping | Leave unchanged if the source value does not match exactly |
| Pseudo-create DB result | One of five `«create»` reply-style messages | Replace the stereotype with record/result wording while preserving the existing DB-centric flow | Do not invent a domain-object lifeline |
| Ambiguous guard or role split | Condition or participant ownership is not derivable | Preserve the content and report it for manual redesign | No blanket replacement |
| Non-SEQ page | Any of the other 62 pages | Byte-equivalent semantic content | Abort if page count or IDs change unexpectedly |

</frozen-after-approval>

## Code Map

- `ERD_Level_3_Editable.drawio` — immutable source artifact; currently 86 pages, 24 named `[SEQ 01]` through `[SEQ 24]`, SHA-256 `104496F4655D53C5E70DFDF1C29D2384A9F04D57266613AC36620934EF2D3CCC`.
- `ERD_Level_3_Editable_seq_fixed.drawio` — new corrected deliverable; must remain valid diagrams.net XML.
- `_bmad-ouput/implementation-artifacts/spec-redraw-sequence-diagrams.md` — sole BMAD task record for decisions, commands, verification, review, and limitations.

## Tasks & Acceptance

**Execution:**
- [x] `ERD_Level_3_Editable_seq_fixed.drawio` — create from the source and apply exact page-qualified label, guard, unit, title, HTTP-status, split-identifier, and pseudo-create corrections.
- [x] `ERD_Level_3_Editable_seq_fixed.drawio` — add the outer `alt` structure to SEQ 12 if conservative scope is selected; apply wider structural redesign only if explicitly selected.
- [x] `_bmad-ouput/implementation-artifacts/spec-redraw-sequence-diagrams.md` — record transformation counts, validation results, integrated review disposition, and remaining manual limitations.

**Acceptance Criteria:**
- Given the original draw.io file, when the transformation completes, then the original hash is unchanged and a separate corrected file exists.
- Given the corrected file, when parsed as UTF-8 XML, then it contains 86 pages, exactly 24 SEQ pages, unchanged page IDs, and no duplicate or missing cell IDs.
- Given any non-SEQ page, when compared with its source page, then its serialized diagram content is unchanged.
- Given the audited high-confidence defects, when inspecting the corrected SEQ pages, then split identifiers and units are corrected, invalid `201 OK` labels are resolved per endpoint behavior, and pseudo-create reply messages no longer claim to be UML create messages.

## Implementation Notes

- Route: short implementation workflow. The task is one bounded artifact correction; no Flutter/application files were changed.
- Configuration resolved with `python _bmad/scripts/resolve_config.py --project-root D:/Doan/Mobile`; implementation artifacts resolve to `_bmad-ouput/implementation-artifacts/`. An initial invocation without `--project-root` failed with argparse exit code 2, and a later `uv run` attempt could not initialize the user-level uv cache; the direct Python invocation succeeded.
- The source was read as UTF-8 only after its SHA-256 matched the frozen value. The output was generated separately; the source was not rewritten.
- Applied 98 exact, page-and-cell-ID-qualified value transformations across 22 SEQ pages, affecting 92 distinct existing cells because later review corrections intentionally revisited six cells changed in earlier passes. These include all five pseudo-create labels, all ten original `201 OK` labels, explicit branch guards, presentation-unit/currency/duration normalization, four title corrections, and method/class identifiers that had been split by `<br/>`.
- Integrated-review fixes corrected four approved conservative wording defects only: SEQ 01 `skip in test` to `skipped in tests`; SEQ 11 the split `HMAC-SHA256` token; SEQ 13 `1.5 MB` spacing; and SEQ 14 the grammatical `no matching payment_transaction found` result wording.
- Follow-up review applied 21 exact cell-value fixes: explicit ACQUIRED and webhook-failure guards; unambiguous `2,500 ms` and `5 km` units; compact duration-token normalization on the specified SEQ pages; and `201 Created (Checkout QR, 2.000 đ)` wording. Identifiers and unrelated labels were not changed.
- Added four new cells to SEQ 12: one outer `alt` frame, one dashed operand divider, and two guards taken verbatim from the existing cancel and payment-method routes. Existing cells and geometry were not moved; the existing PayOS cancellation `loop` remains nested in the second operand.
- No non-SEQ diagram block changed. All 86 original page IDs and every original cell ID remain present.

## Spec Change Log

- 2026-11-25 — Implementation completed against the approved conservative scope; status advanced from `in-progress` to `in-review` pending the unavailable diagrams.net visual inspection.
- 2026-11-25 — Integrated diff audit corrections applied to four exact cells; status remains `in-review`.
- 2026-11-25 — Follow-up review corrections applied to 21 exact cells; focused artifact audit passed and status remains `in-review`.

## Review Triage Log

| Reviewer finding | Verdict | Evidence and route |
|---|---|---|
| SEQ 04 reused-session response was changed to `201 Created` | maybe-false | The diagram's POST endpoint may deliberately retain HTTP 201 even when the service reuses a session; backend/controller source is unavailable. A real response trace or controller annotation would settle it. Rejected because the possible harm is only a low-severity documentation mismatch. |
| SEQ 09 `2.500 ms` is ambiguous in technical English | low | Verified in the diff and patched directly to `2,500 ms`; exact-value audit passed. |
| SEQ 09 `5.000 m` is ambiguous in technical English | low | Verified in the diff and patched directly to `5 km`; exact-value audit passed. |
| SEQ 01 retained compact `15m` | low | Verified and patched to `15 min`; compact-duration audit passed. |
| SEQ 02 retained `15m`, `+7d`, and `7d` | low | Verified and patched to `15 min`, `+7 days`, and `7 days`; compact-duration audit passed. |
| SEQ 03 retained compact `15m` labels | low | Verified and patched to `15 min`; compact-duration audit passed. |
| SEQ 11 retained `8x250ms` | low | Verified and patched to `8 × 250 ms`; compact-duration audit passed. |
| SEQ 13 retained `300s` | low | Verified and patched to `300 s`; compact-duration audit passed. |
| SEQ 15 retained `120m` | low | Verified and patched to `120 min`; compact-duration audit passed. |
| SEQ 22 retained `60s` | low | Verified and patched to `60 s`; compact-duration audit passed. |
| SEQ 21 `201 Checkout QR` was not a clear status/resource label | low | Verified and patched to `201 Created (Checkout QR, 2.000 đ)`; exact-value audit passed. |
| Verification did not assert broader duration-unit consistency | low | Verified at review time and patched by adding/running a targeted compact-duration audit; the recorded scan now passes. |
| SEQ 10 `[else]` could route IN_FLIGHT/MISMATCH into checkout | medium | Verified from the `ACQUIRED/CACHED/IN_FLIGHT/MISMATCH` result and two-operand fragment. Patched to `[state == 'ACQUIRED']`; exact-value audit passed. |
| SEQ 11 `[else]` could route an already-PAID successful webhook into FAILED handling | medium | Verified from the success guard and FAILED messages in the second operand. Patched to `[webhook failure code]`; exact-value audit passed. |
| SEQ 12 outer `alt` has no rendered diagrams.net/export verification | maybe-false | Structural XML and geometry checks pass, but overlap/clipping cannot be ruled out without rendering. Deferred as a medium-impact unverified risk; opening/exporting SEQ 12 in diagrams.net would settle it. |
| SEQ 08 and SEQ 16 retained `+10m`/`+7d` while checking the shared duration root cause | low | Verified during parent triage and patched to `+10 min`/`+7 days`; compact-duration audit passed. |

- Integrated review disposition: **PASS with one verification limitation**. Parsed source/output comparison found exactly 92 distinct existing cells changed after 98 ordered value transformations, and every existing-cell change was limited to its `value` attribute. Four SEQ 12 structural cells were added; no existing geometry changed. The reviewed output contains no remaining `«create»` or `201 OK` labels. The four earlier wording defects and all 21 follow-up review corrections were checked by exact cell value; compact duration tokens targeted by the follow-up are absent from the specified pages.
- Scope review: only the corrected draw.io deliverable and this BMAD record were added/updated. Existing unrelated working-tree changes were left untouched. No file was staged, committed, pushed, or uploaded.
- Remaining risk: diagrams.net was not installed as a CLI in the environment, so representative-page visual inspection could not be performed. XML geometry checks place the SEQ 12 frame below participants, around all messages, with its divider between message 16 and message 17; this does not replace opening the file in diagrams.net.

## Verification

**Commands:**
- PowerShell XML parse and invariant comparison — expected: valid XML, 86 total pages, 24 SEQ pages, unchanged non-SEQ page IDs/content, unique cell IDs.
- SHA-256 comparison — expected: source hash remains `104496F4655D53C5E70DFDF1C29D2384A9F04D57266613AC36620934EF2D3CCC`; output has a distinct hash.

**Run evidence (2026-11-25, repository root `D:\Doan\Mobile`):**

- Exact-value UTF-8 transformation and targeted review correction passes — **PASS**, exit 0. Result: 98 ordered label/value transformations affecting 92 distinct source cells, plus four SEQ 12 structural cells.
- Python `xml.etree.ElementTree` parse and invariant comparison — **PASS**, exit 0. Result: 86 total pages; 24 SEQ pages; page IDs unchanged; cell IDs unique within every page; every source cell ID retained; non-SEQ diagram blocks byte-identical.
- Parsed source/output review — **PASS**, exit 0. Result: 92 changed existing cells, all changes confined to the `value` attribute; four new SEQ 12 cells; zero existing geometry changes; zero remaining `«create»`; zero remaining `201 OK`. Focused assertions passed for the four earlier integrated-review cells and the 21 follow-up cells.
- Targeted compact-duration audit — **PASS**, exit 0. No standalone `15m`, `+7d`, `7d`, `+10m`, `8x250ms`, `300s`, `120m`, or `60s` presentation token remains on SEQ 01/02/03/08/11/13/15/16/22; identifiers ending in `d`, `m`, or `s` were excluded from the rule and preserved.
- SHA-256 — **PASS**, exit 0. Source remains `104496F4655D53C5E70DFDF1C29D2384A9F04D57266613AC36620934EF2D3CCC`; output is `F219D62AF46607287A430428EB241B744BE6683E98BBF67F16BC7227AAB4FCE6`.
- Matrix coverage: exact source/value matching aborts on absent or mismatched known values; pseudo-create and `201 OK` absence is asserted; changes are restricted to explicit SEQ cells; non-SEQ byte identity, page inventory, page IDs, original cell-ID retention, and output cell-ID uniqueness are asserted. Ambiguous role splits and composite/long multi-trigger flows were not transformed.

**Manual checks:**
- Open the corrected file in diagrams.net and inspect representative pages SEQ 01, 08, 12, 21, and 24 for readable labels, intact lifelines/arrows, and non-overlapping fragments.

Status: **NOT VERIFIED in this environment**. No diagrams.net CLI/application command was available. Required follow-up: open `ERD_Level_3_Editable_seq_fixed.drawio` in diagrams.net and inspect SEQ 01, 08, 12, 21, and 24 at normal zoom, with particular attention to long corrected identifiers and the new SEQ 12 outer `alt` frame/divider.

**Retrospective suggestion:** Add a repository-local draw.io validator/export helper that accepts a source/output pair, checks page and cell invariants, and exports selected pages to PNG or PDF through a pinned diagrams.net CLI. This run required an ad hoc exact-value transformer and could prove structure but not visual readability; a pinned exporter would turn the remaining manual limitation into repeatable evidence without changing harness policy.
