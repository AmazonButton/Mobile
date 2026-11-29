import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_order_button/screens/system_staff/system_staff_warranty_screen.dart';
import 'package:smart_order_button/services/api_client.dart';
import 'package:smart_order_button/services/api_config.dart';
import 'package:smart_order_button/services/system_staff_api_service.dart';
import 'package:smart_order_button/services/system_staff_warranty_events.dart';

typedef WarrantyPage = ({
  List<Map<String, dynamic>> items,
  Map<String, dynamic> pagination,
});

class _FakeWarrantyApi implements SystemStaffWarrantyApi {
  final responses = <Future<WarrantyPage>>[];
  final requestedPages = <int>[];
  int listCalls = 0;

  @override
  Future<WarrantyPage> listWarrantyTickets({
    String? status,
    String? faultGroup,
    String? deviceId,
    String? storeId,
    int page = 1,
    int pageSize = 20,
  }) {
    listCalls += 1;
    requestedPages.add(page);
    if (responses.isEmpty) {
      return Future.value(_page('fallback'));
    }
    return responses.removeAt(0);
  }

  @override
  Future<Map<String, dynamic>> getWarrantyTicket(String id) async => {};

  @override
  Future<Map<String, dynamic>> getWarrantyDevice(String deviceId) async => {};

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
  }) async => {};

  @override
  Future<Map<String, dynamic>> approveSwap(
    String id, {
    String? replacementDeviceId,
    String? adminNote,
  }) async => {};

  @override
  Future<Map<String, dynamic>> lockWarrantyDevice(
    String id, {
    String? adminNote,
  }) async => {};

  @override
  Future<Map<String, dynamic>> resolveWarrantyTicket(
    String id, {
    String? adminNote,
  }) async => {};

  @override
  Future<Map<String, dynamic>> rejectWarrantyTicket(
    String id, {
    String? adminNote,
  }) async => {};
}

class _FakeEventSource implements SystemStaffWarrantyEventSource {
  _FakeEventSource({this.subscribeError});

  final Object? subscribeError;
  int subscribeCalls = 0;
  int cancelCalls = 0;
  void Function(WarrantyEventHint hint)? _listener;
  bool _active = false;

  @override
  WarrantyEventSubscription subscribe(
    void Function(WarrantyEventHint hint) onHint,
  ) {
    subscribeCalls += 1;
    if (subscribeError case final error?) throw error;
    _listener = onHint;
    _active = true;
    return _FakeEventSubscription(() {
      if (!_active) return;
      _active = false;
      cancelCalls += 1;
    });
  }

  void emit(String id, {WarrantyEventKind kind = WarrantyEventKind.updated}) {
    if (_active) {
      _listener?.call(WarrantyEventHint(kind: kind, ticketId: id));
    }
  }
}

class _FakeEventSubscription implements WarrantyEventSubscription {
  _FakeEventSubscription(this._onCancel);

  final void Function() _onCancel;

  @override
  void cancel() => _onCancel();
}

class _FakeSocketConnection implements WarrantySocketConnection {
  final handlers = <String, void Function(dynamic payload)>{};
  int connectCalls = 0;
  int disposeCalls = 0;

  @override
  void on(String event, void Function(dynamic payload) handler) {
    handlers[event] = handler;
  }

  @override
  void connect() => connectCalls += 1;

  @override
  void dispose() => disposeCalls += 1;
}

WarrantyPage _page(
  String id, {
  String status = 'PENDING',
  Map<String, dynamic> extra = const {},
}) => (
  items: [
    {
      'id': id,
      'ticketCode': 'WT-$id',
      'deviceId': 'DEV-$id',
      'faultGroup': 'GROUP_A',
      'faultCode': 'HARDWARE_FAULT',
      'status': status,
      ...extra,
    },
  ],
  pagination: {'page': 1, 'totalPages': 1, 'totalItems': 1},
);

Widget _app(_FakeWarrantyApi api, _FakeEventSource events) => MaterialApp(
  home: SystemStaffWarrantyScreen(api: api, eventSource: events),
);

void main() {
  test(
    'production adapter configures auth, events, normalization, and disposal',
    () async {
      SharedPreferences.setMockInitialValues({});
      final apiClient = ApiClient();
      await apiClient.setTokens(accessToken: 'first-token');
      final originalBaseUrl = ApiConfig.baseUrl;
      ApiConfig.setBaseUrl(
        'https://example.test:8443/api/v1?ignored=yes#ignored',
      );
      addTearDown(() async {
        ApiConfig.setBaseUrl(originalBaseUrl);
        await apiClient.clearTokens();
      });
      final socket = _FakeSocketConnection();
      String? capturedOrigin;
      WarrantySocketAuthProvider? capturedAuth;
      final hints = <WarrantyEventHint>[];
      final source = SocketIoSystemStaffWarrantyEventSource(
        apiClient: apiClient,
        socketFactory: (origin, authProvider) {
          capturedOrigin = origin;
          capturedAuth = authProvider;
          return socket;
        },
      );

      final subscription = source.subscribe(hints.add);

      expect(capturedOrigin, 'https://example.test:8443');
      expect(capturedAuth!(), {'token': 'first-token'});
      await apiClient.setTokens(accessToken: 'rotated-token');
      expect(capturedAuth!(), {'token': 'rotated-token'});
      expect(socket.handlers.keys, {
        'WARRANTY_TICKET_CREATED',
        'WARRANTY_TICKET_UPDATED',
      });
      expect(socket.connectCalls, 1);

      socket.handlers['WARRANTY_TICKET_CREATED']!({
        'data': {'id': 'created-id', 'updatedAt': '2026-11-29T08:00:00Z'},
      });
      socket.handlers['WARRANTY_TICKET_UPDATED']!({
        'ticket': {'ticketId': 'updated-id'},
      });
      socket.handlers['WARRANTY_TICKET_UPDATED']!({'id': 'root-id'});
      socket.handlers['WARRANTY_TICKET_UPDATED']!({'data': 'invalid'});

      expect(hints.map((hint) => hint.ticketId), [
        'created-id',
        'updated-id',
        'root-id',
      ]);
      expect(hints.first.kind, WarrantyEventKind.created);
      expect(hints.first.updatedAt, DateTime.parse('2026-11-29T08:00:00Z'));

      subscription.cancel();
      subscription.cancel();
      expect(socket.disposeCalls, 1);
    },
  );

  testWidgets(
    'event hints reload through HTTP, stale completions lose, and disposal cancels once',
    (tester) async {
      final older = Completer<WarrantyPage>();
      final newest = Completer<WarrantyPage>();
      final api = _FakeWarrantyApi()
        ..responses.addAll([
          Future.value(_page('initial')),
          older.future,
          newest.future,
        ]);
      final events = _FakeEventSource();

      await tester.pumpWidget(_app(api, events));
      await tester.pump();
      expect(events.subscribeCalls, 1);
      expect(find.textContaining('DEV-initial'), findsOneWidget);

      events.emit('ticket-1', kind: WarrantyEventKind.created);
      events.emit('ticket-1');
      await tester.pump();
      expect(api.listCalls, 3);

      newest.complete(_page('newest'));
      await tester.pump();
      expect(find.textContaining('DEV-newest'), findsOneWidget);

      older.complete(_page('older'));
      await tester.pump();
      expect(find.textContaining('DEV-newest'), findsOneWidget);
      expect(find.textContaining('DEV-older'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(events.cancelCalls, 1);
      events.emit('after-dispose');
      expect(api.listCalls, 3);
    },
  );

  testWidgets('realtime subscription failure does not block manual refresh', (
    tester,
  ) async {
    final api = _FakeWarrantyApi()
      ..responses.addAll([
        Future.value(_page('initial')),
        Future.value(_page('refreshed')),
      ]);
    final events = _FakeEventSource(subscribeError: StateError('offline'));

    await tester.pumpWidget(_app(api, events));
    await tester.pump();
    expect(find.textContaining('DEV-initial'), findsOneWidget);

    await tester.tap(find.byTooltip('Làm mới'));
    await tester.pump();
    expect(find.textContaining('DEV-refreshed'), findsOneWidget);
    expect(api.listCalls, 2);
  });

  testWidgets('event refresh recovers when the active last page disappears', (
    tester,
  ) async {
    final api = _FakeWarrantyApi()
      ..responses.addAll([
        Future.value((
          items: _page('page-2').items,
          pagination: {'page': 2, 'totalPages': 2, 'totalItems': 2},
        )),
        Future.value((
          items: <Map<String, dynamic>>[],
          pagination: {'page': 2, 'totalPages': 1, 'totalItems': 1},
        )),
        Future.value(_page('recovered')),
      ]);
    final events = _FakeEventSource();

    await tester.pumpWidget(_app(api, events));
    await tester.pumpAndSettle();
    expect(find.textContaining('DEV-page-2'), findsOneWidget);

    events.emit('removed-ticket');
    await tester.pumpAndSettle();

    expect(api.requestedPages, [1, 2, 1]);
    expect(find.textContaining('DEV-recovered'), findsOneWidget);
  });

  testWidgets(
    'financial values remain separate from technical status at small scaled viewport',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = _FakeWarrantyApi()
        ..responses.add(
          Future.value(
            _page(
              'money',
              status: 'RESOLVED',
              extra: {
                'depositAmount': 2000000,
                'deductionPercent': 30,
                'deductionAmount': 600000,
                'refundAmount': 1400000,
              },
            ),
          ),
        );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: _app(api, _FakeEventSource()),
        ),
      );
      await tester.pump();

      expect(find.text('RESOLVED'), findsOneWidget);
      expect(find.textContaining('Tiền cọc: 2.000.000 ₫'), findsOneWidget);
      expect(find.textContaining('Khấu trừ: 30%'), findsOneWidget);
      expect(find.textContaining('Tiền khấu trừ: 600.000 ₫'), findsOneWidget);
      expect(find.textContaining('Tiền hoàn trả: 1.400.000 ₫'), findsOneWidget);
      expect(find.text('PENDING_APPROVAL'), findsNothing);
      expect(find.text('PENDING_PAYOUT'), findsNothing);
      expect(find.text('REFUNDED'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('partial financial results label unavailable values', (
    tester,
  ) async {
    final api = _FakeWarrantyApi()
      ..responses.add(
        Future.value(_page('partial', extra: {'depositAmount': 500000})),
      );

    await tester.pumpWidget(_app(api, _FakeEventSource()));
    await tester.pump();

    expect(find.textContaining('Tiền cọc: 500.000 ₫'), findsOneWidget);
    expect(find.textContaining('Khấu trừ: Chưa có'), findsOneWidget);
    expect(find.textContaining('Tiền khấu trừ: Chưa có'), findsOneWidget);
    expect(find.textContaining('Tiền hoàn trả: Chưa có'), findsOneWidget);
  });
}
