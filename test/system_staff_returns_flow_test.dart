import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_order_button/screens/system_staff/system_staff_returns_screen.dart';
import 'package:smart_order_button/services/api_client.dart';
import 'package:smart_order_button/services/system_staff_api_service.dart';

typedef ReturnPage = ({
  List<Map<String, dynamic>> items,
  Map<String, dynamic> pagination,
});

class _ReturnCall {
  const _ReturnCall({
    required this.page,
    required this.pageSize,
    required this.status,
    this.search,
  });

  final int page;
  final int pageSize;
  final String status;
  final String? search;
}

class _FakeReturnsApi implements SystemStaffReturnsApi {
  final calls = <_ReturnCall>[];
  final queuedResponses = <Completer<ReturnPage>>[];
  ReturnPage Function(_ReturnCall call)? responder;

  final confirmCalls = <({String returnId, String? inspectionNote})>[];
  final queuedConfirmResponses = <Completer<Map<String, dynamic>>>[];
  Map<String, dynamic> Function(String returnId, String? inspectionNote)?
  confirmResponder;

  @override
  Future<ReturnPage> listReturnRequests({
    String status = 'PENDING_RECEIPT',
    String? search,
    int page = 1,
    int pageSize = 20,
  }) {
    final call = _ReturnCall(
      page: page,
      pageSize: pageSize,
      status: status,
      search: search,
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
  Future<Map<String, dynamic>> confirmReturnReceipt(
    String returnId, {
    String? inspectionNote,
  }) {
    confirmCalls.add((returnId: returnId, inspectionNote: inspectionNote));
    if (queuedConfirmResponses.isNotEmpty) {
      return queuedConfirmResponses.removeAt(0).future;
    }
    return Future.value(
      confirmResponder?.call(returnId, inspectionNote) ??
          {'message': 'Đã xác nhận tiếp nhận nút trả kho!'},
    );
  }
}

ReturnPage _page({
  required int page,
  required int totalPages,
  required int total,
  String? returnCode,
}) => (
  items: [
    {
      'id': 'return-$page',
      'returnId': 'return-$page',
      'returnCode': returnCode ?? 'RETURN-$page',
      'deviceId': 'DEVICE-$page',
      'rentalCode': 'RENTAL-$page',
      'customerName': 'Customer $page',
      'status': 'PENDING_RECEIPT',
    },
  ],
  pagination: {
    'page': page,
    'pageSize': 30,
    'totalPages': totalPages,
    'totalItems': total,
    'total': total,
  },
);

Widget _app(_FakeReturnsApi api) =>
    MaterialApp(home: SystemStaffReturnsScreen(api: api));

void main() {
  group('SystemStaffApiService returns contract', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().setTokens(accessToken: 'test-token');
    });

    tearDown(() {
      ApiClient().testClient = http.Client();
    });

    test('forwards paging and filters and normalizes total alias', () async {
      ApiClient().testClient = MockClient((request) async {
        expect(request.url.path, '/api/v1/rentals/returns');
        expect(request.url.queryParameters, {
          'status': 'RECEIVED',
          'page': '2',
          'pageSize': '30',
          'search': 'RETURN-31',
        });
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'return-31'},
            ],
            'pagination': {
              'page': 2,
              'pageSize': 30,
              'totalPages': 2,
              'total': 31,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final result = await SystemStaffApiService().listReturnRequests(
        status: 'RECEIVED',
        search: '  RETURN-31  ',
        page: 2,
        pageSize: 30,
      );

      expect(result.items.single['id'], 'return-31');
      expect(result.pagination['total'], 31);
      expect(result.pagination['totalItems'], 31);
    });
  });

  testWidgets('navigates server pages and resets status changes to page one', (
    tester,
  ) async {
    final api = _FakeReturnsApi()
      ..responder = (call) => _page(
        page: call.page,
        totalPages: call.status == 'RECEIVED' ? 1 : 2,
        total: call.status == 'RECEIVED' ? 1 : 31,
      );

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    expect(find.text('Trang 1 / 2 · 31 phiếu'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('returns-next-page')));
    await tester.pumpAndSettle();
    expect(api.calls.last.page, 2);
    expect(api.calls.last.pageSize, 30);
    expect(api.calls.last.status, 'PENDING_RECEIPT');
    expect(find.textContaining('RETURN-2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('returns-status-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã nhận').last);
    await tester.pumpAndSettle();

    expect(api.calls.last.page, 1);
    expect(api.calls.last.status, 'RECEIVED');
    expect(find.text('Trang 1 / 1 · 1 phiếu'), findsOneWidget);
  });

  testWidgets('debounces search and ignores an older success completion', (
    tester,
  ) async {
    final initial = Completer<ReturnPage>();
    final settled = Completer<ReturnPage>();
    final api = _FakeReturnsApi()..queuedResponses.addAll([initial, settled]);

    await tester.pumpWidget(_app(api));
    await tester.enterText(find.byKey(const ValueKey('returns-search')), 'RET');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(
      find.byKey(const ValueKey('returns-search')),
      'RETURN-31',
    );
    await tester.pump(const Duration(milliseconds: 349));
    expect(api.calls, hasLength(1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(api.calls, hasLength(2));
    expect(api.calls.last.search, 'RETURN-31');
    expect(api.calls.last.page, 1);

    settled.complete(
      _page(page: 1, totalPages: 1, total: 1, returnCode: 'CURRENT-RETURN'),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('CURRENT-RETURN'), findsOneWidget);

    initial.complete(
      _page(page: 1, totalPages: 1, total: 1, returnCode: 'STALE-RETURN'),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('CURRENT-RETURN'), findsOneWidget);
    expect(find.textContaining('STALE-RETURN'), findsNothing);
  });

  testWidgets('ignores an older error and its loading completion', (
    tester,
  ) async {
    final initial = Completer<ReturnPage>();
    final current = Completer<ReturnPage>();
    final api = _FakeReturnsApi()..queuedResponses.addAll([initial, current]);

    await tester.pumpWidget(_app(api));
    await tester.enterText(find.byKey(const ValueKey('returns-search')), 'NOW');
    await tester.pump(const Duration(milliseconds: 350));
    current.complete(_page(page: 1, totalPages: 2, total: 31));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('returns-next-page')))
          .onPressed,
      isNotNull,
    );

    initial.completeError(
      ApiException(message: 'stale failure', statusCode: 500),
    );
    await tester.pumpAndSettle();
    expect(find.text('stale failure'), findsNothing);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('returns-next-page')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('keeps filters, records, and pagination reachable at 360x800', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final api = _FakeReturnsApi()
      ..responder = (call) => _page(
        page: call.page,
        totalPages: 2,
        total: 31,
        returnCode: call.page == 2 ? 'LATER-PAGE-RECORD' : null,
      );

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('returns-search')), findsOneWidget);
    expect(find.byKey(const ValueKey('returns-status-filter')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('returns-next-page')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('returns-next-page')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('LATER-PAGE-RECORD'), findsOneWidget);
  });

  test(
    'confirmReturnReceipt rejects explicit success=false envelope',
    () async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().setTokens(accessToken: 'test-token');
      addTearDown(() => ApiClient().testClient = http.Client());
      ApiClient().testClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(
          request.url.path,
          contains('/rentals/returns/ret-1/confirm-receipt'),
        );
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['inspectionNote'], 'OK note');
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Phiếu thu hồi đã được xử lý trước đó.',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final service = SystemStaffApiService();

      await expectLater(
        service.confirmReturnReceipt('ret-1', inspectionNote: '  OK note  '),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Phiếu thu hồi đã được xử lý trước đó.',
          ),
        ),
      );
    },
  );

  testWidgets(
    'confirm receipt dialog enforces 500-char limit, blocks duplicate/close in flight, and preserves note for retry',
    (tester) async {
      final api = _FakeReturnsApi();
      final firstAttempt = Completer<Map<String, dynamic>>();
      final secondAttempt = Completer<Map<String, dynamic>>();
      api.queuedConfirmResponses.addAll([firstAttempt, secondAttempt]);

      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kiểm tra & Xác nhận nhận nút'));
      await tester.pumpAndSettle();

      // Hardware vs financial label & presets exist
      expect(find.textContaining('PENDING_APPROVAL'), findsOneWidget);
      expect(find.byKey(const ValueKey('return-note-field')), findsOneWidget);
      expect(find.byKey(const ValueKey('return-preset-0')), findsOneWidget);

      // Tap preset and verify it populates note
      await tester.tap(find.byKey(const ValueKey('return-preset-1')));
      await tester.pump();
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('return-note-field')),
      );
      expect(field.maxLength, 500);

      // Enter custom >500 chars and verify truncation at 500
      final longNote = 'A' * 550;
      await tester.enterText(
        find.byKey(const ValueKey('return-note-field')),
        longNote,
      );
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('return-note-field')))
            .controller!
            .text
            .length,
        500,
      );

      final customNote = 'Trầy xước nhẹ vỏ ngoài, đủ phụ kiện';
      await tester.enterText(
        find.byKey(const ValueKey('return-note-field')),
        customNote,
      );
      await tester.pump();

      // Tap confirm twice rapidly while in-flight
      await tester.tap(find.byKey(const ValueKey('return-confirm-submit')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('return-confirm-submit')),
        warnIfMissed: false,
      );
      await tester.tap(
        find.byKey(const ValueKey('return-confirm-cancel')),
        warnIfMissed: false,
      );
      await tester.pump();

      expect(api.confirmCalls, hasLength(1));
      expect(api.confirmCalls.single.returnId, 'return-1');
      expect(api.confirmCalls.single.inspectionNote, customNote);
      expect(find.byKey(const ValueKey('return-confirm-busy')), findsOneWidget);

      // Fail first attempt -> dialog stays open with error & note preserved
      firstAttempt.completeError(
        ApiException(message: 'Kết nối tạm thời gián đoạn', statusCode: 503),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kết nối tạm thời gián đoạn'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('return-note-field')))
            .controller!
            .text,
        customNote,
      );

      // Retry -> sends exact same note once
      await tester.tap(find.byKey(const ValueKey('return-confirm-submit')));
      await tester.pump();
      expect(api.confirmCalls, hasLength(2));
      expect(api.confirmCalls[1].inspectionNote, customNote);

      secondAttempt.complete({'message': 'Đã xác nhận tiếp nhận nút trả kho!'});
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('return-note-field')), findsNothing);
      expect(find.byKey(const ValueKey('return-result-view')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('return-result-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('return-result-view')), findsNothing);
      expect(api.calls.length, greaterThanOrEqualTo(2));
    },
  );

  testWidgets(
    'displays hardware receipt and financial refund separately after confirmation and on received rows',
    (tester) async {
      final api = _FakeReturnsApi()
        ..responder = ((call) => (
          items: [
            {
              'id': 'ret-pending',
              'returnId': 'ret-pending',
              'returnCode': 'RET-001',
              'deviceId': 'BTN-101',
              'rentalCode': 'RENT-101',
              'customerName': 'Khách A',
              'status': 'PENDING_RECEIPT',
            },
            {
              'id': 'ret-done',
              'returnId': 'ret-done',
              'returnCode': 'RET-002',
              'deviceId': 'BTN-102',
              'rentalCode': 'RENT-102',
              'customerName': 'Khách B',
              'status': 'RECEIVED',
              'inspectionNote': 'Đã nhận đủ',
              'button': {'id': 'BTN-102', 'status': 'IN_WAREHOUSE'},
              'depositRefund': {
                'refundCode': 'REF-102',
                'refundAmount': 250000,
                'status': 'PENDING_APPROVAL',
              },
            },
          ],
          pagination: {
            'page': 1,
            'pageSize': 30,
            'totalPages': 1,
            'totalItems': 2,
            'total': 2,
          },
        ))
        ..confirmResponder = (returnId, note) => {
          'message': 'Đã xác nhận tiếp nhận nút trả kho!',
          'returnRequest': {
            'id': returnId,
            'returnCode': 'RET-001',
            'status': 'RECEIVED',
          },
          'button': {'id': 'BTN-101', 'status': 'AVAILABLE_IN_WAREHOUSE'},
          'movement': {
            'movementType': 'RETURN_TO_WAREHOUSE',
            'toLocation': 'KHO_TONG',
          },
          'rental': {'rentalCode': 'RENT-101', 'status': 'COMPLETED'},
          'depositRefund': {
            'refundCode': 'REF-101',
            'refundAmount': 300000,
            'status': 'PENDING_APPROVAL',
          },
        };

      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      // Confirm pending row -> stays open in result mode
      await tester.tap(find.text('Kiểm tra & Xác nhận nhận nút'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('return-confirm-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('return-result-view')), findsOneWidget);
      final hwFinder = find.byKey(const ValueKey('return-result-hardware'));
      final finFinder = find.byKey(const ValueKey('return-result-financial'));
      expect(hwFinder, findsOneWidget);
      expect(finFinder, findsOneWidget);
      expect(
        find.descendant(
          of: hwFinder,
          matching: find.textContaining('AVAILABLE_IN_WAREHOUSE'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: hwFinder,
          matching: find.textContaining('RECEIVED'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: finFinder,
          matching: find.textContaining('REF-101'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: finFinder, matching: find.textContaining('300000')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: finFinder,
          matching: find.textContaining('PENDING_APPROVAL'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('return-result-close')));
      await tester.pumpAndSettle();

      // Reopen received row -> read-only result, no confirm button
      await tester.tap(
        find.byKey(const ValueKey('return-view-result-ret-done')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('return-result-view')), findsOneWidget);
      expect(find.byKey(const ValueKey('return-confirm-submit')), findsNothing);
      expect(find.textContaining('REF-102'), findsOneWidget);
      expect(find.textContaining('IN_WAREHOUSE'), findsOneWidget);
    },
  );

  testWidgets(
    'handles absent optional hardware and refund fields without fabricating values',
    (tester) async {
      final api = _FakeReturnsApi()
        ..confirmResponder = (returnId, note) => {
          'message': 'Đã xác nhận',
          'status': 'RECEIVED',
        };

      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kiểm tra & Xác nhận nhận nút'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('return-confirm-submit')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('return-result-view')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('return-result-financial')),
          matching: find.textContaining('PENDING_APPROVAL'),
        ),
        findsNothing,
      );
      expect(find.textContaining('Chưa có thông tin hoàn cọc'), findsOneWidget);
    },
  );
}
