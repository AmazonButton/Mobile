---
title: 'Fix saved staff session routing'
type: 'bugfix'
created: '2026-11-27'
status: 'done'
route: 'oneshot'
review_loop_iteration: 0
context:
  - '{project-root}/docs/harness/verification.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Splash trusts any cached access token and opens the dashboard before the session is verified. When profile restoration then fails, the default `CUSTOMER` role remains visible, so a staff user appears to be logged in as a customer and the new login flow is skipped.

**Approach:** Verify a saved session against the authenticated profile endpoint before dashboard navigation, hydrate `UserProvider` with the verified role, and clear rejected sessions so the app returns to the welcome/login flow.

</frozen-after-approval>

## Implementation Notes

- Diagnosis route used `diagnosing-bugs`; the public widget seam is `SplashScreen` navigation and the rendered role workspace, with HTTP mocked only at the backend boundary.
- Red evidence: `flutter test --no-pub test/splash_screen_test.dart --plain-name "Rejects an expired saved session instead of opening customer UI" --reporter expanded` failed because `WelcomeScreen` was absent and `DashboardScreen` opened for a rejected saved session.
- Control evidence: a saved session whose `/auth/me` response contains `role: SYSTEM_STAFF` renders the staff workspace in the current test harness.
- Preserve unrelated working-tree edits. Task-owned files are limited to this spec, `lib/screens/splash_screen.dart`, and `test/splash_screen_test.dart` unless implementation reveals a necessary adjacent change.
- Implementation: `SplashScreen` now treats a cached token as a candidate session, verifies it through `/auth/me`, hydrates `UserProvider` before dashboard navigation, clears only rejected 401/403 sessions, and avoids the dashboard for transient verification failures.
- Green evidence: `flutter test --no-pub test/splash_screen_test.dart --reporter expanded` passed 4/4 tests, covering no token, valid customer session, rejected saved session, and restored `SYSTEM_STAFF` workspace.
- Regression evidence: `flutter test --no-pub test/login_screen_test.dart test/role_separation_and_motion_test.dart --reporter expanded` passed 12/12 tests; `flutter analyze --no-pub lib/screens/splash_screen.dart test/splash_screen_test.dart` reported no issues.
- Review patch: saved sessions now retry `/auth/me` once after a successful refresh-token exchange, reject incomplete profiles without opening the customer shell, and require the root `UserProvider` before authenticated navigation.
- Final verification: `flutter test --no-pub test/splash_screen_test.dart test/login_screen_test.dart test/role_separation_and_motion_test.dart --reporter expanded` passed 19/19 tests; the targeted analyzer passed with no issues.
- No commit or push was created because repository policy requires an explicit user request.
- 2026-11-27 APK handoff: `flutter build apk --debug --no-pub` completed successfully in 145.1 seconds. Artifact: `build/app/outputs/flutter-apk/app-debug.apk` (176,538,783 bytes; SHA-256 `A9F1FFF7F4FF60B5F68AE0C4FAD5BD192748E171F23FD4C49218C72691C44989`). The build emitted forward-compatibility warnings for Gradle 8.14.0, Android Gradle Plugin 8.11.1, Kotlin 2.2.20, and Android SDK XML tooling; none blocked this debug build.

## Review Triage Log

- `medium` — `/auth/me` bypassed the generic 401 refresh interceptor; patched with one explicit refresh-and-retry cycle and a staff restoration regression test.
- `medium` — incomplete successful profile payloads could still open the default customer workspace; patched by requiring non-empty account ID and role fields before authentication succeeds.
- `low` — authenticated hydration used an optional provider lookup even though `main.dart` always registers `UserProvider`; patched by requiring the provider and updating authenticated tests to use the production invariant.
- `medium` — rejected-session coverage did not prove tokens were cleared; patched with in-memory and `SharedPreferences` assertions.
- `low` — the explicit 403 rejection branch lacked coverage; patched with a forbidden-session regression test.

## Retrospective Suggestions

- **Automated checks:** add a repository CI workflow that runs the targeted auth/session widget tests and targeted analyzer. No `.github/workflows` guardrail is present, and the cached-token regression was only exposed after a new red-capable test.
- **Information access:** keep a sanitized, versioned auth contract fixture for `/auth/login`, `/auth/me`, refresh behavior, and the canonical role enum (including `SYSTEM_STAFF`), then link it from the harness repository map. The current checkout has no authoritative payload contract, while probing the live demo account was appropriately blocked without explicit credential authorization.
