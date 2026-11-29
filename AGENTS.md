# SmartOrder Mobile agent harness

## Default routing

The user wants ordinary natural-language requests to trigger this harness automatically, without naming skills. Follow the user's current scope and higher-priority instructions. Answer questions and read-only audits without starting implementation.

Apply the lightweight gate before loading any workflow or skill. Use the lightweight route only when every condition is true: the change is explicit and mechanical; its total footprint is at most three files including additions and deletions; it adds no runtime branch, state/data flow, public contract, dependency, generated/lock file, migration, release setting, or harness/workflow policy; it does not affect auth, security, payment, ordering/eligibility, persistence, device provisioning, responsive interaction, accessibility, or semantic color/state cues; it is not an unexplained bug/regression; and one narrow check can validate it. Typical examples are typo/copy/comment/docs fixes, formatting, ignore/config hygiene, or a nonsemantic presentation constant that already uses the established design token and has no interaction/layout consequence.

For an eligible lightweight change: inspect the exact files and working tree, state the lightweight route briefly in Vietnamese, make the minimal edit, run the narrowest relevant check, and hand off concisely. Do not create or update a BMAD task, render Build, load diagnosis/TDD/retro skills, spawn reviewers, run a full test suite, or build an APK unless the user explicitly asks. Escalate to the normal harness immediately if investigation reveals uncertainty, behavior change, wider coupling, or more than the allowed footprint. An explicit BMAD request always uses BMAD.

For every other implementation request, first read [docs/harness/workflow.md](docs/harness/workflow.md). This is the single routing entry point: choose the Build-short, diagnosis, or epic/story planning route before invoking Build. Continue ready stories within the authorized scope without waiting for another user prompt. The following rules apply inside the selected route:

1. Inspect the working tree and relevant source, tests, and BMAD artifacts. Preserve unrelated existing edits. State the selected workflow briefly in Vietnamese.
2. Load `.agents/skills/bmad-build/SKILL.md` and use its renderer entry point. BMAD Build owns clarification, planning, implementation, verification, built-in review, and handoff. Follow the rendered workflow; report renderer failures rather than bypassing it. Use one implementation workflow per task.
3. For reported bugs or regressions, load `.agents/skills/diagnosing-bugs/SKILL.md` during investigation, before patching. Establish a reproducible failing observation and isolate its cause. Feed the findings into the same BMAD task.
4. During implementation, load `.agents/skills/tdd/SKILL.md` when changing behavior that needs regression coverage. Use one failing behavioral test, a minimal fix, then relevant checks. Existing public provider/service interfaces and widget interactions are the default authorized test seams; record the choice in the BMAD task. Ask only when the choice changes product scope or leaves a material ambiguity. Skip new tests for low-impact mechanical edits.
5. Use BMAD Build's built-in review as the single review stage. Review only the task-scoped diff and task-owned untracked files; when the working tree already contains unrelated edits, never pass the whole worktree to a reviewer. Add another review of the same diff only when the user requests it. Integrate any needed refactoring and rechecks into that stage.
6. After a substantive harness trial, read `.agents/skills/retro/SKILL.md` and propose evidence-based environment/harness improvements only. The user's standing request explicitly authorizes this end-of-run use despite retro's explicit-invocation default. Do not run another diff review or automatically change harness policy. Record suggestions in the same BMAD task.

The user authorizes routine workflow progression and skill selection; do not require them to type skill commands or repeatedly approve already-scoped work. Ask for missing decisions that materially affect behavior, irreversible actions, or permissions required by the environment. Report a missing skill/dependency honestly; do not claim it ran. Use local skill paths when catalog truncation hides a skill.

Respect planning-only requests. Do not commit or push without an explicit user request, including when a BMAD completion step suggests a local commit.

## One task record

BMAD is the task-record owner. Resolve `_bmad/config.toml` and its override layers using `_bmad/scripts/resolve_config.py`. The current implementation-artifact path is `_bmad-ouput/implementation-artifacts/` (the spelling is intentional here because it matches installed configuration).

Reuse the matching BMAD spec/story and write diagnosis, commands, results, review disposition, and retrospective suggestions there. Synchronize an existing `sprint-status.yaml` using BMAD's own rules. Use this local BMAD record rather than a parallel issue tracker. Standalone specs use their own status frontmatter; do not invent epic/sprint keys for them.

Installation, version evidence, invocation and migration inventory: [docs/harness/setup.md](docs/harness/setup.md).

## Repository map and verification

This checkout is Flutter Mobile with Android and Windows runners; web and backend source are not established here.

| Path | Role |
| --- | --- |
| `lib/main.dart` | App entry point, Provider registration, Firebase/API initialization |
| `lib/screens/`, `lib/widgets/` | Screens, shared UI, sheets and interaction flows |
| `lib/providers/` | Shared application state |
| `lib/services/`, `lib/models/` | API/integration boundaries and typed data |
| `test/` | Unit/widget tests, including HTTP mocks |
| `audit_tests/`, `integration_test/` | Separate requirement checks and device integration tests |
| `android/`, `windows/` | Platform runners and build configuration |
| `_bmad/`, `.agents/skills/` | BMAD configuration and installed workflow/skill instructions |

Before planning checks or declaring work complete, read [docs/harness/verification.md](docs/harness/verification.md). It defines commands, prerequisites, UI/logic/business-flow evidence, and how to record results in the BMAD task. Apply all relevant categories when a change spans them.

Use `BACKEND_REQUIREMENTS.md`, `F13_SETUP.md`, and the UI reports as dated context; distinguish proposed contracts from implemented APIs. Final handoff states what changed, what was checked, remaining limitations, and the BMAD task path when one exists.
