---
title: 'Story 3.2: Validate and Import Device CSV Batches'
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

**Problem:** Bulk CSV import only parses comma-separated pasted text without header aliases, semicolon support, 500-row limit, format/duplicate validation, editable row preview, `file_picker` UTF-8 upload, in-flight guard, or partial-result reporting.

**Approach:** Extract a pure, unit-tested CSV parser/validator supporting comma/semicolon delimiters, header aliases, up to 500 rows, format/duplicate validation with row-level reasons, and build a stateful preview/import dialog supporting `file_picker` UTF-8 input, row edit/remove/remove-all-invalid, in-flight guard, failure-preserved input, and partial-result summary.

## Boundaries & Constraints

**Always:** Use one pure parser for both `file_picker` UTF-8 CSV and pasted text; support `,` and `;` delimiters and header aliases; validate <=500 rows, required `deviceId`, code/MAC formats, and duplicate `deviceId`/`buttonCode`; disable submit while invalid rows exist or in flight; allow editing/removing individual rows or removing all invalid rows; preserve input on failure; show partial-result details on response.

**Never:** Change Backend or Web; implement Story 3.3 template deployment limits; disturb unrelated dirty files.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|---------------|----------------------------|----------------|
| Delimiters & aliases | Comma or semicolon CSV with header aliases (`device_id`, `button_code`, `mac_address`, `serial_number`, `custom_name`, `model`) | Normalized rows extracted accurately | Unknown/empty lines handled cleanly |
| Validation & 500 cap | Missing `deviceId`, bad MAC/code, duplicate `deviceId`/`buttonCode`, or >500 rows | Row-level errors & counts rendered; submit disabled | Over-500 rows flagged clearly |
| Edit / remove invalid | Invalid rows present | Operator can edit row, remove row, or remove all invalid rows; submit enables when all remaining rows are valid | Empty list disables submit |
| Submit & partial result | All remaining rows valid; in flight, fail, or partial success | Duplicate submit blocked; failure preserves input & error; success shows imported/failed counts and per-row reasons | `success: false` throws `ApiException` |

</frozen-after-approval>

## Code Map

- `pubspec.yaml` -- add `file_picker` for UTF-8 CSV file selection.
- `lib/services/device_csv_parser.dart` -- pure CSV parser and validator (`parseAndValidateDeviceCsv`, `validateDeviceCsvRows`, `DeviceCsvRow`, `DeviceCsvParseResult`).
- `lib/services/system_staff_api_service.dart` -- route `bulkImportDevices` through `_requireSuccessfulAction`.
- `lib/screens/system_staff/system_staff_devices_screen.dart` -- replace `_showBulkImportDialog` with stateful `_BulkImportDevicesDialog` (with injectable `pickCsvText` for tests, `file_picker` default in production).
- `test/system_staff_devices_flow_test.dart` -- add pure parser and widget regression tests for Story 3.2.

## Tasks & Acceptance

**Execution:**
- [x] `lib/services/device_csv_parser.dart` -- implement pure CSV parser/validator.
- [x] `lib/services/system_staff_api_service.dart` -- guard `bulkImportDevices` with `_requireSuccessfulAction`.
- [x] `lib/screens/system_staff/system_staff_devices_screen.dart` -- implement `_BulkImportDevicesDialog` with `file_picker`, preview/edit/remove, in-flight guard, and partial-result display.
- [x] `test/system_staff_devices_flow_test.dart` -- add Story 3.2 parser and widget tests.

**Acceptance Criteria:**
- Given UTF-8 CSV from `file_picker` or pasted text, when it is parsed, then the same pure parser supports comma/semicolon delimiters and supported header aliases.
- Given up to 500 rows, when validation runs, then it identifies missing IDs, invalid code/MAC formats, and duplicate device/button codes with row-level reasons.
- Given invalid rows exist, when preview renders, then submission is disabled and the operator can edit/remove rows or remove all invalid rows.
- Given all remaining rows are valid, when submission succeeds or fails, then normalized rows are sent once, partial result details are shown, and input remains after failure.

## Implementation Notes

- Pure parser in `lib/services/device_csv_parser.dart` + widget test seam via `pickCsvText` callback and `SystemStaffApiService.bulkImportDevices`.

## Spec Change Log

## Review Triage Log

- 2026-11-29: Task-scoped diff review on `lib/services/device_csv_parser.dart`, `lib/screens/system_staff/system_staff_devices_screen.dart` (bulk import hunks), `lib/services/system_staff_api_service.dart` (`bulkImportDevices`), and `test/system_staff_devices_flow_test.dart` passed with no blockers.

## Verification

- `flutter test --no-pub test/system_staff_devices_flow_test.dart --reporter expanded`: **PASS** (7 passed / 0 failed, pure parser + mocked HTTP + fake API).
- Physical device `file_picker` / real Backend verification: **CHƯA XÁC MINH** (deferred to Epic 4).
