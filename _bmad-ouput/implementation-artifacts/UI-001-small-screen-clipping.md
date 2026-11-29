---
title: 'UI-001 - Restore the device detail screen on small viewports'
type: 'bugfix'
created: '2026-11-26'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'af2945b64def0ec6bdd2edf4b263c42348c8fcd5'
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/harness/verification.md'
---

<frozen-after-approval reason="human-owned intent - do not modify unless human renegotiates">

## Intent

**Problem:** On the customer device-detail overview, tapping the edit/view control can produce an almost blank screen with only the "Total / One-tap order" bar centered vertically. The detail body still exists but the bottom bar consumes the available scaffold height and squeezes the app bar and body out of view.

**Approach:** Restore the existing detail-screen presentation by making the sticky order bar size itself to its content at the bottom and making the same screen's fixed horizontal groups adapt at small widths and larger text scales. Preserve the current visual language and all existing interactions.

## Boundaries & Constraints

**Always:** Keep the customer overview content visible and scrollable above a bottom-anchored order bar; keep the current labels, colors, information hierarchy, and tap behavior; cover the regression through the public widget/layout interaction seam; preserve unrelated working-tree changes.

**Never:** Change provider or service public APIs, order-sheet behavior, device/store/Wi-Fi/product flows, `addressId` or 5 km business checks, backend contracts, authentication, or other screens. Do not commit, push, deploy, or resolve unrelated changes.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Reported viewport | Customer overview at 390x844 logical px, portrait, text scale 1.0 | App bar and detail content are visible; the order bar is at the bottom; content scrolls; no layout exception occurs | No hidden/fallback UI; preserve order action |
| Small/large-text viewport | Customer overview at 320x640 logical px, portrait, text scale 1.6 | Summary, shortcuts, product heading, and trust heading adapt without horizontal overflow; controls remain reachable | Text may wrap or reflow without clipping actions |
| Wider viewport | Customer overview at a supported wider portrait/landscape size | Existing centered max-width layout and interactions remain intact | No behavior change |

</frozen-after-approval>

## Code Map

- `lib/screens/device_detail_screen.dart` -- `DeviceDetailScreen.build`; line 372 `Center` in `Scaffold.bottomNavigationBar` expands vertically and is the primary regression. Fixed `Row` groups near the total/freeship summary, delivery strip, quick shortcuts, product heading, and trust heading are the responsive overflow points. Keep navigation and callbacks unchanged.
- `test/device_settings_flow_test.dart` -- reusable `open()` fixture already supplies `DeviceProvider`, device id `12`, customer data, and configurable viewport/text scale. Use it for the focused behavioral regression.
- `test/responsive_foundation_test.dart` -- existing viewport matrix currently mounts `DeviceDetailScreen` without its required `DeviceProvider`; repair only if it is included in verification.
- Commit `85bb0dd5` -- introduced the sticky order bar and unbounded `Center`; historical evidence only, not a rollback target.

## Tasks & Acceptance

**Execution:**
- [x] `test/device_settings_flow_test.dart` -- add a failing regression proving detail content remains above a bottom-anchored order bar and that the reported viewport has no layout exception.
- [x] `lib/screens/device_detail_screen.dart` -- shrink-wrap the sticky bottom bar and make affected horizontal groups responsive while retaining the current styling and callbacks.
- [x] `test/responsive_foundation_test.dart` -- add the required provider to the device-detail fixture if needed for the relevant responsive matrix.
- [x] Run focused widget tests, the relevant responsive matrix, analysis/build checks proportional to the UI change, then perform the single BMAD built-in review.

**Acceptance Criteria:**
- Given the customer device overview at 390x844 and text scale 1.0, when the screen settles, then the app bar and normal detail content are visible above the order bar, the order bar is anchored to the bottom, and Flutter reports no layout exception.
- Given the customer device overview at 320x640 and text scale 1.6, when the user scrolls through the overview, then the identified horizontal groups wrap or reflow without overflow and their actions remain reachable.
- Given a wider supported viewport, when the same overview is opened and its existing actions are used, then the centered presentation and navigation/order callbacks behave as before.

## Implementation Notes

- 2026-11-26 diagnosis: the screen is not hidden. `Scaffold.body` is always built. `Center` inside `bottomNavigationBar` has no `heightFactor`, takes the full allowed height, and squeezes the scaffold body. Focused pre-fix tests also exposed fixed-row overflows at the total/freeship summary, service shortcuts, product heading, and Zero-Touch heading.
- TDD seam: public widget/layout behavior of `DeviceDetailScreen` through the existing provider-backed test fixture. This avoids new production APIs and checks the user-visible regression directly.
- Pre-fix observation: the focused 390x844 overview test fails with render overflows; the responsive foundation test additionally fails before useful assertions because its fixture lacks `DeviceProvider`.
- Implementation: the bottom bar now shrink-wraps via `Center(heightFactor: 1)` and measures its scaled summary/button content before selecting horizontal or vertical layout. Delivery badges, shortcuts, product metadata, the product heading badge, trust heading, and app-bar status now adapt without changing callbacks.
- Tests: the focused regression checks viewport-edge anchoring, reachability of the last overview action, and the real order-sheet callback. The small/large-text flow directly exercises the reflowed `Cài Wi-Fi` shortcut. The responsive fixture now supplies `DeviceProvider` and uses the current labels.
- Built-in review: 13 findings were individually triaged. Five were rejected/refuted or limited to task-record completion; eight responsive styling/geometry/interaction/formatting findings were patched and rechecked. Nothing was deferred.

## Spec Change Log

## Review Triage Log

- `false` -- The request to restore draft status is disproved: reproduction evidence is now recorded, the user explicitly asked for the fix, and the AGENTS.md draft condition only applied until those details were supplied.
- `low` -- Execution checkboxes and final command/retro results were not yet recorded at review time. This is a real task-record completeness gap with no runtime impact; its only fix is the normal spec handoff update, so it is rejected as a code-review patch.
- `medium` -- The 390x844 regression's `700 < bottom <= 844` range does not prove bottom anchoring closely enough; strengthen it against the viewport/SafeArea geometry.
- `low` -- The focused regression does not prove the last overview control can be brought above the sticky bar. The scroll view currently reserves scaffold space, but a direct reachability assertion is a small useful guard.
- `false` -- The small/large-text layout coverage is not absent: `pumpAndSettle` lays out every child of the `SingleChildScrollView`, and `takeException()` catches overflow in the summary, shortcut, product, and trust groups even when they start offscreen. Interaction coverage for a reflowed shortcut is tracked separately.
- `false` -- The wider centered max-width structure and callbacks cited by this finding were not changed; the responsive matrix covers wide portrait and landscape layouts. The order-button callback still receives a separate direct interaction guard below.
- `medium` -- The shortcut breakpoint uses inner width `< 400`, which changes normal 390/430 portrait screens to two columns. This conflicts with preserving the current presentation; base the fallback on genuinely constrained width and text scale.
- `low` -- A wrapped product badge starts at the left on its second run. Preserve its trailing placement with an expanded/wrapping title plus trailing badge.
- `medium` -- Text scale alone forces a vertical order bar even when the constrained wide layout has enough room. Combine available width and scaling rather than switching every wide high-scale viewport.
- `low` -- Changed widget/test blocks have inconsistent indentation. Clean only the touched regions so reviewability improves without whole-file formatter churn.
- `low` -- Reducing the order button's horizontal padding from 24 to 16 changes wide-layout styling. Preserve 24 on the normal horizontal layout and use compact padding only where reflow requires it.
- `medium` -- The visible bottom order button is not interaction-tested through `DeviceDetailScreen`; tap it and assert the order confirmation sheet opens.
- `medium` -- The reflowed `Cài Wi-Fi` quick shortcut is not interaction-tested at the small large-text viewport; tap that exact shortcut and assert the connection page opens.

## Verification

**Commands:**
- `D:\flutter\bin\flutter.bat test --no-pub test/device_settings_flow_test.dart --reporter expanded` -- expected: focused device-detail behavior passes with no render overflow.
- `D:\flutter\bin\flutter.bat test --no-pub test/responsive_foundation_test.dart --reporter expanded` -- expected: relevant viewport matrix passes or unrelated baseline failures are recorded precisely.
- `D:\flutter\bin\flutter.bat analyze --no-pub` -- expected: no new analyzer issue in changed files; repository baseline differences recorded.
- `D:\flutter\bin\flutter.bat build apk --debug --no-pub` -- expected: debug Android artifact builds, subject to documented environment prerequisites.

**Results (2026-11-26):**
- Red observation: the new focused test exited 1 before the fix with four relevant `RenderFlex` overflows (shortcut row 104 px, product heading 83 px, trust heading 69 px, total/freeship 81 px).
- `D:\flutter\bin\flutter.bat test --no-pub test/device_settings_flow_test.dart test/responsive_foundation_test.dart --concurrency=1 --reporter expanded`: PASS, 28/28 after review fixes.
- `D:\flutter\bin\flutter.bat analyze --no-pub lib/screens/device_detail_screen.dart test/device_settings_flow_test.dart test/responsive_foundation_test.dart`: exit 1 from six pre-existing `deprecated_member_use` infos for `withOpacity`; zero errors and zero warnings.
- `D:\flutter\bin\flutter.bat build apk --debug --no-pub`: PASS; produced `build/app/outputs/flutter-apk/app-debug.apk`. Toolchain emitted future-support warnings for Gradle 8.14.0, AGP 8.11.1, and Kotlin 2.2.20.
- `git diff --check` on the three changed code/test files: clean; Git reported LF-to-CRLF normalization warnings only.

## Harness Retrospective

- High: there is no repository CI workflow running Flutter analysis or the responsive widget suites. Add a CI guardrail for the two responsive tests first, then add analysis with an explicit policy for the existing deprecation-info baseline; this would catch provider-fixture drift and the blank-screen regression before merge.
- Medium: `device_detail_screen.dart` and its tests were not formatter-clean at baseline, so formatting a touched block repeatedly expanded the semantic diff. Schedule a separate one-time formatting-only cleanup, then enforce `dart format --output=none --set-exit-if-changed` on changed Dart files.
- No documentation change proposed for sandbox silence: `docs/harness/verification.md` already records that Flutter commands may need SDK/cache access outside the workspace and that terminated silent runs are not pass/fail evidence.
