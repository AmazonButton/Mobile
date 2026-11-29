import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_order_button/screens/system_staff/system_staff_warranty_screen.dart';
import 'package:smart_order_button/services/api_client.dart';
import 'package:smart_order_button/services/system_staff_api_service.dart';

typedef WarrantyPage = ({
  List<Map<String, dynamic>> items,
  Map<String, dynamic> pagination,
});

class _WarrantyCall {
  const _WarrantyCall({
    required this.page,
    required this.pageSize,
    this.status,
    this.faultGroup,
    this.deviceId,
    this.storeId,
  });

  final int page;
  final int pageSize;
  final String? status;
  final String? faultGroup;
  final String? deviceId;
  final String? storeId;
}

class _FakeWarrantyApi implements SystemStaffWarrantyApi {
  final calls = <_WarrantyCall>[];
  final queuedResponses = <Completer<WarrantyPage>>[];
  WarrantyPage Function(_WarrantyCall call)? responder;
  int approveSwapCalls = 0;
  final createCalls = <Map<String, dynamic>>[];
  Completer<Map<String, dynamic>>? pendingCreate;
  Object? createError;
  void Function()? onResolve;

  @override
  Future<WarrantyPage> listWarrantyTickets({
    String? status,
    String? faultGroup,
    String? deviceId,
    String? storeId,
    int page = 1,
    int pageSize = 20,
  }) {
    final call = _WarrantyCall(
      page: page,
      pageSize: pageSize,
      status: status,
      faultGroup: faultGroup,
      deviceId: deviceId,
      storeId: storeId,
    );
    calls.add(call);
    if (queuedResponses.isNotEmpty) {
      return queuedResponses.removeAt(0).future;
    }
    return Future.value(
      responder?.call(call) ?? _page(page: page, totalPages: 1, total: 1),
    );
  }

  @override
  Future<Map<String, dynamic>> getWarrantyTicket(String id) async => {};

  @override
  Future<Map<String, dynamic>> getWarrantyDevice(String deviceId) async => {
    'warrantyUntil': '2027-01-01T00:00:00.000Z',
  };

  @override
  Future<Map<String, dynamic>> updateWarrantyDeviceBehavior(
    String deviceId, {
    required String clickBehavior,
    required int holdDurationMs,
  }) async => {};

  @override
  Future<Map<String, dynamic>> extendWarrantyDevice(
    String deviceId, {
    required int months,
  }) async => {};

  @override
  Future<Map<String, dynamic>> createWarrantyTicket({
    required String deviceId,
    required String faultGroup,
    required String faultCode,
    String? storeId,
    required int depositAmount,
    required int deductionPercent,
    String? inspectionNote,
  }) async {
    createCalls.add({
      'deviceId': deviceId,
      'faultGroup': faultGroup,
      'faultCode': faultCode,
      'storeId': storeId,
      'depositAmount': depositAmount,
      'deductionPercent': deductionPercent,
      'inspectionNote': inspectionNote,
    });
    if (createError case final error?) throw error;
    return pendingCreate?.future ?? {'id': 'ticket-created'};
  }

  @override
  Future<Map<String, dynamic>> approveSwap(
    String id, {
    String? replacementDeviceId,
    String? adminNote,
  }) async {
    approveSwapCalls += 1;
    return {};
  }

  @override
  Future<Map<String, dynamic>> lockWarrantyDevice(
    String id, {
    String? adminNote,
  }) async => {};

  @override
  Future<Map<String, dynamic>> resolveWarrantyTicket(
    String id, {
    String? adminNote,
  }) async {
    onResolve?.call();
    return {};
  }

  @override
  Future<Map<String, dynamic>> rejectWarrantyTicket(
    String id, {
    String? adminNote,
  }) async => {};
}

WarrantyPage _page({
  required int page,
  required int totalPages,
  required int total,
  String? deviceId,
  int itemCount = 1,
}) => (
  items: List.generate(itemCount, (index) {
    final position = index + 1;
    return {
      'id': 'ticket-$page-$position',
      'ticketCode': 'WT-$page-$position',
      'deviceId': deviceId ?? 'DEVICE-$page-$position',
      'faultGroup': 'GROUP_A',
      'faultCode': 'HARDWARE_FAULT',
      'status': 'PENDING',
    };
  }),
  pagination: {
    'page': page,
    'totalPages': totalPages,
    'totalItems': total,
    'total': total,
  },
);

Widget _app(_FakeWarrantyApi api) =>
    MaterialApp(home: SystemStaffWarrantyScreen(api: api));

Finder _listScroll() => find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

void main() {
  group('SystemStaffApiService warranty contract', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().setTokens(accessToken: 'test-token');
    });

    tearDown(() {
      ApiClient().testClient = http.Client();
    });

    test(
      'sends every supported list filter and normalizes total fields',
      () async {
        ApiClient().testClient = MockClient((request) async {
          expect(request.url.path, '/api/v1/warranty/tickets');
          expect(request.url.queryParameters, {
            'page': '3',
            'pageSize': '20',
            'status': 'PENDING',
            'faultGroup': 'GROUP_B',
            'deviceId': 'DEV-7',
            'storeId': '2002',
          });
          return http.Response(
            jsonEncode({
              'data': [
                {'id': 'ticket-41'},
              ],
              'pagination': {'page': 3, 'totalPages': 3, 'total': 41},
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final result = await SystemStaffApiService().listWarrantyTickets(
          page: 3,
          pageSize: 20,
          status: ' PENDING ',
          faultGroup: ' GROUP_B ',
          deviceId: ' DEV-7 ',
          storeId: ' 2002 ',
        );

        expect(result.items.single['id'], 'ticket-41');
        expect(result.pagination['total'], 41);
        expect(result.pagination['totalItems'], 41);
      },
    );

    test('normalizes a totalItems-only warranty response locally', () async {
      ApiClient().testClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'ticket-1'},
            ],
            'pagination': {'page': 1, 'totalPages': 2, 'totalItems': 21},
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final result = await SystemStaffApiService().listWarrantyTickets();

      expect(result.pagination['totalItems'], 21);
      expect(result.pagination['total'], 21);
    });

    test(
      'creates a ticket with the exact normalized backend payload',
      () async {
        ApiClient().testClient = MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/v1/warranty/tickets');
          expect(jsonDecode(request.body), {
            'deviceId': 'SOB-000003',
            'faultGroup': 'GROUP_D',
            'faultCode': 'WATER_DAMAGE',
            'storeId': '2002',
            'depositAmount': 1500000,
            'deductionPercent': 80,
            'inspectionNote': 'Ngấm nước',
          });
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 'ticket-42'},
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final result = await SystemStaffApiService().createWarrantyTicket(
          deviceId: ' sob-000003 ',
          faultGroup: 'GROUP_D',
          faultCode: 'WATER_DAMAGE',
          storeId: ' 2002 ',
          depositAmount: 1500000,
          deductionPercent: 80,
          inspectionNote: ' Ngấm nước ',
        );

        expect(result, {'id': 'ticket-42'});
      },
    );

    test('omits blank optional strings and rejects explicit failure', () async {
      ApiClient().testClient = MockClient((request) async {
        expect(jsonDecode(request.body), {
          'deviceId': 'DEV-7',
          'faultGroup': 'GROUP_A',
          'faultCode': 'LOW_BATTERY',
          'depositAmount': 0,
          'deductionPercent': 0,
        });
        return http.Response(
          jsonEncode({'success': false, 'message': 'Không thể tạo phiếu'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await expectLater(
        SystemStaffApiService().createWarrantyTicket(
          deviceId: ' dev-7 ',
          faultGroup: 'GROUP_A',
          faultCode: 'LOW_BATTERY',
          storeId: ' ',
          depositAmount: 0,
          deductionPercent: 0,
          inspectionNote: '',
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Không thể tạo phiếu',
          ),
        ),
      );
    });
  });

  group('SystemStaffWarrantyScreen', () {
    testWidgets('loads 20 records and reaches every server page', (
      tester,
    ) async {
      final api = _FakeWarrantyApi()
        ..responder = (call) => _page(
          page: call.page,
          totalPages: 3,
          total: 41,
          itemCount: call.page < 3 ? 20 : 1,
        );
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      expect(api.calls.single.pageSize, 20);
      expect(find.text('DEVICE-1-1 · WT-1-1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('DEVICE-1-20 · WT-1-20'),
        400,
        scrollable: _listScroll(),
      );
      expect(find.text('DEVICE-1-20 · WT-1-20'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('warranty-next-page')),
        400,
        scrollable: _listScroll(),
      );
      expect(find.text('Trang 1 / 3 · 41 phiếu'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('warranty-previous-page')),
            )
            .onPressed,
        isNull,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('warranty-next-page')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-next-page')));
      await tester.pumpAndSettle();
      expect(find.text('Trang 2 / 3 · 41 phiếu'), findsOneWidget);
      expect(find.text('DEVICE-2-20 · WT-2-20'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 10000));
      await tester.pumpAndSettle();
      expect(find.text('DEVICE-2-1 · WT-2-1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('warranty-next-page')),
        400,
        scrollable: _listScroll(),
      );
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('warranty-previous-page')),
            )
            .onPressed,
        isNotNull,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('warranty-next-page')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-next-page')));
      await tester.pumpAndSettle();
      expect(find.text('Trang 3 / 3 · 41 phiếu'), findsOneWidget);
      expect(find.text('DEVICE-3-1 · WT-3-1'), findsOneWidget);
      expect(
        tester.widgetList<IconButton>(find.byType(IconButton)).last.onPressed,
        isNull,
      );
    });

    testWidgets('disables both pagination controls while a page loads', (
      tester,
    ) async {
      final pendingPage = Completer<WarrantyPage>();
      final api = _FakeWarrantyApi()
        ..responder = (call) =>
            _page(page: call.page, totalPages: 3, total: 41, itemCount: 20);
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      api.queuedResponses.add(pendingPage);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('warranty-next-page')),
        400,
        scrollable: _listScroll(),
      );

      await tester.tap(find.byKey(const ValueKey('warranty-next-page')));
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, 10000));
      await tester.pump();

      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('warranty-previous-page')),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('warranty-next-page')),
            )
            .onPressed,
        isNull,
      );

      pendingPage.complete(
        _page(page: 2, totalPages: 3, total: 41, itemCount: 20),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('warranty-next-page')),
        400,
        scrollable: _listScroll(),
      );
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('warranty-previous-page')),
            )
            .onPressed,
        isNotNull,
      );
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('warranty-next-page')),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('a failed page request keeps the current page stable', (
      tester,
    ) async {
      final initial = Completer<WarrantyPage>();
      final failedPage = Completer<WarrantyPage>();
      final api = _FakeWarrantyApi()
        ..queuedResponses.addAll([initial, failedPage]);
      await tester.pumpWidget(_app(api));
      await tester.pump();
      initial.complete(_page(page: 1, totalPages: 2, total: 21));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('warranty-next-page')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-next-page')));
      await tester.pump();
      failedPage.completeError(
        ApiException(message: 'page failure', statusCode: 500),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Trang 1 / 2'), findsOneWidget);
      expect(find.text('page failure'), findsOneWidget);
      expect(find.textContaining('DEVICE-1'), findsOneWidget);
    });

    testWidgets('a failed filter reload never relabels old tickets', (
      tester,
    ) async {
      final failedFilter = Completer<WarrantyPage>();
      final api = _FakeWarrantyApi()
        ..responder = (call) =>
            _page(page: 1, totalPages: 3, total: 41, itemCount: 20);
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      expect(find.text('DEVICE-1-1 · WT-1-1'), findsOneWidget);
      api.queuedResponses.add(failedFilter);

      await tester.tap(find.byKey(const ValueKey('warranty-status-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chờ xử lý').last);
      await tester.pump();

      expect(find.text('DEVICE-1-1 · WT-1-1'), findsNothing);
      expect(find.text('Trang 1 / 1 · 0 phiếu'), findsOneWidget);
      failedFilter.completeError(
        ApiException(message: 'filter failure', statusCode: 500),
      );
      await tester.pumpAndSettle();

      expect(find.text('DEVICE-1-1 · WT-1-1'), findsNothing);
      expect(find.text('Trang 1 / 1 · 0 phiếu'), findsOneWidget);
      expect(find.text('filter failure'), findsOneWidget);
    });

    testWidgets(
      'each supported filter resets to page one and sends trimmed values',
      (tester) async {
        final api = _FakeWarrantyApi()
          ..responder = (call) =>
              _page(page: call.page, totalPages: 3, total: 41);
        await tester.pumpWidget(_app(api));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Trang sau'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('warranty-status-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chờ xử lý').last);
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.status, 'PENDING');

        await tester.tap(find.byKey(const ValueKey('warranty-group-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nhóm B').last);
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.faultGroup, 'GROUP_B');

        await tester.enterText(
          find.byKey(const ValueKey('warranty-device-filter')),
          ' DEV-7 ',
        );
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.deviceId, 'DEV-7');

        await tester.enterText(
          find.byKey(const ValueKey('warranty-store-filter')),
          ' 2002 ',
        );
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.storeId, '2002');

        await tester.tap(find.byKey(const ValueKey('warranty-status-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mọi trạng thái').last);
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.status, isNull);
        expect(api.calls.last.faultGroup, 'GROUP_B');
        expect(api.calls.last.deviceId, 'DEV-7');
        expect(api.calls.last.storeId, '2002');

        await tester.tap(find.byKey(const ValueKey('warranty-group-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mọi nhóm lỗi').last);
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.status, isNull);
        expect(api.calls.last.faultGroup, isNull);
        expect(api.calls.last.deviceId, 'DEV-7');
        expect(api.calls.last.storeId, '2002');

        await tester.enterText(
          find.byKey(const ValueKey('warranty-device-filter')),
          '',
        );
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.status, isNull);
        expect(api.calls.last.faultGroup, isNull);
        expect(api.calls.last.deviceId, isNull);
        expect(api.calls.last.storeId, '2002');

        await tester.enterText(
          find.byKey(const ValueKey('warranty-store-filter')),
          '',
        );
        await tester.pumpAndSettle();
        expect(api.calls.last.page, 1);
        expect(api.calls.last.status, isNull);
        expect(api.calls.last.faultGroup, isNull);
        expect(api.calls.last.deviceId, isNull);
        expect(api.calls.last.storeId, isNull);
      },
    );

    testWidgets('an older success cannot replace a newer filtered result', (
      tester,
    ) async {
      final older = Completer<WarrantyPage>();
      final newer = Completer<WarrantyPage>();
      final api = _FakeWarrantyApi()..queuedResponses.addAll([older, newer]);
      await tester.pumpWidget(_app(api));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('warranty-status-filter')));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Chờ xử lý').last);
      await tester.pump();
      newer.complete(
        _page(page: 1, totalPages: 1, total: 1, deviceId: 'NEWEST'),
      );
      await tester.pumpAndSettle();
      expect(find.text('NEWEST · WT-1-1'), findsOneWidget);

      older.complete(
        _page(page: 1, totalPages: 5, total: 99, deviceId: 'STALE'),
      );
      await tester.pumpAndSettle();
      expect(find.text('NEWEST · WT-1-1'), findsOneWidget);
      expect(find.text('STALE · WT-1-1'), findsNothing);
      expect(find.text('Trang 1 / 1 · 1 phiếu'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('an older failure cannot show an error after newer success', (
      tester,
    ) async {
      final older = Completer<WarrantyPage>();
      final newer = Completer<WarrantyPage>();
      final api = _FakeWarrantyApi()..queuedResponses.addAll([older, newer]);
      await tester.pumpWidget(_app(api));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('warranty-status-filter')));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Chờ xử lý').last);
      await tester.pump();
      newer.complete(
        _page(page: 1, totalPages: 1, total: 1, deviceId: 'NEWEST'),
      );
      await tester.pumpAndSettle();

      older.completeError(
        ApiException(message: 'stale failure', statusCode: 500),
      );
      await tester.pumpAndSettle();
      expect(find.text('NEWEST · WT-1-1'), findsOneWidget);
      expect(find.text('stale failure'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('completion after disposal is discarded', (tester) async {
      final pending = Completer<WarrantyPage>();
      final api = _FakeWarrantyApi()..queuedResponses.add(pending);
      await tester.pumpWidget(_app(api));
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());

      pending.complete(_page(page: 1, totalPages: 1, total: 1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('an action reload preserves the active page and filters', (
      tester,
    ) async {
      final api = _FakeWarrantyApi()
        ..responder = (call) =>
            _page(page: call.page, totalPages: 3, total: 41);
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('warranty-status-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chờ xử lý').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-group-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhóm A').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('warranty-device-filter')),
        ' DEV-7 ',
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('warranty-store-filter')),
        ' 2002 ',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('warranty-next-page')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-next-page')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-swap-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-swap-confirm')));
      await tester.pumpAndSettle();

      expect(api.approveSwapCalls, 1);
      expect(api.calls.last.page, 2);
      expect(api.calls.last.status, 'PENDING');
      expect(api.calls.last.faultGroup, 'GROUP_A');
      expect(api.calls.last.deviceId, 'DEV-7');
      expect(api.calls.last.storeId, '2002');
      expect(find.textContaining('Trang 2 / 3'), findsOneWidget);
    });

    testWidgets('an action reload recovers a removed last page once', (
      tester,
    ) async {
      var afterAction = false;
      final api = _FakeWarrantyApi()
        ..responder = (call) {
          if (afterAction && call.page == 3) {
            return _page(page: 3, totalPages: 2, total: 40, itemCount: 0);
          }
          return _page(
            page: call.page,
            totalPages: afterAction ? 2 : 3,
            total: afterAction ? 40 : 41,
            itemCount: call.page < 3 ? 20 : 1,
          );
        }
        ..onResolve = () => afterAction = true;
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('warranty-next-page')),
        400,
        scrollable: _listScroll(),
      );
      await tester.tap(find.byKey(const ValueKey('warranty-next-page')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-next-page')));
      await tester.pumpAndSettle();
      expect(find.text('Trang 3 / 3 · 41 phiếu'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('warranty-resolve-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-resolve-confirm')));
      await tester.pumpAndSettle();

      expect(api.calls.map((call) => call.page), [1, 2, 3, 3, 2]);
      expect(find.text('DEVICE-2-1 · WT-2-1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('warranty-next-page')),
        400,
        scrollable: _listScroll(),
      );
      expect(find.text('Trang 2 / 2 · 40 phiếu'), findsOneWidget);
    });

    testWidgets(
      'create form enforces curated group policy and local validation',
      (tester) async {
        final api = _FakeWarrantyApi();
        await tester.pumpWidget(_app(api));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Lập phiếu'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
        await tester.pump();
        expect(find.text('Vui lòng nhập mã thiết bị.'), findsOneWidget);
        expect(api.createCalls, isEmpty);

        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-device')),
          ' dev-7 ',
        );
        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-deposit')),
          'not-a-number',
        );
        await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
        await tester.pump();
        expect(find.text('Tiền cọc phải là số nguyên VND.'), findsOneWidget);
        expect(api.createCalls, isEmpty);

        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-deposit')),
          '-1',
        );
        await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
        await tester.pump();
        expect(find.text('Tiền cọc không được âm.'), findsOneWidget);
        expect(api.createCalls, isEmpty);

        String deductionValue() => tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('warranty-create-deduction')),
            )
            .controller!
            .text;
        const allFaultCodes = [
          'LOW_BATTERY',
          'BUTTON_STUCK',
          'HARDWARE_FAULT',
          'WIFI_CHANGED',
          'CHILD_SPAM_DETECTED',
          'TIER_C_SHELL_CRACK_30%',
          'WATER_DAMAGE',
          'FIRE_HEAT_DAMAGE',
          'PCB_CRUSHED',
          'DEVICE_LOST',
        ];
        Future<void> expectFaultOptions(List<String> expected) async {
          await tester.tap(find.byKey(const ValueKey('warranty-create-fault')));
          await tester.pumpAndSettle();
          for (final code in expected) {
            expect(find.text(code), findsWidgets);
          }
          for (final code in allFaultCodes.where(
            (code) => !expected.contains(code),
          )) {
            expect(find.text(code), findsNothing);
          }
          await tester.tap(find.text(expected.first).last);
          await tester.pumpAndSettle();
        }

        await expectFaultOptions([
          'LOW_BATTERY',
          'BUTTON_STUCK',
          'HARDWARE_FAULT',
        ]);
        expect(deductionValue(), '0');

        await tester.tap(find.byKey(const ValueKey('warranty-create-group')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nhóm B · 0%').last);
        await tester.pumpAndSettle();
        await expectFaultOptions(['WIFI_CHANGED', 'CHILD_SPAM_DETECTED']);
        expect(deductionValue(), '0');

        await tester.tap(find.byKey(const ValueKey('warranty-create-group')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nhóm C · 30%').last);
        await tester.pumpAndSettle();
        await expectFaultOptions(['TIER_C_SHELL_CRACK_30%']);
        expect(deductionValue(), '30');

        await tester.tap(find.byKey(const ValueKey('warranty-create-group')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nhóm D · 70–100%').last);
        await tester.pumpAndSettle();
        expect(deductionValue(), '100');
        await expectFaultOptions([
          'WATER_DAMAGE',
          'FIRE_HEAT_DAMAGE',
          'PCB_CRUSHED',
          'DEVICE_LOST',
        ]);

        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-deposit')),
          '0',
        );
        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-deduction')),
          '69',
        );
        await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
        await tester.pump();
        expect(
          find.text('Nhóm D chỉ cho phép khấu trừ từ 70 đến 100%.'),
          findsOneWidget,
        );
        expect(api.createCalls, isEmpty);

        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-deduction')),
          '80',
        );
        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-store')),
          'store-2',
        );
        await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
        await tester.pump();
        expect(find.text('Mã cửa hàng chỉ được chứa chữ số.'), findsOneWidget);
        expect(find.text('store-2'), findsOneWidget);
        expect(api.createCalls, isEmpty);

        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-store')),
          '',
        );
        await tester.enterText(
          find.byKey(const ValueKey('warranty-create-deduction')),
          '101',
        );
        await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
        await tester.pump();
        expect(
          find.text('Nhóm D chỉ cho phép khấu trừ từ 70 đến 100%.'),
          findsOneWidget,
        );
        expect(api.createCalls, isEmpty);
      },
    );

    testWidgets('submits a complete non-default Group D classification', (
      tester,
    ) async {
      final api = _FakeWarrantyApi();
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lập phiếu'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-device')),
        ' dev-9 ',
      );
      await tester.tap(find.byKey(const ValueKey('warranty-create-group')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhóm D · 70–100%').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-create-fault')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PCB_CRUSHED').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-store')),
        ' 2002 ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-deposit')),
        '1500000',
      );
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-deduction')),
        '85',
      );
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-note')),
        ' Vỡ bo mạch ',
      );

      await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
      await tester.pumpAndSettle();

      expect(api.createCalls.single, {
        'deviceId': ' dev-9 ',
        'faultGroup': 'GROUP_D',
        'faultCode': 'PCB_CRUSHED',
        'storeId': ' 2002 ',
        'depositAmount': 1500000,
        'deductionPercent': 85,
        'inspectionNote': ' Vỡ bo mạch ',
      });
    });

    testWidgets('create form is single-flight and preserves values for retry', (
      tester,
    ) async {
      final firstAttempt = Completer<Map<String, dynamic>>();
      final api = _FakeWarrantyApi()..pendingCreate = firstAttempt;
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lập phiếu'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-device')),
        ' dev-7 ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-store')),
        ' 2002 ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('warranty-create-note')),
        ' giữ nguyên ',
      );

      await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
      await tester.pump();
      expect(api.createCalls, hasLength(1));
      expect(find.text('Đang tạo…'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('warranty-create-submit')),
            )
            .onPressed,
        isNull,
      );

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Lập phiếu bảo hành'), findsOneWidget);
      expect(find.text('Đang tạo…'), findsOneWidget);
      expect(api.createCalls, hasLength(1));

      firstAttempt.completeError(
        ApiException(message: 'Mạng tạm lỗi', statusCode: 503),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mạng tạm lỗi'), findsOneWidget);
      final liveRegion = tester.widget<Semantics>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('warranty-create-error')),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(liveRegion.properties.liveRegion, isTrue);
      expect(find.text(' dev-7 '), findsOneWidget);
      expect(find.text(' 2002 '), findsOneWidget);
      expect(find.text(' giữ nguyên '), findsOneWidget);

      api.pendingCreate = null;
      await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
      await tester.pumpAndSettle();
      expect(api.createCalls, hasLength(2));
      expect(api.createCalls.last, {
        'deviceId': ' dev-7 ',
        'faultGroup': 'GROUP_A',
        'faultCode': 'LOW_BATTERY',
        'storeId': ' 2002 ',
        'depositAmount': 0,
        'deductionPercent': 0,
        'inspectionNote': ' giữ nguyên ',
      });
      expect(find.text('Đã tạo phiếu bảo hành thành công!'), findsOneWidget);
      expect(api.calls, hasLength(2));
    });

    testWidgets('create form stays reachable at 360x800 and text scale 1.3', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = _FakeWarrantyApi();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.3),
              viewInsets: EdgeInsets.only(bottom: 240),
            ),
            child: SystemStaffWarrantyScreen(api: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lập phiếu'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final device = find.byKey(const ValueKey('warranty-create-device'));
      await tester.tap(device);
      await tester.showKeyboard(device);
      await tester.pumpAndSettle();
      expect(device.hitTestable(), findsOneWidget);

      for (final key in const [
        'warranty-create-group',
        'warranty-create-fault',
        'warranty-create-store',
        'warranty-create-deposit',
        'warranty-create-deduction',
        'warranty-create-note',
      ]) {
        final field = find.byKey(ValueKey(key));
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        expect(field.hitTestable(), findsOneWidget, reason: key);
      }

      for (final key in const [
        'warranty-create-cancel',
        'warranty-create-submit',
      ]) {
        final action = find.byKey(ValueKey(key));
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget, reason: key);
      }

      await tester.tap(find.byKey(const ValueKey('warranty-create-submit')));
      await tester.pump();
      await tester.ensureVisible(find.text('Vui lòng nhập mã thiết bị.'));
      await tester.pumpAndSettle();
      expect(find.text('Vui lòng nhập mã thiết bị.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('warranty-create-submit')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('filters and pagination fit 360x800 at text scale 1.3', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = _FakeWarrantyApi()
        ..responder = (call) =>
            _page(page: call.page, totalPages: 2, total: 21);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.3),
            ),
            child: SystemStaffWarrantyScreen(api: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Mã thiết bị'), findsOneWidget);
      expect(find.text('Mã cửa hàng'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('warranty-status-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chờ xử lý').last);
      await tester.pumpAndSettle();
      expect(api.calls.last.status, 'PENDING');
      expect(api.calls.last.page, 1);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Trang trước'), findsOneWidget);
      expect(find.byTooltip('Trang sau'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
