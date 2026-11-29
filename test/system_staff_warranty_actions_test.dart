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

class FakeWarrantyActionsApi implements SystemStaffWarrantyApi {
  FakeWarrantyActionsApi(this.items);

  final List<Map<String, dynamic>> items;
  final events = <String>[];
  Object? behaviorError;
  Object? extendError;
  Completer<Map<String, dynamic>>? pendingResolve;
  final deviceReads = <Object>[];
  final ticketReads = <Object>[];
  final resolveOutcomes = <Object?>[];
  final swapOutcomes = <Object?>[];
  final lockOutcomes = <Object?>[];
  final rejectOutcomes = <Object?>[];
  int listCalls = 0;

  @override
  Future<WarrantyPage> listWarrantyTickets({
    String? status,
    String? faultGroup,
    String? deviceId,
    String? storeId,
    int page = 1,
    int pageSize = 20,
  }) async {
    listCalls += 1;
    return (
      items: items,
      pagination: {'page': 1, 'totalPages': 1, 'totalItems': items.length},
    );
  }

  Future<Map<String, dynamic>> _outcome(List<Object?> outcomes) async {
    if (outcomes.isEmpty) return {};
    final outcome = outcomes.removeAt(0);
    if (outcome is Object && outcome is! Map<String, dynamic>) throw outcome;
    return outcome as Map<String, dynamic>? ?? {};
  }

  @override
  Future<Map<String, dynamic>> getWarrantyTicket(String id) async {
    events.add('ticket:$id');
    if (ticketReads.isEmpty) return {'id': id, 'status': 'PENDING'};
    final outcome = ticketReads.removeAt(0);
    if (outcome is Map<String, dynamic>) return outcome;
    throw outcome;
  }

  @override
  Future<Map<String, dynamic>> getWarrantyDevice(String deviceId) async {
    events.add('device:$deviceId');
    if (deviceReads.isEmpty) {
      return {'id': deviceId, 'warrantyUntil': '2027-01-01T00:00:00Z'};
    }
    final outcome = deviceReads.removeAt(0);
    if (outcome is Map<String, dynamic>) return outcome;
    throw outcome;
  }

  @override
  Future<Map<String, dynamic>> updateWarrantyDeviceBehavior(
    String deviceId, {
    required String clickBehavior,
    required int holdDurationMs,
  }) async {
    events.add('behavior:$deviceId:$clickBehavior:$holdDurationMs');
    if (behaviorError case final error?) throw error;
    return {};
  }

  @override
  Future<Map<String, dynamic>> extendWarrantyDevice(
    String deviceId, {
    required int months,
  }) async {
    events.add('extend:$deviceId:$months');
    if (extendError case final error?) throw error;
    return {};
  }

  @override
  Future<Map<String, dynamic>> approveSwap(
    String id, {
    String? replacementDeviceId,
    String? adminNote,
  }) async {
    events.add('swap:$id');
    return _outcome(swapOutcomes);
  }

  @override
  Future<Map<String, dynamic>> lockWarrantyDevice(
    String id, {
    String? adminNote,
  }) async {
    events.add('lock:$id');
    return _outcome(lockOutcomes);
  }

  @override
  Future<Map<String, dynamic>> resolveWarrantyTicket(
    String id, {
    String? adminNote,
  }) async {
    events.add('resolve:$id');
    return pendingResolve?.future ?? _outcome(resolveOutcomes);
  }

  @override
  Future<Map<String, dynamic>> rejectWarrantyTicket(
    String id, {
    String? adminNote,
  }) async {
    events.add('reject:$id');
    return _outcome(rejectOutcomes);
  }

  @override
  Future<Map<String, dynamic>> createWarrantyTicket({
    required String deviceId,
    required String faultGroup,
    required String faultCode,
    String? storeId,
    required int depositAmount,
    required int deductionPercent,
    String? inspectionNote,
  }) async => {};
}

Map<String, dynamic> ticket(
  String id,
  String group, {
  String status = 'PENDING',
}) => {
  'id': id,
  'ticketCode': 'WT-$id',
  'deviceId': 'DEV-$id',
  'faultGroup': group,
  'faultCode': 'FAULT',
  'status': status,
};

Widget app(FakeWarrantyActionsApi api) =>
    MaterialApp(home: SystemStaffWarrantyScreen(api: api));

Finder card(String id) => find.byKey(ValueKey('warranty-ticket-$id'));

Finder actionIn(String id, String key) =>
    find.descendant(of: card(id), matching: find.byKey(ValueKey(key)));

Future<void> tapAndConfirm(
  WidgetTester tester,
  String actionKey,
  String confirmKey,
) async {
  await tester.ensureVisible(find.byKey(ValueKey(actionKey)));
  await tester.tap(find.byKey(ValueKey(actionKey)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(confirmKey)));
  await tester.pump();
}

void main() {
  group('SystemStaffWarrantyApi action contract', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().setTokens(accessToken: 'test-token');
    });

    tearDown(() => ApiClient().testClient = http.Client());

    test('uses exact read and mutation paths and bodies', () async {
      final requests = <http.Request>[];
      ApiClient().testClient = MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'warrantyUntil': '2027-01-01T00:00:00Z'},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = SystemStaffApiService();

      await api.getWarrantyTicket('T 1');
      await api.getWarrantyDevice('DEV 1');
      await api.updateWarrantyDeviceBehavior(
        'DEV 1',
        clickBehavior: 'HOLD',
        holdDurationMs: 2000,
      );
      await api.extendWarrantyDevice('DEV 1', months: 6);
      await api.approveSwap(
        'T 1',
        replacementDeviceId: ' DEV 2 ',
        adminNote: ' swap ',
      );
      await api.lockWarrantyDevice('T 1', adminNote: ' lock ');
      await api.resolveWarrantyTicket('T 1', adminNote: ' resolve ');
      await api.rejectWarrantyTicket('T 1', adminNote: ' reject ');

      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'GET /api/v1/warranty/tickets/T%201',
        'GET /api/v1/devices/DEV%201',
        'PUT /api/v1/devices/DEV%201/behavior',
        'PATCH /api/v1/devices/DEV%201/extend-warranty',
        'PATCH /api/v1/warranty/tickets/T%201/approve-swap',
        'PATCH /api/v1/warranty/tickets/T%201/lock-device',
        'PATCH /api/v1/warranty/tickets/T%201/resolve',
        'PATCH /api/v1/warranty/tickets/T%201/reject',
      ]);
      expect(jsonDecode(requests[2].body), {
        'clickBehavior': 'HOLD',
        'holdDurationMs': 2000,
      });
      expect(jsonDecode(requests[3].body), {'months': 6});
      expect(jsonDecode(requests[4].body), {
        'replacementDeviceId': 'DEV 2',
        'adminNote': 'swap',
      });
      expect(jsonDecode(requests[5].body), {'adminNote': 'lock'});
      expect(jsonDecode(requests[6].body), {'adminNote': 'resolve'});
      expect(jsonDecode(requests[7].body), {'adminNote': 'reject'});
    });

    test('rejects HTTP 200 success false for every action and read', () async {
      final api = SystemStaffApiService();
      final operations = <Future<Map<String, dynamic>> Function()>[
        () => api.getWarrantyTicket('T1'),
        () => api.getWarrantyDevice('D1'),
        () => api.updateWarrantyDeviceBehavior(
          'D1',
          clickBehavior: 'HOLD',
          holdDurationMs: 2000,
        ),
        () => api.extendWarrantyDevice('D1', months: 6),
        () => api.approveSwap('T1'),
        () => api.lockWarrantyDevice('T1'),
        () => api.resolveWarrantyTicket('T1'),
        () => api.rejectWarrantyTicket('T1'),
      ];
      for (final operation in operations) {
        ApiClient().testClient = MockClient(
          (_) async => http.Response(
            jsonEncode({'success': false, 'message': 'policy conflict'}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        await expectLater(
          operation(),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              'policy conflict',
            ),
          ),
        );
      }
    });
  });

  group('SystemStaffWarrantyScreen action policy', () {
    testWidgets('shows only the backend-supported action matrix', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = FakeWarrantyActionsApi([
        ticket('A', 'GROUP_A'),
        ticket('B', 'GROUP_B'),
        ticket('C', 'GROUP_C'),
        ticket('D', 'GROUP_D'),
        ticket('S', 'GROUP_A', status: 'APPROVED_SWAP'),
        {'id': 'NO-GROUP', 'status': 'PENDING', 'deviceId': 'DEV-X'},
        {'id': 'NO-STATUS', 'faultGroup': 'GROUP_A', 'deviceId': 'DEV-Y'},
        ticket('BAD', 'GROUP_X', status: 'UNKNOWN'),
      ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();

      const mutationKeys = [
        'warranty-swap-action',
        'warranty-hold-action',
        'warranty-lock-action',
        'warranty-resolve-action',
        'warranty-reject-action',
        'warranty-extend-action',
      ];
      void expectActions(String id, Set<String> expected) {
        for (final key in mutationKeys) {
          expect(
            actionIn(id, key),
            expected.contains(key) ? findsOneWidget : findsNothing,
            reason: '$id / $key',
          );
        }
      }

      const commonPending = {
        'warranty-resolve-action',
        'warranty-reject-action',
        'warranty-extend-action',
      };
      expectActions('A', {...commonPending, 'warranty-swap-action'});
      expectActions('B', {...commonPending, 'warranty-hold-action'});
      expectActions('C', {...commonPending, 'warranty-lock-action'});
      expectActions('D', {...commonPending, 'warranty-lock-action'});
      expectActions('S', {'warranty-resolve-action'});
      expectActions('NO-GROUP', {});
      expectActions('NO-STATUS', {});
      expectActions('BAD', {});
      expect(find.textContaining('PENDING_APPROVAL'), findsNothing);
      expect(find.textContaining('hoàn cọc'), findsNothing);
    });

    testWidgets('executes swap, lock, reject, and approved-swap resolve', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = FakeWarrantyActionsApi([
        ticket('A', 'GROUP_A'),
        ticket('C', 'GROUP_C'),
        ticket('R', 'GROUP_D'),
        ticket('S', 'GROUP_B', status: 'APPROVED_SWAP'),
      ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();

      await tester.tap(actionIn('A', 'warranty-swap-action'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-swap-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(actionIn('C', 'warranty-lock-action'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-lock-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(actionIn('R', 'warranty-reject-action'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-reject-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(actionIn('S', 'warranty-resolve-action'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-resolve-confirm')));
      await tester.pumpAndSettle();

      expect(api.events, ['swap:A', 'lock:C', 'reject:R', 'resolve:S']);
    });

    testWidgets('cancel makes no call and pending action is single-flight', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')]);
      api.pendingResolve = Completer<Map<String, dynamic>>();
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('warranty-reject-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('warranty-reject-cancel')));
      await tester.pumpAndSettle();
      expect(api.events, isEmpty);

      await tapAndConfirm(
        tester,
        'warranty-resolve-action',
        'warranty-resolve-confirm',
      );
      expect(api.events, ['resolve:A']);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('warranty-resolve-action')),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(
        find.byKey(const ValueKey('warranty-resolve-action')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(api.events.where((event) => event == 'resolve:A'), hasLength(1));
      api.pendingResolve!.complete({});
      await tester.pumpAndSettle();
      expect(api.events.where((event) => event == 'resolve:A'), hasLength(1));
    });

    testWidgets('409 shows no success and leaves the action retryable', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..resolveOutcomes.addAll([
          ApiException(message: 'authoritative conflict', statusCode: 409),
          <String, dynamic>{},
        ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();

      await tapAndConfirm(
        tester,
        'warranty-resolve-action',
        'warranty-resolve-confirm',
      );
      await tester.pumpAndSettle();
      expect(api.events, ['resolve:A']);
      expect(find.text('Đã hoàn tất phiếu bảo hành.'), findsNothing);
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('warranty-resolve-action')),
            )
            .onPressed,
        isNotNull,
      );

      await tapAndConfirm(
        tester,
        'warranty-resolve-action',
        'warranty-resolve-confirm',
      );
      await tester.pumpAndSettle();
      expect(api.events.where((event) => event == 'resolve:A'), hasLength(2));
      expect(api.listCalls, 2);
    });

    testWidgets('Group B configures HOLD before resolve and stops on failure', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('B', 'GROUP_B')])
        ..behaviorError = ApiException(
          message: 'device failed',
          statusCode: 500,
        );
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();

      await tapAndConfirm(
        tester,
        'warranty-hold-action',
        'warranty-hold-confirm',
      );
      await tester.pumpAndSettle();
      expect(api.events, ['behavior:DEV-B:HOLD:2000']);
      expect(
        api.events.where((event) => event.startsWith('resolve:')),
        isEmpty,
      );
      expect(find.text('device failed'), findsOneWidget);
    });

    testWidgets('Group B applies HOLD 2000 before resolving on success', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('B', 'GROUP_B')]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();

      await tapAndConfirm(
        tester,
        'warranty-hold-action',
        'warranty-hold-confirm',
      );
      await tester.pumpAndSettle();
      expect(api.events, ['behavior:DEV-B:HOLD:2000', 'resolve:B']);
      expect(
        find.text('Đã cấu hình nhấn giữ và hoàn tất phiếu.'),
        findsOneWidget,
      );
    });

    testWidgets('uncertain extension reconciles and resolves without replay', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..extendError = ApiException(message: 'timeout', statusCode: 504)
        ..deviceReads.addAll([
          {'warrantyUntil': '2027-01-01T00:00:00Z'},
          {'warrantyUntil': '2027-07-01T00:00:00Z'},
        ])
        ..ticketReads.addAll([
          {'status': 'PENDING'},
          {'status': 'PENDING'},
        ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();

      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();

      expect(
        api.events.where((event) => event.startsWith('extend:')),
        hasLength(1),
      );
      expect(api.events.last, 'resolve:A');
      expect(
        find.text('Đã đối soát gia hạn và hoàn tất phiếu.'),
        findsOneWidget,
      );
    });

    testWidgets('uncertain extension accepts authoritative RESOLVED', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..extendError = ApiException(message: 'timeout', statusCode: 504)
        ..deviceReads.addAll([
          {'warrantyUntil': '2027-01-01T00:00:00Z'},
          {'warrantyUntil': '2027-07-01T00:00:00Z'},
        ])
        ..ticketReads.addAll([
          {'status': 'PENDING'},
          {'status': 'RESOLVED'},
        ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();
      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();

      expect(
        api.events.where((event) => event.startsWith('extend:')),
        hasLength(1),
      );
      expect(
        api.events.where((event) => event.startsWith('resolve:')),
        isEmpty,
      );
      expect(find.text('Máy chủ xác nhận phiếu đã hoàn tất.'), findsOneWidget);
    });

    testWidgets('unchanged pending state permits a full extension retry', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..extendError = ApiException(message: 'timeout', statusCode: 504)
        ..deviceReads.addAll([
          {'warrantyUntil': '2027-01-01T00:00:00Z'},
          {'warrantyUntil': '2027-01-01T00:00:00Z'},
        ])
        ..ticketReads.addAll([
          {'status': 'PENDING'},
          {'status': 'PENDING'},
        ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();
      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Gia hạn chưa được ghi nhận. Có thể thử lại.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('warranty-extend-action')),
            )
            .onPressed,
        isNotNull,
      );

      api.extendError = null;
      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();
      expect(
        api.events.where((event) => event.startsWith('extend:')),
        hasLength(2),
      );
      expect(api.events.where((event) => event == 'resolve:A'), hasLength(1));
    });

    testWidgets('unreadable reconciliation blocks until successful refresh', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..extendError = ApiException(message: 'timeout', statusCode: 504)
        ..deviceReads.addAll([
          {'warrantyUntil': '2027-01-01T00:00:00Z'},
          ApiException(message: 'read failed', statusCode: 503),
        ])
        ..ticketReads.add({'status': 'PENDING'});
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();
      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('warranty-extend-action')),
            )
            .onPressed,
        isNull,
      );
      await tester.drag(find.byType(ListView), const Offset(0, 10000));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Làm mới'));
      await tester.pumpAndSettle();
      expect(api.listCalls, 2);
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('warranty-extend-action')),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('contradictory reconciliation blocks until refresh', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..extendError = ApiException(message: 'timeout', statusCode: 504)
        ..deviceReads.addAll([
          {'warrantyUntil': '2027-01-01T00:00:00Z'},
          {'warrantyUntil': '2027-07-01T00:00:00Z'},
        ])
        ..ticketReads.addAll([
          {'status': 'PENDING'},
          {'status': 'APPROVED_SWAP'},
        ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();
      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('warranty-extend-action')),
            )
            .onPressed,
        isNull,
      );
      await tester.drag(find.byType(ListView), const Offset(0, 10000));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Làm mới'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('warranty-extend-action')),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('uncertain resolve reconciles without replaying extension', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..deviceReads.addAll([
          {'warrantyUntil': '2027-01-01T00:00:00Z'},
          {'warrantyUntil': '2027-07-01T00:00:00Z'},
        ])
        ..ticketReads.addAll([
          {'status': 'PENDING'},
          {'status': 'PENDING'},
        ])
        ..resolveOutcomes.addAll([
          ApiException(message: 'timeout', statusCode: 504),
          <String, dynamic>{},
        ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();
      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();

      expect(
        api.events.where((event) => event.startsWith('extend:')),
        hasLength(1),
      );
      expect(api.events.where((event) => event == 'resolve:A'), hasLength(2));
    });

    testWidgets('resolve failure retries resolve only, never extension', (
      tester,
    ) async {
      final api = FakeWarrantyActionsApi([ticket('A', 'GROUP_A')])
        ..deviceReads.add({'warrantyUntil': '2027-01-01T00:00:00Z'})
        ..ticketReads.add({'status': 'PENDING'})
        ..resolveOutcomes.addAll([
          ApiException(message: 'resolve failed', statusCode: 500),
          <String, dynamic>{},
        ]);
      await tester.pumpWidget(app(api));
      await tester.pumpAndSettle();
      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();
      expect(find.text('Hoàn tất gia hạn'), findsOneWidget);

      await tapAndConfirm(
        tester,
        'warranty-extend-action',
        'warranty-extend-confirm',
      );
      await tester.pumpAndSettle();
      expect(
        api.events.where((event) => event.startsWith('extend:')),
        hasLength(1),
      );
      expect(api.events.where((event) => event == 'resolve:A'), hasLength(2));
    });

    testWidgets('actions remain reachable at 360x800 and text scale 1.3', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = FakeWarrantyActionsApi([ticket('B', 'GROUP_B')]);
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

      for (final key in const [
        'warranty-hold-action',
        'warranty-resolve-action',
        'warranty-reject-action',
        'warranty-extend-action',
      ]) {
        final action = find.byKey(ValueKey(key));
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget, reason: key);
      }
      await tester.tap(find.byKey(const ValueKey('warranty-hold-action')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('warranty-hold-confirm')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
