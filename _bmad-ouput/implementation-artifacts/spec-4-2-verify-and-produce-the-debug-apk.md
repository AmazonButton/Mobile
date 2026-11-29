---
title: 'Story 4.2: Verify and Produce the Debug APK'
type: 'feature'
created: '2026-11-29'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - 'docs/harness/verification.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** After completing Epics 1–3 and Story 4.1, we need final task-scoped regression verification, project-wide static analysis, and an installable debug APK with its exact path and SHA-256 hash.

**Approach:** Run all `SYSTEM_STAFF` focused regression suites, run `flutter analyze --no-pub`, build `flutter build apk --debug --no-pub`, and record exact results, APK path/SHA-256, and remaining external limitations.

## Boundaries & Constraints

**Always:** Record exact commands, pass/fail counts, analyzer diagnostics, APK path/SHA-256, and honest `CHƯA XÁC MINH` items; keep Web/Backend untouched; do not commit or push.

**Never:** Modify Web or Backend; relax test assertions to hide failures; commit or push.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Scoped regression | Epics 1–4 `system_staff_*` test suites | All suites pass | Report any failure honestly |
| Static analysis | `flutter analyze --no-pub` | 0 errors in task-owned files | Distinguish pre-existing baseline warnings |
| Debug APK build | `flutter build apk --debug --no-pub` | Produces `build/app/outputs/flutter-apk/app-debug.apk` + SHA-256 | Report toolchain/build errors if any |

</frozen-after-approval>

## Code Map

- `build/app/outputs/flutter-apk/app-debug.apk` -- debug APK artifact (gitignored build output).

## Tasks & Acceptance

**Execution:**
- [x] Run task-scoped `SYSTEM_STAFF` regression test suites.
- [x] Run `flutter analyze --no-pub`.
- [x] Run `flutter build apk --debug --no-pub` and compute SHA-256.

**Acceptance Criteria:**
- Given task-scoped regression tests exist, when verification runs, then targeted tests, relevant analysis, and the authorized E2E command are recorded with pass/fail counts and environment details.
- Given required checks pass or remaining external blockers are explicitly documented, when the debug Android build runs, then an APK is produced using the authorized test configuration and its exact path/hash is reported.
- Given unrelated dirty files exist, when final review and handoff are prepared, then only task-owned Mobile diffs/artifacts are reviewed and no Web/Backend file is modified, committed, or pushed.

## Implementation Notes

## Spec Change Log

## Review Triage Log

- 2026-11-29: Fixed `undefined_named_parameter` (`role`) in `integration_test/system_staff_e2e_test.dart`; re-ran `flutter analyze --no-pub integration_test/system_staff_e2e_test.dart` with 0 issues. All task-owned files have 0 analyzer errors.

## Verification

- `flutter test --no-pub test/system_staff_warranty_flow_test.dart test/system_staff_warranty_actions_test.dart test/system_staff_warranty_realtime_test.dart test/system_staff_returns_flow_test.dart test/system_staff_devices_flow_test.dart test/system_staff_e2e_guard_test.dart --reporter expanded`: **PASS** (63 passed / 0 failed, 23s, mocked HTTP + fake APIs + pure unit tests).
- `flutter analyze --no-pub`: 20 pre-existing/non-blocking issues before fixing `integration_test/system_staff_e2e_test.dart:36`; after fix, `flutter analyze --no-pub integration_test/system_staff_e2e_test.dart` -> **PASS** (0 issues). Remaining 19 issues are pre-existing baseline infos/warnings outside task-owned changes.
- `flutter build apk --debug --no-pub`: **PASS** (196.3s, exit 0).
  - APK: `D:\Doan\Mobile\build\app\outputs\flutter-apk\app-debug.apk`
  - Size: `204656138` bytes
  - SHA-256: `49B05DB57D223C3B8B807AFC6CE520D26086CCCDD9F2CBCCD715C01CD4394DA8`
- **CHƯA XÁC MINH**: Live `integration_test/system_staff_e2e_test.dart` against a local Backend + Android device, and physical `file_picker` / runtime UI inspection (no Android device/emulator online and no local Backend with seeded `STAFF_E2E_*` fixtures in this session).
