# Reality and Currentness Review

**Artifact:** `ARCHITECTURE-SPINE.md`  
**Review date:** 2026-11-28  
**Verdict:** CONCERNS — the pinned versions and core layering accurately reflect the current checkout, but three implementation seams are not yet bound tightly enough for the planned stories to converge.

## Evidence checked

- Mobile `pubspec.yaml`, `.metadata`, and `.flutter-plugins-dependencies`.
- Mobile `SystemStaffApiService`, `ApiClient`, `ApiConfig`, and the three SYSTEM_STAFF screens.
- Read-only Backend checkout at `8336825ab2e44e95ce89b01f1f12c8347182b56d`.
- Read-only Web checkout at `21aef301777bd0b9b4ceb4001540ab318b127290`.

## Findings

### HIGH — No test-injection rule despite a singleton-only current seam

The spine requires contract fixtures and public service/widget regression tests (AD-7), but the current implementation has no injectable seam:

- `SystemStaffApiService` is a singleton with a private constructor and creates the singleton `ApiClient` internally (`lib/services/system_staff_api_service.dart:9-15`).
- Each screen creates `SystemStaffApiService()` directly (`system_staff_devices_screen.dart:19`, `system_staff_warranty_screen.dart:20`, `system_staff_returns_screen.dart:19`).

Two stories could therefore choose incompatible approaches: global HTTP overrides, a second fake service hierarchy, or constructor injection. Add an architecture rule selecting one seam. The smallest brownfield-compatible rule is optional constructor injection of a public staff-service interface/client into screens while preserving default production construction.

### HIGH — Realtime warranty requirement has no Mobile transport or ownership

The driving PRD requires ticket-created/ticket-updated reconciliation, but Mobile currently has no socket/WebSocket dependency, service, or listener for `WARRANTY_TICKET_CREATED`/`WARRANTY_TICKET_UPDATED`. Web owns this through Socket.IO; Backend broadcasts these events, but the Mobile dependency list contains no socket package.

The spine maps warranty only to the screen and staff HTTP service, so builders could independently add Socket.IO, polling, Firebase notification refresh, or omit realtime. Decide one of:

1. add a named Mobile realtime adapter and lifecycle owner; or
2. explicitly defer realtime and require foreground/manual refresh for this initiative.

Do not leave this implicit because dependency and lifecycle choices affect multiple stories.

### HIGH — Explicit `success: false` handling conflicts with current `ApiClient`

The conventions say not to treat HTTP 2xx with explicit failure as success. Current `ApiClient._processResponse` returns any 2xx map unchanged without checking `success` (`lib/services/api_client.dart:143-157`), and `SystemStaffApiService` does not enforce the flag centrally.

Changing shared `ApiClient` would affect unrelated Mobile flows; handling it independently in each staff method would drift. The spine must bind ownership: preferably validate staff envelopes once inside `SystemStaffApiService`, unless a separately scoped shared-client change and full regression are authorized.

### MEDIUM — CSV file acquisition is not reality-bound

FR-10 calls for CSV/text preview, while Mobile has `image_picker` but no general file-picker dependency. The spine does not decide whether parity means paste-only text or actual file selection. Web supports real file upload into the preview. Bind this decision before the bulk-import story; if file selection is required, record the dependency and Android permission/platform implications.

### LOW — Stack claims are verified

The declared versions match current repository evidence:

- Flutter 3.47.7 stable: `.flutter-plugins-dependencies` and `.metadata`.
- Dart constraint `^3.11.5`, `provider ^6.1.2`, `http ^1.6.0`: `pubspec.yaml`.
- `flutter_test` and `integration_test` are SDK-bound as stated.

No stale named technology was found.

### LOW — Pinned external revisions and core Backend claims are verified

Both temporary read-only checkouts resolve to the commits declared by the spine. Backend `main` confirms Group A-only swap, pagination limits, and template `padLength <= 8`; the spine correctly treats Backend as authoritative and the external repositories as read-only.

## Recommended disposition

Tighten the spine before story creation with three explicit decisions: injectable test seam, realtime strategy, and staff-envelope failure ownership. Resolve the CSV acquisition choice in the bulk-import story or record it as a deferred UI decision with a mandatory acceptance criterion.
