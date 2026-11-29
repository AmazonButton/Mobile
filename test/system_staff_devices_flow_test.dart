import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_order_button/screens/system_staff/system_staff_devices_screen.dart';
import 'package:smart_order_button/services/api_client.dart';
import 'package:smart_order_button/services/device_csv_parser.dart';
import 'package:smart_order_button/services/system_staff_api_service.dart';

typedef DevicePage = ({
  List<Map<String, dynamic>> items,
  Map<String, dynamic> pagination,
});

class _UnassignedCall {
  const _UnassignedCall({
    required this.page,
    required this.pageSize,
    this.search,
  });

  final int page;
  final int pageSize;
  final String? search;
}

class _FakeDevicesApi implements SystemStaffApiService {
  final unassignedCalls = <_UnassignedCall>[];
  final queuedUnassigned = <Completer<DevicePage>>[];
  DevicePage Function(_UnassignedCall call)? unassignedResponder;

  final allocateCalls = <({String storeId, List<String> deviceIds})>[];
  final queuedAllocate = <Completer<Map<String, dynamic>>>[];
  Map<String, dynamic> Function(String storeId, List<String> deviceIds)?
  allocateResponder;

  final bulkImportCalls = <List<Map<String, dynamic>>>[];
  final queuedBulkImport = <Completer<Map<String, dynamic>>>[];

  final deployCalls = <({String templateId, Map<String, dynamic> body})>[];
  Map<String, dynamic> Function(String templateId, Map<String, dynamic> body)?
  deployResponder;

  int devicesLoadCount = 0;
  int fleetStatsLoadCount = 0;
  List<Map<String, dynamic>> stores = [
    {'id': 'store-active', 'name': 'Cửa hàng Active', 'isActive': true},
    {'id': 'store-inactive', 'name': 'Cửa hàng Inactive', 'isActive': false},
  ];

  @override
  Future<List<Map<String, dynamic>>> listStores() async => stores;

  @override
  Future<Map<String, dynamic>> getFleetStats() async {
    fleetStatsLoadCount++;
    return {'total': 50, 'unassigned': 45};
  }

  @override
  Future<DevicePage> listDevices({
    int page = 1,
    int pageSize = 25,
    String? search,
    String? custodyStoreId,
    String? inventoryState,
    bool allocatedOnly = false,
  }) async {
    devicesLoadCount++;
    return (
      items: const <Map<String, dynamic>>[],
      pagination: {'page': 1, 'totalPages': 1, 'totalItems': 0},
    );
  }

  @override
  Future<DevicePage> listUnassignedDevices({
    int page = 1,
    int pageSize = 25,
    String? search,
  }) {
    final call = _UnassignedCall(
      page: page,
      pageSize: pageSize,
      search: search,
    );
    unassignedCalls.add(call);
    if (queuedUnassigned.isNotEmpty) {
      return queuedUnassigned.removeAt(0).future;
    }
    return Future.value(
      unassignedResponder?.call(call) ??
          _unassignedPage(page: page, totalPages: 1, total: 1),
    );
  }

  @override
  Future<Map<String, dynamic>> getStoreInventory(String storeId) async => {
    'devices': const <Map<String, dynamic>>[],
  };

  @override
  Future<Map<String, dynamic>> allocateToStore({
    required String storeId,
    required List<String> deviceIds,
  }) {
    allocateCalls.add((
      storeId: storeId,
      deviceIds: List<String>.from(deviceIds),
    ));
    if (queuedAllocate.isNotEmpty) {
      return queuedAllocate.removeAt(0).future;
    }
    return Future.value(
      allocateResponder?.call(storeId, deviceIds) ??
          {'message': 'Cấp phát nút thành công!'},
    );
  }

  @override
  Future<Map<String, dynamic>> bulkImportDevices({
    required List<Map<String, dynamic>> rows,
    String? storeId,
  }) {
    bulkImportCalls.add(rows);
    if (queuedBulkImport.isNotEmpty) {
      return queuedBulkImport.removeAt(0).future;
    }
    return Future.value({
      'message': 'Đã nhập ${rows.length} nút',
      'total': rows.length,
      'succeeded': rows.length,
      'failed': 0,
    });
  }

  @override
  Future<List<Map<String, dynamic>>> listTemplates() async => [
    {'id': 'tmpl-1', 'name': 'Mẫu Quầy A', 'storeId': 'store-active'},
  ];

  @override
  Future<List<Map<String, dynamic>>> listProducts({String? storeId}) async =>
      [];

  @override
  Future<Map<String, dynamic>> deployTemplate(
    String id,
    Map<String, dynamic> body,
  ) async {
    deployCalls.add((templateId: id, body: body));
    return deployResponder?.call(id, body) ??
        {'total': 1, 'succeeded': 1, 'failed': 0, 'results': []};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DevicePage _unassignedPage({
  required int page,
  required int totalPages,
  required int total,
  String? deviceId,
}) => (
  items: [
    {
      'id': deviceId ?? 'DEV-UNASSIGNED-$page',
      'deviceId': deviceId ?? 'DEV-UNASSIGNED-$page',
      'pairingCode': 'PAIR-$page',
      'serialNumber': 'SN-$page',
    },
  ],
  pagination: {
    'page': page,
    'pageSize': 40,
    'totalPages': totalPages,
    'totalItems': total,
    'total': total,
  },
);

Widget _app(_FakeDevicesApi api, {int initialSubTab = 1}) => MaterialApp(
  home: SystemStaffDevicesScreen(initialSubTab: initialSubTab, api: api),
);

void main() {
  group('SystemStaffApiService devices & allocation contract', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().setTokens(accessToken: 'test-token');
    });

    tearDown(() {
      ApiClient().testClient = http.Client();
    });

    test(
      'listUnassignedDevices forwards paging/search and normalizes total',
      () async {
        ApiClient().testClient = MockClient((request) async {
          expect(request.url.path, '/api/v1/devices/unassigned');
          expect(request.url.queryParameters, {
            'page': '2',
            'pageSize': '40',
            'search': 'SOB-99',
          });
          return http.Response(
            jsonEncode({
              'data': [
                {'deviceId': 'SOB-99'},
              ],
              'pagination': {
                'page': 2,
                'pageSize': 40,
                'total': 45,
                'totalPages': 2,
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final res = await SystemStaffApiService().listUnassignedDevices(
          page: 2,
          pageSize: 40,
          search: '  SOB-99  ',
        );
        expect(res.items, hasLength(1));
        expect(res.pagination['total'], 45);
        expect(res.pagination['totalItems'], 45);
      },
    );

    test('allocateToStore rejects explicit success=false envelope', () async {
      ApiClient().testClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/devices/allocate-store');
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Cửa hàng đang ngừng hoạt động.',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await expectLater(
        SystemStaffApiService().allocateToStore(
          storeId: 'store-inactive',
          deviceIds: ['DEV-1'],
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Cửa hàng đang ngừng hoạt động.',
          ),
        ),
      );
    });
  });

  testWidgets(
    'unassigned tab paginates >40 devices, debounces search, and ignores stale responses',
    (tester) async {
      final api = _FakeDevicesApi()
        ..unassignedResponder = (call) => _unassignedPage(
          page: call.page,
          totalPages: 2,
          total: 45,
          deviceId: call.page == 2 ? 'DEV-PAGE-2' : 'DEV-PAGE-1',
        );

      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      expect(find.text('DEV-PAGE-1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('unassigned-next-page')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('unassigned-next-page')));
      await tester.pumpAndSettle();

      expect(api.unassignedCalls.last.page, 2);
      expect(find.text('DEV-PAGE-2'), findsOneWidget);

      // Rapid search debounces and resets to page 1; stale response is ignored
      final stale = Completer<DevicePage>();
      final fresh = Completer<DevicePage>();
      api.queuedUnassigned.addAll([stale, fresh]);

      // Start an in-flight page load that will become stale
      await tester.tap(find.byKey(const ValueKey('unassigned-previous-page')));
      await tester.pump();

      await tester.enterText(
        find.byKey(const ValueKey('unassigned-search')),
        'first',
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.enterText(
        find.byKey(const ValueKey('unassigned-search')),
        'settled',
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(api.unassignedCalls.last.page, 1);
      expect(api.unassignedCalls.last.search, 'settled');

      fresh.complete(
        _unassignedPage(
          page: 1,
          totalPages: 1,
          total: 1,
          deviceId: 'DEV-SETTLED',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('DEV-SETTLED'), findsOneWidget);

      // Stale error completes later -> ignored, UI remains intact
      stale.completeError(
        ApiException(message: 'stale error', statusCode: 500),
      );
      await tester.pumpAndSettle();
      expect(find.text('DEV-SETTLED'), findsOneWidget);
      expect(find.text('stale error'), findsNothing);
    },
  );

  testWidgets(
    'allocation filters inactive stores, blocks duplicate submit, preserves selection on failure, and refreshes on success',
    (tester) async {
      final api = _FakeDevicesApi()
        ..unassignedResponder = (call) => _unassignedPage(
          page: 1,
          totalPages: 1,
          total: 1,
          deviceId: 'DEV-ALLOC-1',
        );
      final firstAlloc = Completer<Map<String, dynamic>>();
      final retryAlloc = Completer<Map<String, dynamic>>();
      api.queuedAllocate.addAll([firstAlloc, retryAlloc]);

      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      // Select device
      await tester.tap(find.text('DEV-ALLOC-1'));
      await tester.pumpAndSettle();

      // Open allocation dialog
      await tester.tap(find.byKey(const ValueKey('unassigned-allocate-btn')));
      await tester.pumpAndSettle();

      // Active store shown, inactive store excluded
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(of: dialog, matching: find.text('Cửa hàng Active')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('Cửa hàng Inactive')),
        findsNothing,
      );

      // Tap submit twice while in flight
      await tester.tap(find.byKey(const ValueKey('allocate-confirm-submit')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('allocate-confirm-submit')),
        warnIfMissed: false,
      );
      await tester.pump();

      expect(api.allocateCalls, hasLength(1));
      expect(api.allocateCalls.single.storeId, 'store-active');
      expect(api.allocateCalls.single.deviceIds, ['DEV-ALLOC-1']);
      expect(
        find.byKey(const ValueKey('allocate-confirm-busy')),
        findsOneWidget,
      );

      // Fail first attempt -> dialog stays open, error shown, selection preserved
      firstAlloc.completeError(
        ApiException(message: 'Lỗi cấp phát tạm thời', statusCode: 503),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lỗi cấp phát tạm thời'), findsOneWidget);

      final devicesBefore = api.devicesLoadCount;
      final statsBefore = api.fleetStatsLoadCount;

      // Retry -> succeeds, clears selection, refreshes devices & stats
      await tester.tap(find.byKey(const ValueKey('allocate-confirm-submit')));
      await tester.pump();
      expect(api.allocateCalls, hasLength(2));

      retryAlloc.complete({'message': 'Cấp phát nút thành công!'});
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('allocate-confirm-submit')),
        findsNothing,
      );
      expect(api.devicesLoadCount, greaterThan(devicesBefore));
      expect(api.fleetStatsLoadCount, greaterThan(statsBefore));
    },
  );

  group('DeviceCsvParser', () {
    test(
      'supports semicolon delimiter, header aliases, and normalizes payloads',
      () {
        const csv =
            '\uFEFFdevice_id;serial_number;custom_name;mac_address;button_code;model\n'
            'sob-1;SN-1;Quầy A;aa:bb:cc:dd:ee:ff;btn-1;V2';
        final result = DeviceCsvParser.parseAndValidate(csv);
        expect(result.delimiter, ';');
        expect(result.canSubmit, isTrue);
        expect(result.validCount, 1);
        expect(result.rows.single.toPayload(), {
          'deviceId': 'SOB-1',
          'serialNumber': 'SN-1',
          'customName': 'Quầy A',
          'macAddress': 'AA:BB:CC:DD:EE:FF',
          'buttonCode': 'BTN-1',
          'model': 'V2',
        });
      },
    );

    test('flags missing id, bad MAC/code, duplicates, and >500 row limit', () {
      const csv =
          'deviceId,serialNumber,customName,macAddress,buttonCode\n'
          ',SN1,NoID,AA:BB:CC:DD:EE:01,CODE1\n'
          'SOB-1,SN2,BadMac,INVALID-MAC,CODE2\n'
          'SOB-1,SN3,DupId,AA:BB:CC:DD:EE:02,CODE2\n'
          'SOB-2,SN4,BadCode,AA:BB:CC:DD:EE:03,bad code!';
      final result = DeviceCsvParser.parseAndValidate(csv);
      expect(result.canSubmit, isFalse);
      expect(result.invalidCount, 4);
      expect(result.rows[0].errors, contains('Thiếu deviceId'));
      expect(result.rows[1].errors, contains('MAC address không hợp lệ'));
      expect(result.rows[1].errors, contains('Trùng deviceId'));
      expect(result.rows[1].errors, contains('Trùng buttonCode'));
      expect(result.rows[3].errors, contains('buttonCode không hợp lệ'));

      final overLimit = List.generate(
        501,
        (i) => 'SOB-$i,SN-$i,N$i',
      ).join('\n');
      final limitResult = DeviceCsvParser.parseAndValidate(overLimit);
      expect(limitResult.exceededLimit, isTrue);
      expect(limitResult.canSubmit, isFalse);
    });
  });

  testWidgets(
    'bulk import dialog picks UTF-8 CSV, blocks invalid submit, allows edit/remove-invalid, and retries safely with partial result',
    (tester) async {
      final api = _FakeDevicesApi();
      final firstImport = Completer<Map<String, dynamic>>();
      final retryImport = Completer<Map<String, dynamic>>();
      api.queuedBulkImport.addAll([firstImport, retryImport]);

      await tester.pumpWidget(
        MaterialApp(
          home: SystemStaffDevicesScreen(
            initialSubTab: 0,
            api: api,
            pickCsvText: () async =>
                'device_id;serial_number;custom_name;mac_address\n'
                'SOB-10;SN-10;Nút 10;BAD-MAC\n'
                ';SN-11;Thiếu ID;AA:BB:CC:DD:EE:11',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Nhập CSV'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('bulk-import-pick-file')));
      await tester.pumpAndSettle();

      // 2 invalid rows -> submit disabled
      expect(find.textContaining('Hợp lệ: 0 • Lỗi: 2'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('bulk-import-submit')),
            )
            .onPressed,
        isNull,
      );

      // Edit first row MAC to valid
      await tester.tap(find.byKey(const ValueKey('bulk-row-edit-0')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('bulk-edit-mac')),
        'AA:BB:CC:DD:EE:10',
      );
      await tester.tap(find.byKey(const ValueKey('bulk-edit-save')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Hợp lệ: 1 • Lỗi: 1'), findsOneWidget);

      // Remove all invalid rows -> submit enabled
      await tester.tap(
        find.byKey(const ValueKey('bulk-import-remove-invalid')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Hợp lệ: 1 • Lỗi: 0'), findsOneWidget);

      // Submit & tap twice while in flight
      await tester.tap(find.byKey(const ValueKey('bulk-import-submit')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('bulk-import-submit')),
        warnIfMissed: false,
      );
      await tester.pump();

      expect(api.bulkImportCalls, hasLength(1));
      expect(api.bulkImportCalls.single, [
        {
          'deviceId': 'SOB-10',
          'serialNumber': 'SN-10',
          'customName': 'Nút 10',
          'macAddress': 'AA:BB:CC:DD:EE:10',
        },
      ]);
      expect(find.byKey(const ValueKey('bulk-import-busy')), findsOneWidget);

      // Fail first attempt -> input & rows preserved
      firstImport.completeError(
        ApiException(message: 'Máy chủ bận khi nhập CSV', statusCode: 503),
      );
      await tester.pumpAndSettle();
      expect(find.text('Máy chủ bận khi nhập CSV'), findsOneWidget);
      expect(find.text('SOB-10'), findsOneWidget);

      // Retry -> succeeds with partial result details
      await tester.tap(find.byKey(const ValueKey('bulk-import-submit')));
      await tester.pump();
      retryImport.complete({
        'total': 1,
        'succeeded': 1,
        'failed': 0,
        'results': [
          {'deviceId': 'SOB-10', 'status': 'CREATED'},
        ],
      });
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('bulk-import-result')), findsOneWidget);
      expect(find.textContaining('Thành công: 1'), findsOneWidget);
      expect(find.textContaining('SOB-10: CREATED'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('bulk-import-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bulk-import-result')), findsNothing);
    },
  );

  testWidgets(
    'template deploy enforces 1-100 list IDs, 1-8 padLength, and renders partial/total failure results',
    (tester) async {
      final api = _FakeDevicesApi()
        ..deployResponder = (id, body) {
          if (body.containsKey('deviceIds')) {
            return {
              'total': 2,
              'succeeded': 1,
              'failed': 1,
              'results': [
                {'deviceId': 'SOB-1', 'success': true, 'message': 'OK'},
                {
                  'deviceId': 'SOB-2',
                  'success': false,
                  'reason': 'Không tìm thấy thiết bị',
                },
              ],
            };
          }
          return {
            'total': 2,
            'succeeded': 0,
            'failed': 2,
            'results': [
              {
                'deviceId': 'SOB-00000001',
                'success': false,
                'reason': 'Chưa gán cửa hàng',
              },
              {
                'deviceId': 'SOB-00000002',
                'success': false,
                'reason': 'Chưa gán cửa hàng',
              },
            ],
          };
        };

      await tester.pumpWidget(_app(api, initialSubTab: 2));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Triển khai'));
      await tester.pumpAndSettle();

      // Empty list -> blocked
      await tester.tap(find.byKey(const ValueKey('template-deploy-submit')));
      await tester.pump();
      expect(api.deployCalls, isEmpty);
      expect(
        find.byKey(const ValueKey('template-deploy-error')),
        findsOneWidget,
      );

      // >100 IDs -> blocked
      final tooMany = List.generate(101, (i) => 'SOB-$i').join(',');
      await tester.enterText(
        find.byKey(const ValueKey('template-deploy-ids')),
        tooMany,
      );
      await tester.tap(find.byKey(const ValueKey('template-deploy-submit')));
      await tester.pump();
      expect(api.deployCalls, isEmpty);

      // Valid normalized list (lowercase + duplicate collapsed)
      await tester.enterText(
        find.byKey(const ValueKey('template-deploy-ids')),
        'sob-1, sob-2\nsob-1',
      );
      await tester.tap(find.byKey(const ValueKey('template-deploy-submit')));
      await tester.pumpAndSettle();

      expect(api.deployCalls, hasLength(1));
      expect(api.deployCalls.single.body['deviceIds'], ['SOB-1', 'SOB-2']);
      expect(
        find.textContaining('Tổng: 2 · Thành công: 1 · Thất bại: 1'),
        findsOneWidget,
      );
      expect(
        find.textContaining('SOB-2: Không tìm thấy thiết bị'),
        findsOneWidget,
      );

      // Switch to range mode -> padLength > 8 blocked
      await tester.tap(find.byKey(const ValueKey('template-mode-range')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('template-deploy-pad')),
        '9',
      );
      await tester.tap(find.byKey(const ValueKey('template-deploy-submit')));
      await tester.pump();
      expect(api.deployCalls, hasLength(1));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('template-deploy-error')),
          matching: find.textContaining('padLength'),
        ),
        findsOneWidget,
      );

      // Range > 100 blocked
      await tester.enterText(
        find.byKey(const ValueKey('template-deploy-pad')),
        '8',
      );
      await tester.enterText(
        find.byKey(const ValueKey('template-deploy-start')),
        '1',
      );
      await tester.enterText(
        find.byKey(const ValueKey('template-deploy-end')),
        '101',
      );
      await tester.tap(find.byKey(const ValueKey('template-deploy-submit')));
      await tester.pump();
      expect(api.deployCalls, hasLength(1));

      // Valid range -> total failure rendered cleanly
      await tester.enterText(
        find.byKey(const ValueKey('template-deploy-end')),
        '2',
      );
      await tester.tap(find.byKey(const ValueKey('template-deploy-submit')));
      await tester.pumpAndSettle();
      expect(api.deployCalls, hasLength(2));
      expect(api.deployCalls[1].body, {
        'prefix': 'SOB-',
        'startRange': 1,
        'endRange': 2,
        'padLength': 8,
      });
      expect(
        find.textContaining('Tổng: 2 · Thành công: 0 · Thất bại: 2'),
        findsOneWidget,
      );
    },
  );

  testWidgets('batch generate dialog shows honest server prefix/model note', (
    tester,
  ) async {
    final api = _FakeDevicesApi();
    await tester.pumpWidget(_app(api, initialSubTab: 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sinh lô'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('batch-generate-honest-note')),
      findsOneWidget,
    );
  });
}
