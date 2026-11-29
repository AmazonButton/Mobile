---
title: 'Simplify and redesign the SmartOrder diagram set'
type: 'chore'
created: '2026-11-25'
status: 'in-progress'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** `ERD_Level_3_Editable_seq_fixed.drawio` remains difficult to read: sequence messages embed SQL and payload detail, Context has 76 flows, Use Case pages mix actor goals with implementation mechanics, and several Activity/State notes are paragraph-sized.

**Approach:** Preserve the source files and create `ERD_Level_3_Editable_readable.drawio`. Redesign Context first as the terminology baseline, rebuild the Core and actor-specific Use Case pages around concise goals, then shorten Sequence and other explanatory labels while retaining business-significant guards, results, state rules, UI requirements, and schema detail.

## Boundaries & Constraints

**Always:** Keep all 86 pages and page IDs; preserve the semantic coverage of each flow; use concise verb–object use cases, noun-oriented Context flows, and semantic operation/result Sequence messages; retain literal routes, identifiers, enums, algorithms, and SQL only when their exact form is necessary to explain the interaction; preserve valid UML lifelines, arrows, fragments, state transitions, actors, and system boundaries. Use the corrected `seq_fixed` file as the input so its approved SEQ fixes survive.

**Never:** Modify Flutter/application files, overwrite either existing Draw.io file, commit or stage Git changes, upload externally, shorten ERD table/column definitions, rewrite represented FE screen copy as though it were explanatory prose, or invent missing business behavior.

**Language decision:** Use concise English for technical and business labels. Existing Vietnamese page titles may remain as navigation aids, but individual labels must not become bilingual.

**Remaining-diagram decision:** Apply the safe semantic boundary: shorten explanatory prose on Activity, State, Architecture, and supporting notes, while preserving FE screen copy and ERD schemas.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Dense Sequence message | SQL transaction or payload enumeration | Concise business operation plus significant guard/result | Preserve exact detail if shortening would make branches ambiguous |
| Overloaded Context | Ten external entities and 76 flows | One central system, same external entities, approximately one inbound and one outbound flow per entity | Retain an extra flow only when directions represent distinct business exchanges |
| Use Case implementation detail | Endpoint, algorithm, status code, enum, or internal constraint in an oval | Concise actor goal; move essential constraints to a short note or supporting actor | Remove a relationship when `include`/`extend` semantics are unsupported |
| Schema or UI content | ERD attributes or FE screen copy | Preserve content | Shorten only separate explanatory notes, never modeled data or UI requirements |

</frozen-after-approval>

## Code Map

- `ERD_Level_3_Editable_seq_fixed.drawio` — immutable input; 86 pages, including 24 SEQ, six UC, one CTX, 20 Activity-family, 17 State-family, 12 FE, and three ERD pages; SHA-256 `F219D62AF46607287A430428EB241B744BE6683E98BBF67F16BC7227AAB4FCE6`.
- `ERD_Level_3_Editable_readable.drawio` — new editable Draw.io deliverable; must remain valid UTF-8 diagrams.net XML.
- `_bmad-ouput/implementation-artifacts/spec-simplify-and-redesign-diagrams.md` — sole task record for decisions, transformation evidence, review, and limitations.

## Tasks & Acceptance

**Execution:**
- [ ] `ERD_Level_3_Editable_readable.drawio` — copy the approved SEQ-fixed baseline, simplify Context to high-level external exchanges, and redraw all six Use Case pages with concise actor goals and valid relationships.
- [ ] `ERD_Level_3_Editable_readable.drawio` — replace dense SQL/payload prose on all 24 SEQ pages with semantic messages while preserving ordering, guards, results, and prior corrections.
- [ ] `ERD_Level_3_Editable_readable.drawio` — shorten explanatory prose on other in-scope pages without changing modeled ERD fields or required FE copy.
- [ ] `_bmad-ouput/implementation-artifacts/spec-simplify-and-redesign-diagrams.md` — record counts, page-qualified changes, integrated review, and visual-verification limitations.

**Acceptance Criteria:**
- Given the finished artifact, when parsed, then it has 86 unchanged page IDs, unique cell IDs, valid edge terminals, and no missing source pages.
- Given CTX, when inspected, then it shows one central system, the existing external entities, directional high-level data flows, and no internal backend process detail.
- Given every UC page, when inspected, then actors remain outside a named boundary, ovals express actor goals, and each `include` or `extend` has defensible UML semantics.
- Given every SEQ page, when inspected, then chronological behavior and business-significant guards/results remain understandable without full SQL statements or payload-field inventories.
- Given ERD and FE pages, when compared with the baseline, then modeled schema attributes and represented screen copy are unchanged unless explicitly approved otherwise.

## Implementation Notes

## Spec Change Log

## Review Triage Log

## Design Notes

Use Context terminology as the vocabulary source for Use Case actors and Sequence participants. Prefer labels readable at normal zoom: use-case names around 35–40 characters, Context flows as short noun phrases, and Sequence messages as `operation(key inputs)` or `HTTP method + route`, with results on reply arrows.

## Verification

**Commands:**
- UTF-8 XML parse and structural invariant audit — expected: 86 pages, unchanged page IDs, unique cell IDs, valid edge references.
- Page-family density audit — expected: no paragraph-sized SEQ SQL labels; substantial reduction in labels over 120 characters on behavioral diagrams; excluded ERD/FE content remains stable.
- SHA-256 comparison — expected: both existing inputs remain unchanged and the output has a distinct hash.

**Manual checks:**
- Open representative CTX, UC, SEQ, Activity, and State pages in diagrams.net at normal zoom; confirm readable wrapping, no overlaps, intact arrows, and consistent terminology.
