---
title: 'Enforce backend-authoritative 5 km delivery eligibility on mobile orders'
type: 'feature'
created: '2026-11-18'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: '41ba0e44b160f11a780eeb05c6e125b0cc44dd56'
context:
  - '{project-root}/docs/harness/verification.md'
  - '{project-root}/BACKEND_DELIVERY_5KM_GOONG_SPEC.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Mobile quick-order flows currently send only `deviceId`, so the backend cannot evaluate the selected delivery address and the app can attempt orders outside the allowed 5 km route distance.

**Approach:** Use the selected `AddressProvider` address as the mobile delivery identity, request the backend delivery quote for confirmation UI, and always send `deviceId + addressId` when creating an order. The backend remains the only authority for distance, eligibility, and free shipping.

## Boundaries & Constraints

**Always:** Require a saved selected address before any mobile quick reorder; treat quote failure or ineligibility as fail-closed; show the server-provided distance/free-delivery result; revalidate during `quick-reorder`; preserve existing stock checks, duplicate-tap protection, payment behavior, and backend error codes.

**Never:** Calculate eligibility from client-side straight-line distance, send coordinates/distance/shipping fee as trusted inputs, modify physical-button behavior, add a mobile Goong secret, deploy backend configuration, or include harness files in feature commits.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Eligible address | Selected saved address; quote `eligible=true` | Display route distance and “Miễn phí giao hàng”; enable confirmation; quick reorder includes both IDs | Backend create response remains final authority |
| Outside 5 km | Quote `eligible=false` | Display out-of-range state and keep order confirmation disabled | Preserve `ADDRESS_OUTSIDE_DELIVERY_AREA` semantics |
| Missing address | No selected saved address | Do not call quote or create order; guide customer to select/add an address | No order or local success state is created |
| Quote unavailable | Missing coordinates, route unavailable, timeout, or server error | Keep confirmation disabled and show actionable server message | Fail closed; retry is allowed by reopening/retrying the flow |
| Address changes | Customer chooses another saved address | Requote using the new `addressId` before confirmation | Stale quote cannot authorize a different address |

</frozen-after-approval>

## Code Map

- `lib/services/api_config.dart` -- add the `/orders/delivery-quote` endpoint constant beside quick reorder.
- `lib/services/orders_api_service.dart` -- public API seam for quote parsing and required `addressId` forwarding while retaining stock/concurrency safeguards.
- `lib/providers/order_provider.dart` -- central mobile order seam; require and forward `addressId` for history reorder and one-touch creation.
- `lib/providers/address_provider.dart` and `lib/models/address_model.dart` -- reuse existing selected/default address and persisted backend ID; do not add parallel address state.
- `lib/widgets/devices/device_order_sheet.dart` -- confirmation surface for quote loading, distance/free-delivery status, errors, and disabled submission.
- `lib/screens/home_screen.dart` -- home one-touch entry must require the selected address ID before creating an order.
- `lib/screens/orders_screen.dart` -- history reorder must require the selected address ID and preserve server errors.
- `lib/screens/devices_screen.dart` -- active post-redesign customer quick-order entry; preserve the current page/card UI while routing order creation through the existing delivery confirmation sheet.
- `test/delivery_eligibility_test.dart` -- focused service/provider/widget regression coverage through public seams.
- `test/stock_order_test.dart`, `test/quick_order_payment_test.dart`, `test/in_app_notification_test.dart` -- update existing public-interface fixtures for the required `addressId` contract.

## Tasks & Acceptance

**Execution:**
- [x] `lib/services/api_config.dart`, `lib/services/orders_api_service.dart` -- model and call delivery quote; require address ID in quick reorder requests.
- [x] `lib/providers/order_provider.dart` and all order entry points -- propagate selected address ID without weakening stock, concurrency, or response validation.
- [x] `lib/widgets/devices/device_order_sheet.dart` -- quote on confirmation, present distance/free shipping, and block missing/ineligible/unavailable states.
- [x] `test/delivery_eligibility_test.dart` and affected existing tests -- prove request bodies, eligible/ineligible gating, missing address behavior, and no false success.
- [x] `lib/screens/home_screen.dart` and `lib/screens/orders_screen.dart` -- resolve the post-pull conflicts by keeping the redesigned Home and both role/address dependencies in Orders.
- [x] `lib/screens/devices_screen.dart` -- replace the obsolete direct create call with the existing address-aware, backend-quoted device order sheet without changing the page/card layout.
- [x] `lib/services/api_config.dart` and `lib/services/orders_api_service.dart` -- remove auto-merge duplicate quote declarations while retaining the tested `deviceId + addressId` contract.
- [x] `test/delivery_eligibility_test.dart` -- replace the obsolete Home entry-point regression with the active DevicesScreen interaction and prove quote/create use the same selected address ID.

**Acceptance Criteria:**
- Given an eligible selected address, when the customer confirms a device order, then the quote is shown as free delivery and the create request contains the same `addressId`.
- Given an ineligible or unquotable address, when the confirmation is displayed, then order creation remains unavailable and no quick-reorder request is sent.
- Given any mobile reorder entry point, when no saved address is selected, then the app fails closed with a clear Vietnamese message.
- Given the backend rejects the create request after a successful quote, when the app handles the response, then it shows the backend error and creates no local order/success notification.
- Given the redesigned mobile UI, when a customer starts an order from any active device or history entry point, then a selected address ID is required and backend 5 km eligibility remains fail-closed before success is shown.

## Implementation Notes

- 2026-11-18: Selected the short standalone-spec route. Public test seams are `OrdersApiService`, `OrderProvider`, and the device-order sheet interaction, as authorized by the repository harness.
- Added a typed `DeliveryQuote` contract and fail-closed address validation. Quick reorder retains stock verification, per-device duplicate-tap protection, backend error propagation, and authoritative response validation while forwarding only `deviceId + addressId`.
- The confirmation sheet observes `AddressProvider`, requotes when the selected address changes, and enables creation only for the address ID of the current eligible quote. Home one-touch and order-history reorder now require the selected saved address ID.
- TDD RED attempt: `flutter test --no-pub test/delivery_eligibility_test.dart --reporter expanded` produced no output and remained running across repeated 30-second polls, so it was stopped. The direct `flutter.bat` retry behaved the same. No RED or GREEN result is claimed.
- 2026-11-24 follow-up: `main` advanced from `41ba0e4` to `af2945b`. The redesigned Home removed the legacy `_handleButtonPress` entry point, while the new DevicesScreen retained a direct caller that omits the now-required `addressId` and bypasses the quote sheet. The approved resolution keeps the current UI, removes dead Home code, preserves role-aware Orders behavior, and routes the active device-card action through `showDeviceOrderSheet`.
- 2026-11-24 follow-up investigation also found auto-merge duplicate declarations in `api_config.dart` and `orders_api_service.dart`; only the existing typed `deviceId + addressId` quote contract has active callers and regression coverage.
- 2026-11-24 implementation resumed from the post-pull conflicts. Kept the redesigned Home side, combined `AddressProvider` and role-aware `UserProvider` dependencies in Orders, removed the obsolete store/coordinate quote overload, and routed the active DevicesScreen card action through `showDeviceOrderSheet` while retaining the existing per-device duplicate-tap guard.
- TDD seam: the public `DevicesScreen` card interaction replaced the obsolete Home interaction. The first isolated Flutter invocation reached only test loading and produced no assertion result, so no RED is claimed. After the minimal routing fix, the focused delivery suite passed 12/12 and the complete affected suite passed 37/37.

## Spec Change Log

## Review Triage Log

| Finding | Verdict and evidence | Route |
|---|---|---|
| Blind-1 contradictory eligible distance | medium — parser currently accepts `eligible=true` with distance over maximum, so the sheet can enable from an inconsistent response. | patch |
| Blind-2 fractional/non-finite numbers | medium — `num.toInt()` can throw for non-finite values and fractions are silently truncated. | patch |
| Blind-3 nonzero eligible shipping fee | medium — UI hardcodes free delivery and parser does not enforce the backend zero-fee invariant. | patch |
| Blind-4 successful create followed by stock refresh failure | medium — verified, but both awaited refreshes predate this story and affect all quick reorders. | defer |
| Blind-5 error-path refresh masks backend error | medium — a refresh exception can replace a delivery error introduced by this story. | patch |
| Blind-6 provider order-list refresh reports create failure | medium — verified existing behavior in `OrderProvider.quickReorder` before this story. | defer |
| Blind-7 same-ID edited address keeps quote | low — possible only through an external/background provider mutation while the modal is open; create still revalidates server-side, and adding revision tracking is disproportionate. | reject |
| Blind-8 no in-sheet retry button | false — the approved matrix explicitly permits retry by reopening the flow; the displayed server error is actionable. | reject |
| Blind-9 quote transport test omits method/path | low — mock accepts any request, so endpoint/method regression is not detected. | patch |
| Blind-10 Home/history handlers lack tests | medium — changed real entry points are not driven through their public widget interactions. | patch |
| Blind-11 overlapping quotes untested | medium — immediate fake responses do not exercise the generation guard. | patch |
| Edge-1 order history captures address before dialog | low — the dialog has no address-changing interaction and backend create revalidates the captured ID; external mutation is not an everyday path. | reject |
| Edge-2 same-ID address mutation | low — carried equivalent of Blind-7; server create remains authoritative. | reject |
| Edge-3 malformed numeric quote | medium — carried equivalent of Blind-2. | patch |
| Edge-4 nonzero fee display | medium — carried equivalent of Blind-3. | patch |
| Edge-5 empty server message | low — empty strings bypass the fallback and can render no explanation. | patch |
| Edge-6 empty device ID | low — UI callers always use a persisted nonempty `DeviceModel.id`; backend still rejects invalid ownership, so this is not a demonstrated user path. | reject |
| Verification-1 stale completion coverage | medium — pre-verified gap: removing the generation check would not fail current tests. | patch |
| Verification-2 missing/error disabled assertions | low — pre-verified gap: tests do not inspect the disabled control in these two fail-closed states. | patch |
| Verification-3 malformed quote coverage | medium — pre-verified gap: real parser invalid-response behavior has no regression test. | patch |
| Verification-4 Home/history forwarding coverage | medium — pre-verified gap: existing tests pass literal IDs and never drive the changed screen handlers. | patch |

| 2026-11-24 Blind-12 history reorder lacks advisory quote | false -- history sends the selected `addressId` to the authoritative `quick-reorder` endpoint, which revalidates 5 km before success; preserving the current history confirmation UI does not create a fail-open path. | reject |
| 2026-11-24 Blind-13 address captured before reorder dialog | low -- carried Edge-1: the dialog has no address-changing control, and backend creation revalidates the captured address ID. | reject |
| 2026-11-24 Blind-14 same-ID address edit can retain quote | low -- carried Blind-7: only an external in-place mutation can trigger it, while creation remains server-authoritative. | reject |
| 2026-11-24 Blind-15 ineligible quote within distance | false -- eligibility may be false for backend reasons other than distance; the client must preserve the backend decision rather than infer eligibility from distance. | reject |
| 2026-11-24 Blind-16 backend maximum above 5,000 metres | false -- the frozen intent makes the backend authoritative for distance and maximum eligibility and forbids a client-side replacement rule. | reject |
| 2026-11-24 Blind-17 unsuccessful 2xx quote envelope | medium -- verified that `ApiClient` returns 2xx envelopes without inspecting `success`; parser now rejects explicit `success: false` and regression coverage passes. | patch |
| 2026-11-24 Blind-18 ineligible quote without reason code | low -- the sheet uses the authoritative eligibility and server message, while creation revalidates; requiring a reason code would add a client contract not present in the approved matrix. | reject |
| 2026-11-24 Blind-19 empty device ID reaches quote/create | low -- carried Edge-6: persisted UI callers supply nonempty device IDs and backend ownership/validation remains authoritative. | reject |
| 2026-11-24 Blind-20 success-path stock refresh failure | medium -- carried Blind-4: the refresh behavior predates this story and affects all quick reorders. | defer |
| 2026-11-24 Blind-21 provider load after successful reorder | medium -- carried Blind-6: `OrderProvider.quickReorder` refresh behavior predates this story. | defer |
| 2026-11-24 Blind-22 eligible quote remains after create rejection | low -- the authoritative error is displayed and no local success occurs; retaining the advisory quote permits an intentional retry and does not bypass backend revalidation. | reject |
| 2026-11-24 Blind-23 no in-sheet address navigation | false -- carried Blind-8: the approved flow provides an actionable select/add-address message and explicitly permits dismissing/reopening the flow. | reject |
| 2026-11-24 Blind-24 fake omitted device identity assertions | low -- verified coverage gap; the fake now records quote/create device IDs and the active DevicesScreen test asserts both. | patch |
| 2026-11-24 Blind-25 history test omitted quote confirmation | false -- an advisory quote is not the authority for history reorders; the strengthened test now also proves backend eligibility rejection feedback and no success callback. | reject |
| 2026-11-24 Blind-26 removed haptic and temporary ordered card state | low -- opening the required confirmation sheet intentionally replaces immediate one-touch success behavior while preserving the page/card layout; the sheet owns completion feedback. | reject |
| 2026-11-24 Verification-5 valid ineligible parser result | medium -- pre-verified gap; added service-level coverage for eligibility, distance, reason code, and server message. | patch |
| 2026-11-24 Verification-6 history eligibility rejection feedback | medium -- pre-verified gap; added OrdersScreen coverage proving the backend message is shown and no success callback fires. | patch |
| 2026-11-24 Verification-7 DevicesScreen cancel/retry state | medium -- pre-verified gap; added cancel, idle reset, reopen, requote, and successful create coverage. | patch |
| 2026-11-24 Edge-7 empty device ID quote | low -- carried Edge-6: active persisted-device callers cannot produce the reviewed empty-ID state. | reject |
| 2026-11-24 Edge-8 same-ID address mutation | low -- carried Blind-7/Edge-2: server creation remains authoritative and the external mutation is not an everyday path. | reject |
| 2026-11-24 Edge-9 address changes while reorder dialog is open | low -- carried Edge-1: no address-changing control exists in the dialog and create revalidates the captured ID. | reject |
| 2026-11-24 Edge-10 stock refresh after successful create | medium -- carried Blind-4: real pre-existing duplicate-retry risk outside this story. | defer |
| 2026-11-24 Edge-11 order-list refresh after successful reorder | medium -- carried Blind-6: real pre-existing duplicate-retry risk outside this story. | defer |

## Design Notes

The quote is advisory UI only. The exact address ID used for the quote must be passed to creation, but the creation response is authoritative because store/address data may change between the two requests. Existing `ApiException` parsing already retains `errorCode` and `details`, so UI behavior should not replace the backend contract with client-side rules.

## Verification

**Commands:**
- `flutter test --no-pub test/delivery_eligibility_test.dart test/stock_order_test.dart test/quick_order_payment_test.dart test/in_app_notification_test.dart --reporter expanded` -- expected: focused behavior and affected contracts pass.
- `flutter analyze --no-pub` -- expected: no new diagnostics in changed files; report pre-existing baseline separately.
- `git diff --check` -- expected: no whitespace errors in feature files.

**Manual checks:**
- With a configured backend/test account, select an address inside 5 km and verify distance/free shipping before creating an order; repeat with an outside address and confirm creation stays blocked.
- Production Goong key, store coordinates, migration state, physical-button flow, and real route results remain unverified until backend smoke-test prerequisites are available.

**2026-11-18 implementation verification:**
- `D:\flutter\bin\cache\dart-sdk\bin\dart.exe format ...` -- PASS; changed feature/test files formatted.
- `git diff --check -- <changed tracked files>` -- PASS after removing one trailing blank line; the new untracked focused test was formatted by Dart.
- `flutter test --no-pub test/delivery_eligibility_test.dart --reporter expanded` -- UNVERIFIED; launcher hung without output and was stopped after repeated 30-second polls.
- `D:\flutter\bin\flutter.bat test --no-pub test/delivery_eligibility_test.dart --reporter expanded` -- UNVERIFIED; same no-output hang, stopped.
- Direct `dart analyze` attempt -- UNVERIFIED; analysis server could not start `dartaotruntime.exe` (`CreateFile failed 5 (Access is denied)`).
- Focused suite, full analyze, runtime UI, and backend smoke test remain unverified until the Flutter/analysis process-launch restriction is resolved.
- Escalated rerun: `D:\flutter\bin\flutter.bat test --no-pub test/delivery_eligibility_test.dart test/stock_order_test.dart test/quick_order_payment_test.dart test/in_app_notification_test.dart --reporter expanded` -- PASS, exit 0, 32/32 tests. Every I/O matrix row is covered by the focused suite.
- Escalated rerun: `D:\flutter\bin\flutter.bat analyze --no-pub` -- completed with no errors and only the three documented baseline diagnostics (`home_screen.dart` unused element, `goong_service.dart` braces info, and `order_product_image_test.dart` relative import info).
- `git diff --cached --check` -- PASS after minimizing formatting churn in `test/in_app_notification_test.dart`.
- Review fixes hardened malformed/contradictory quote handling, preserved backend errors across failed error-path stock refresh, and added real Home/history plus overlapping-request coverage.
- Final focused suite: `D:\flutter\bin\flutter.bat test --no-pub test/delivery_eligibility_test.dart test/stock_order_test.dart test/quick_order_payment_test.dart test/in_app_notification_test.dart --reporter expanded` -- PASS, exit 0, 37/37 tests.
- Final `D:\flutter\bin\flutter.bat analyze --no-pub` -- no errors and no new diagnostics; exit 1 only for the three documented baseline diagnostics.

**2026-11-24 post-pull integration verification:**
- `D:\flutter\bin\flutter.bat test --no-pub test/delivery_eligibility_test.dart test/stock_order_test.dart test/quick_order_payment_test.dart test/in_app_notification_test.dart --concurrency=1 --reporter expanded` -- PASS, exit 0, 37/37 tests. The matrix rows for eligible, ineligible, missing, unavailable, and changed-address quotes all ran and passed; the active DevicesScreen and history reorder entry points are covered.
- `D:\flutter\bin\flutter.bat analyze --no-pub` -- completed with no errors and no diagnostics in the task files after removing the stale DevicesScreen import. Exit 1 reflects 20 diagnostics in untouched upstream files, including one warning in `smart_button_card.dart` and 19 info diagnostics.
- `git diff --check` -- PASS. `rg` found no conflict markers under `lib/` or `test/`; only one `ordersDeliveryQuote` constant and one typed `getDeliveryQuote(deviceId, addressId)` service method remain.
- Runtime Android interaction and a real backend/Goong route quote remain unverified; no deployment, commit, or push was performed.
- Built-in review patches added valid ineligible-parser coverage, explicit unsuccessful-envelope rejection, device/address identity assertions, DevicesScreen cancel/reopen coverage, and history backend-rejection feedback. Final affected suite rerun: PASS, exit 0, 39/39 tests with `--concurrency=1`.

**2026-11-18 APK packaging verification:**
- `D:\flutter\bin\flutter.bat build apk --release --no-pub --dart-define-from-file=goong.local.json` reproduced a release-only compile failure because the generated Android registrant referenced the `integration_test` dev plugin while Gradle intentionally excluded that plugin from the release classpath.
- A clean rebuild reproduced the same failure, ruling out stale cache. The local packaging workaround removed only the `integration_test` block from the ignored generated registrant, then invoked the release Gradle tasks directly with redacted Dart defines; no tracked Android or dependency file was changed.
- `:app:compileReleaseJavaWithJavac` -- PASS, exit 0. `assembleRelease` -- PASS, exit 0.
- `apksigner verify --verbose --print-certs build/app/outputs/flutter-apk/app-release.apk` -- PASS with APK Signature Scheme v2 and one Android Debug signer. The artifact is suitable for internal installation, not Play Store release signing.
- Artifact: `build/app/outputs/flutter-apk/app-release.apk`, 67,006,081 bytes (63.90 MiB), SHA-256 `9487B3B2771327631A01FFFF4E5FB7EDA1487FBEB79E78D3FC323D5D9AFAE457`.
- Runtime installation and the real backend/Goong delivery flow remain unverified because no Android device or production backend smoke-test fixture was used during packaging.

**Retro suggestions (environment/harness only):**
1. Add a harness preflight that runs the concrete Flutter executable with a short timeout and captures SDK-lock/process diagnostics before starting a substantive test. In this run both `flutter` and `flutter.bat` stayed silent indefinitely, while the concrete Dart formatter worked immediately.
2. Permit the Dart analysis server to launch `dartaotruntime.exe` in the managed environment, or document the exact approved escalation for `flutter analyze`; the direct fallback failed with Windows access-denied before analyzing source.
3. Add a CI guardrail for `flutter analyze --no-pub` and the focused/default Flutter tests. No `.github` workflow was found, so local process-launch failures currently leave no independent automated signal.
4. Add a repository APK packaging wrapper that filters secret-bearing `dart-defines` from Gradle command output and applies the release registrant workaround deterministically. The current Flutter 3.47.7 tooling generated a release registrant for the `integration_test` dev plugin while excluding its Android dependency, and the raw Gradle wrapper output can expose encoded define values.
5. When reopening a completed spec after pulling `main`, capture a follow-up review baseline at the new HEAD or provide a task-local diff command. Reusing the original `41ba0e4` baseline pulled a 67 MB APK and unrelated upstream commits into the review artifact, while including all unrelated untracked harness files produced a 48 MB temp diff and a Windows file-lock failure.
6. Make the focused order suite deterministic by configuring it to run with `--concurrency=1` or by resetting the shared `OrdersApiService`/stock singleton state between test files. The same affected tests required sequential execution to avoid cross-file cache interference.
7. Refresh the analyze baseline after mainline upgrades. The repository baseline documented three diagnostics, but `af2945b` now reports 20 diagnostics in untouched files; a revision-keyed baseline would distinguish new task diagnostics without manual comparison.
5. Make the documented multi-file Flutter test command deterministic with `--concurrency=1`, or add an explicit test-only reset seam for singleton caches. In this run the stock fixtures reused `StockService`'s private 45-second cache across tests and failed until each test used a unique device ID; the sequential four-file command then passed 37/37.
6. Add a bounded analyze wrapper that captures exit code and diagnostics. The elevated `flutter analyze --no-pub` invocation printed only `Analyzing Mobile...` and did not provide a completion result within the bounded observation window, so analysis remained unverified instead of being misreported as a pass.

**2026-11-24 resumed implementation verification:**
- Environment: Flutter tests with HTTP/public-provider fakes; no emulator, device, real backend, Goong route, or production secrets.
- `D:\flutter\bin\flutter.bat test --no-pub test/delivery_eligibility_test.dart --reporter expanded` -- PASS, exit 0, 12/12 tests. Covers every approved I/O matrix row, stale quote completion, backend create rejection, history reorder, and the active DevicesScreen interaction.
- `D:\flutter\bin\flutter.bat test --no-pub test/delivery_eligibility_test.dart test/stock_order_test.dart test/quick_order_payment_test.dart test/in_app_notification_test.dart --concurrency=1 --reporter expanded` -- PASS, exit 0, 37/37 tests. Sequential execution prevents singleton stock-cache fixture interference.
- `D:\flutter\bin\flutter.bat analyze --no-pub` -- UNVERIFIED; emitted `Analyzing Mobile...` but no diagnostics or completion result within the bounded observation window.
- UI/runtime business flow -- UNVERIFIED beyond widget tests; requires a configured backend/test account and Android target to observe real route distance, outside-area rejection, and create-time revalidation.
