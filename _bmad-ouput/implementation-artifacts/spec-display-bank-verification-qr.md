---
title: 'Display bank verification QR on mobile'
type: 'feature'
created: '2026-11-16'
status: 'done'
route: 'oneshot'
review_loop_iteration: 0
context:
  - '{project-root}/docs/harness/verification.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The backend returns a PayOS `qrCode` for the 2,000 VND customer bank-account verification session, but the mobile verification screen ignores it and only offers an external checkout link.

**Approach:** Display the returned QR payload directly in the bank verification screen, reuse the existing VietQR image rendering pattern, retain the external PayOS action as a fallback, and cover the observable widget behavior with a regression test.

</frozen-after-approval>

## Implementation Notes

- Repaired the BMAD renderer bootstrap on Windows: `_bmad/scripts/render_skill.py` now creates Windows staging directories with inherited ACLs while retaining private `tempfile.mkdtemp()` behavior on non-Windows platforms. Added `_bmad/scripts/test_render_skill.py`; `uv run --no-cache python -m unittest test_render_skill.py -v` passed 1/1.
- TDD seam: public `CustomerBankVerificationScreen` behavior with mocked customer-bank API responses. RED failed because `bank-verification-qr` was absent; GREEN passed after rendering the backend EMVCo payload as a QR image.
- `lib/screens/customer_bank_accounts_screen.dart`: shows the QR only for an active, payable 2,000 VND session, retains the external PayOS action, uses a static loading placeholder, and shows an actionable image-load fallback.
- `test/customer_bank_verification_test.dart`: verifies the encoded backend QR payload and preserves status/polling assertions after scrolling the longer screen.
- Verification from `D:\Doan\Mobile`: bank verification tests passed 6/6; responsive suites passed 231/231 across their existing viewport/text-scale matrix. `flutter analyze --no-pub` reported only the three pre-existing baseline diagnostics in `home_screen.dart`, `goong_service.dart`, and `order_product_image_test.dart`; no new diagnostic was introduced in task files.
- Runtime PayOS/provider behavior and a real-device scan remain unverified because this run used HTTP mocks and widget tests; no real 2,000 VND transaction was attempted.
- Review correction: the initial network-image implementation was replaced with local `qr_flutter` rendering, so no QR payload is sent to `api.qrserver.com` and no image-load fallback is needed. Payment actions now require an authoritative status, an active session, an exact 2,000 VND amount, no rejection, and a validated PayOS HTTPS URL.
- Final checks after review: bank verification tests passed 7/7, account responsive tests passed 126/126, renderer regression passed 1/1, and `flutter analyze --no-pub` retained only the three documented baseline diagnostics.

## Review Triage Log

- `medium` — A failed status refresh could previously leave the initiation response payable. Patched by requiring `_state`, `sessionStatus == ACTIVE`, an exact amount, and no rejection before exposing QR/payment actions.
- `medium` — Arbitrary network QR URLs and clear-text transport were possible. Patched by removing network QR image handling entirely and generating QR locally.
- `medium` — The complete transfer payload was sent to `api.qrserver.com`. Patched with `qr_flutter`; the payload remains on-device.
- `medium` — The PayOS action could be shown before validating `checkoutUrl`. Patched by sharing `_checkoutUri` validation between visibility and launch behavior.
- `low` — The original test asserted only URL encoding of a short payload. Patched to use a full provider-shaped payload, validate it through `QrValidator`, and assert the local QR widget is present.
- `medium` — Negative QR visibility coverage was incomplete. Patched for paid, expired, wrong-amount, inactive, and rejected sessions; disabled-provider coverage remains intact.
- `false` — Network-image fallback coverage became inapplicable after local QR rendering removed the network image and its fallback.
- `false` — Requested renderer cases beyond Windows staging publication cover existing `_publish`/`_verify_existing` behavior rather than the ACL regression. The added test exercises the actual Windows publish, verification, and successful cleanup path.
- `maybe-false` — Existing generation verification follows file symlinks and ignores unexpected directories. This predates the staging fix and was not shown reachable in the generated immutable snapshot flow; proving it requires a dedicated adversarial fixture.
- `low` — Existing cleanup uses `ignore_errors=True`. The new regression proves normal cleanup succeeds; changing legacy exception precedence is outside this repair and would add behavior risk.
- `low` — Windows staging inherits the render directory ACL instead of enforcing a private DACL. The workspace already scopes access and the regression proves it remains traversable; no secrets are introduced by this feature.

## Retrospective

- Add `_bmad/scripts/test_render_skill.py` to a lightweight harness/CI smoke command on Windows. The permission regression was deterministic but previously discoverable only by invoking a full BMAD workflow.
- Keep platform-specific staging allocation inside one helper, as implemented, and upstream the Windows ACL behavior to the installed BMAD renderer source so future refreshes do not overwrite the repair.
- Prefer compact reporter output for broad responsive suites; the expanded 231-case run produced high-volume logs without adding diagnostic value after all cases passed.

