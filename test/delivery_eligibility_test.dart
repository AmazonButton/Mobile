import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_order_button/models/address_model.dart';
import 'package:smart_order_button/models/device_model.dart';
import 'package:smart_order_button/models/order_model.dart';
import 'package:smart_order_button/providers/address_provider.dart';
import 'package:smart_order_button/providers/device_provider.dart';
import 'package:smart_order_button/providers/order_provider.dart';
import 'package:smart_order_button/screens/devices_screen.dart';
import 'package:smart_order_button/screens/orders_screen.dart';
import 'package:smart_order_button/services/api_client.dart';
import 'package:smart_order_button/services/orders_api_service.dart';
import 'package:smart_order_button/widgets/devices/device_order_sheet.dart';

class FakeOrdersApi implements OrdersApiService {
  DeliveryQuote quote = const DeliveryQuote(
    eligible: true,
    distanceMeters: 4820,
    maxDistanceMeters: 5000,
    shippingFee: 0,
    message: 'Địa chỉ nằm trong phạm vi giao hàng miễn phí',
  );
  ApiException? quoteError;
  ApiException? createError;
  final List<String> quotedDeviceIds = [];
  final List<String> quotedAddressIds = [];
  final List<String> createdDeviceIds = [];
  final List<String> createdAddressIds = [];

  @override
  Future<DeliveryQuote> getDeliveryQuote({
    required String deviceId,
    required String addressId,
  }) async {
    quotedDeviceIds.add(deviceId);
    quotedAddressIds.add(addressId);
    if (quoteError case final error?) throw error;
    return quote;
  }

  @override
  Future<Map<String, dynamic>> quickReorder({
    required String deviceId,
    required String addressId,
  }) async {
    createdDeviceIds.add(deviceId);
    createdAddressIds.add(addressId);
    if (createError case final error?) throw error;
    return {
      'success': true,
      'data': {
        'order': {
          'orderId': '101',
          'orderCode': 'ORD-101',
          'orderStatus': 'PENDING',
          'createdAt': DateTime(2026, 11, 18).toIso8601String(),
        },
      },
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ControlledQuoteApi extends FakeOrdersApi {
  final Map<String, Completer<DeliveryQuote>> pending = {};

  @override
  Future<DeliveryQuote> getDeliveryQuote({
    required String deviceId,
    required String addressId,
  }) {
    quotedDeviceIds.add(deviceId);
    quotedAddressIds.add(addressId);
    return (pending[addressId] ??= Completer<DeliveryQuote>()).future;
  }
}

class FixtureAddressProvider extends AddressProvider {
  @override
  Future<void> loadAddresses({bool force = false}) async {}
}

class FixtureDeviceProvider extends DeviceProvider {
  FixtureDeviceProvider() : super(initialDevices: const [device]);

  @override
  Future<void> loadDevices() async {}
}

class FixtureOrderProvider extends OrderProvider {
  FixtureOrderProvider(FakeOrdersApi api, {super.initialOrders})
    : super(apiService: api);

  @override
  Future<void> loadOrders({
    bool silent = false,
    bool preservePages = false,
  }) async {}
}

const device = DeviceModel(
  id: 'device-1',
  name: 'Nút bếp',
  room: 'Bếp',
  product: 'Nước',
  price: '20.000đ',
  battery: 90,
  status: DeviceStatus.online,
);

AddressModel address(String id) => AddressModel(
  id: id,
  recipientName: 'An',
  phone: '0900000000',
  addressDetail: '1 Nguyễn Huệ',
);

OrderModel completedOrder() => OrderModel(
  id: '101',
  orderCode: 'ORD-101',
  customerName: 'An',
  apartment: '1 Nguyễn Huệ',
  deviceId: device.id,
  product: device.product,
  title: '1 × ${device.product}',
  buttonName: device.name,
  price: device.price,
  rawAmount: 20000,
  rawStatus: 'DELIVERED',
  status: OrderStatus.success,
  statusText: 'Đã giao',
  time: '01/11/2026',
  createdAt: DateTime(2026, 11, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'delivery quote sends only device and address IDs and parses result',
    () async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().setTokens(accessToken: 'test-token');
      late Map<String, dynamic> body;
      ApiClient().testClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, endsWith('/orders/delivery-quote'));
        body = Map<String, dynamic>.from(jsonDecode(request.body));
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Địa chỉ nằm trong phạm vi giao hàng miễn phí',
            'data': {
              'eligible': true,
              'distanceMeters': 4820,
              'maxDistanceMeters': 5000,
              'shippingFee': 0,
              'reasonCode': null,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      addTearDown(() => ApiClient().testClient = http.Client());

      final quote = await OrdersApiService().getDeliveryQuote(
        deviceId: 'device-1',
        addressId: '42',
      );

      expect(body, {'deviceId': 'device-1', 'addressId': '42'});
      expect(quote.eligible, isTrue);
      expect(quote.distanceMeters, 4820);
      expect(quote.shippingFee, 0);
    },
  );

  test(
    'malformed delivery quotes fail closed with a stable error code',
    () async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().setTokens(accessToken: 'test-token');
      final invalidData = <dynamic>[
        {
          'eligible': true,
          'distanceMeters': 5001,
          'maxDistanceMeters': 5000,
          'shippingFee': 0,
        },
        {
          'eligible': true,
          'distanceMeters': 4.5,
          'maxDistanceMeters': 5000,
          'shippingFee': 0,
        },
        {
          'eligible': false,
          'distanceMeters': 'NaN',
          'maxDistanceMeters': 5000,
          'shippingFee': 0,
        },
        {
          'eligible': true,
          'distanceMeters': 4820,
          'maxDistanceMeters': 5000,
          'shippingFee': 1000,
        },
        <dynamic>[],
      ];
      var index = 0;
      ApiClient().testClient = MockClient(
        (_) async => http.Response(
          jsonEncode({'success': true, 'data': invalidData[index++]}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      addTearDown(() => ApiClient().testClient = http.Client());

      for (var i = 0; i < invalidData.length; i++) {
        await expectLater(
          OrdersApiService().getDeliveryQuote(
            deviceId: 'device-1',
            addressId: '42',
          ),
          throwsA(
            isA<ApiException>().having(
              (error) => error.errorCode,
              'errorCode',
              'INVALID_DELIVERY_QUOTE_RESPONSE',
            ),
          ),
        );
      }
    },
  );

  test('valid ineligible delivery quote preserves backend result', () async {
    SharedPreferences.setMockInitialValues({});
    await ApiClient().setTokens(accessToken: 'test-token');
    ApiClient().testClient = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': true,
          'message': 'Địa chỉ nằm ngoài phạm vi giao hàng 5 km',
          'data': {
            'eligible': false,
            'distanceMeters': 6310,
            'maxDistanceMeters': 5000,
            'shippingFee': 0,
            'reasonCode': 'ADDRESS_OUTSIDE_DELIVERY_AREA',
          },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    addTearDown(() => ApiClient().testClient = http.Client());

    final quote = await OrdersApiService().getDeliveryQuote(
      deviceId: device.id,
      addressId: '42',
    );

    expect(quote.eligible, isFalse);
    expect(quote.distanceMeters, 6310);
    expect(quote.reasonCode, 'ADDRESS_OUTSIDE_DELIVERY_AREA');
    expect(quote.message, 'Địa chỉ nằm ngoài phạm vi giao hàng 5 km');
  });

  test('explicitly unsuccessful quote envelope fails closed', () async {
    SharedPreferences.setMockInitialValues({});
    await ApiClient().setTokens(accessToken: 'test-token');
    ApiClient().testClient = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Không thể kiểm tra phạm vi giao hàng',
          'data': {
            'eligible': true,
            'distanceMeters': 4820,
            'maxDistanceMeters': 5000,
            'shippingFee': 0,
          },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    addTearDown(() => ApiClient().testClient = http.Client());

    await expectLater(
      OrdersApiService().getDeliveryQuote(deviceId: device.id, addressId: '42'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.errorCode,
          'errorCode',
          'INVALID_DELIVERY_QUOTE_RESPONSE',
        ),
      ),
    );
  });

  test('blank delivery quote message uses the eligible fallback', () {
    final quote = DeliveryQuote.fromResponse({
      'message': '  ',
      'data': {
        'eligible': true,
        'distanceMeters': 4820,
        'maxDistanceMeters': 5000,
        'shippingFee': 0,
      },
    });
    expect(quote.message, 'Địa chỉ nằm trong phạm vi giao hàng miễn phí');
  });

  Future<void> pumpLauncher(
    WidgetTester tester, {
    required FakeOrdersApi api,
    AddressModel? selectedAddress,
  }) async {
    final addressProvider = AddressProvider();
    if (selectedAddress != null) {
      addressProvider.selectDeliveryAddress(selectedAddress);
    }
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: addressProvider),
          ChangeNotifierProvider(create: (_) => OrderProvider(apiService: api)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDeviceOrderSheet(context, device),
                child: const Text('Mở đặt hàng'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở đặt hàng'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'eligible quote is displayed and creation reuses its address ID',
    (tester) async {
      final api = FakeOrdersApi();
      await pumpLauncher(tester, api: api, selectedAddress: address('42'));

      expect(find.text('4,82 km'), findsOneWidget);
      expect(find.text('Miễn phí giao hàng'), findsOneWidget);
      expect(api.quotedAddressIds, ['42']);

      await tester.tap(find.text('Xác nhận đặt hàng'));
      await tester.pumpAndSettle();
      expect(api.createdAddressIds, ['42']);
    },
  );

  testWidgets('outside range remains disabled and sends no create request', (
    tester,
  ) async {
    final api = FakeOrdersApi()
      ..quote = const DeliveryQuote(
        eligible: false,
        distanceMeters: 6310,
        maxDistanceMeters: 5000,
        shippingFee: 0,
        reasonCode: 'ADDRESS_OUTSIDE_DELIVERY_AREA',
        message: 'Địa chỉ nằm ngoài phạm vi giao hàng 5 km',
      );
    await pumpLauncher(tester, api: api, selectedAddress: address('42'));

    expect(
      find.text('Địa chỉ nằm ngoài phạm vi giao hàng 5 km'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Xác nhận đặt hàng'),
    );
    expect(button.onPressed, isNull);
    expect(api.createdAddressIds, isEmpty);
  });

  testWidgets('missing address fails closed without quoting or creating', (
    tester,
  ) async {
    final api = FakeOrdersApi();
    await pumpLauncher(tester, api: api);

    expect(
      find.textContaining('Vui lòng chọn hoặc thêm địa chỉ'),
      findsOneWidget,
    );
    expect(api.quotedAddressIds, isEmpty);
    expect(api.createdAddressIds, isEmpty);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Xác nhận đặt hàng'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('quote error is actionable and keeps confirmation disabled', (
    tester,
  ) async {
    final api = FakeOrdersApi()
      ..quoteError = ApiException(
        message: 'Dịch vụ khoảng cách tạm thời không khả dụng',
        statusCode: 503,
        errorCode: 'DELIVERY_DISTANCE_UNAVAILABLE',
      );
    await pumpLauncher(tester, api: api, selectedAddress: address('42'));

    expect(
      find.text('Dịch vụ khoảng cách tạm thời không khả dụng'),
      findsOneWidget,
    );
    expect(api.createdAddressIds, isEmpty);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Xác nhận đặt hàng'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets(
    'stale quote completion cannot replace or authorize the latest address',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = ControlledQuoteApi();
      final provider = AddressProvider()..selectDeliveryAddress(address('42'));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider(
              create: (_) => OrderProvider(apiService: api),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDeviceOrderSheet(context, device),
                  child: const Text('Mở đặt hàng'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở đặt hàng'));
      await tester.pump();
      await tester.pump();
      provider.selectDeliveryAddress(address('84'));
      await tester.pump();
      api.pending['84']!.complete(
        const DeliveryQuote(
          eligible: true,
          distanceMeters: 3200,
          maxDistanceMeters: 5000,
          shippingFee: 0,
          message: 'Đủ điều kiện',
        ),
      );
      await tester.pump();
      api.pending['42']!.complete(
        const DeliveryQuote(
          eligible: false,
          distanceMeters: 7000,
          maxDistanceMeters: 5000,
          shippingFee: 0,
          message: 'Phản hồi cũ',
        ),
      );
      await tester.pump();

      expect(find.text('3,20 km'), findsOneWidget);
      expect(find.text('Phản hồi cũ'), findsNothing);
      final confirm = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Xác nhận đặt hàng'),
      );
      expect(confirm.onPressed, isNotNull);
      confirm.onPressed!.call();
      await tester.pumpAndSettle();
      expect(api.createdAddressIds, ['84']);
    },
  );

  testWidgets(
    'changing address requotes and creation uses only the latest ID',
    (tester) async {
      final api = FakeOrdersApi();
      final provider = AddressProvider()..selectDeliveryAddress(address('42'));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider(
              create: (_) => OrderProvider(apiService: api),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDeviceOrderSheet(context, device),
                  child: const Text('Mở đặt hàng'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở đặt hàng'));
      await tester.pumpAndSettle();
      provider.selectDeliveryAddress(address('84'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận đặt hàng'));
      await tester.pumpAndSettle();

      expect(api.quotedAddressIds, ['42', '84']);
      expect(api.createdAddressIds, ['84']);
    },
  );

  testWidgets('backend create rejection produces no local success', (
    tester,
  ) async {
    final api = FakeOrdersApi()
      ..createError = ApiException(
        message: 'Địa chỉ giao hàng nằm ngoài phạm vi 5 km của cửa hàng.',
        statusCode: 409,
        errorCode: 'ADDRESS_OUTSIDE_DELIVERY_AREA',
      );
    var created = false;
    OrderProvider.onOrderCreated = (_) => created = true;
    addTearDown(() => OrderProvider.onOrderCreated = null);
    await pumpLauncher(tester, api: api, selectedAddress: address('42'));

    await tester.tap(find.text('Xác nhận đặt hàng'));
    await tester.pumpAndSettle();
    expect(
      find.text('Địa chỉ giao hàng nằm ngoài phạm vi 5 km của cửa hàng.'),
      findsOneWidget,
    );
    expect(created, isFalse);
  });

  testWidgets(
    'DevicesScreen quotes and creates with the same selected address ID',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = FakeOrdersApi();
      final addresses = FixtureAddressProvider()
        ..selectDeliveryAddress(address('42'));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AddressProvider>.value(value: addresses),
            ChangeNotifierProvider<DeviceProvider>(
              create: (_) => FixtureDeviceProvider(),
            ),
            ChangeNotifierProvider<OrderProvider>(
              create: (_) => FixtureOrderProvider(api),
            ),
          ],
          child: const MaterialApp(home: DevicesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Đặt 1 chạm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Kiểm tra trước khi đặt'), findsOneWidget);
      expect(api.quotedDeviceIds, [device.id]);
      expect(api.quotedAddressIds, ['42']);
      expect(api.createdAddressIds, isEmpty);

      await tester.tap(find.text('Quay lại'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Đặt 1 chạm'), findsOneWidget);

      await tester.tap(find.text('Đặt 1 chạm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Kiểm tra trước khi đặt'), findsOneWidget);
      expect(api.quotedDeviceIds, [device.id, device.id]);
      expect(api.quotedAddressIds, ['42', '42']);

      await tester.tap(find.text('Xác nhận đặt hàng'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(api.createdDeviceIds, [device.id]);
      expect(api.createdAddressIds, ['42']);
    },
  );

  testWidgets(
    'history reorder forwards selected address and fails closed without one',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<FakeOrdersApi> mount(
        AddressModel? selected, {
        ApiException? createError,
      }) async {
        final api = FakeOrdersApi()..createError = createError;
        final addresses = FixtureAddressProvider();
        if (selected != null) addresses.selectDeliveryAddress(selected);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AddressProvider>.value(value: addresses),
              ChangeNotifierProvider<OrderProvider>(
                create: (_) => FixtureOrderProvider(
                  api,
                  initialOrders: [completedOrder()],
                ),
              ),
            ],
            child: const MaterialApp(home: OrdersScreen(showBackButton: false)),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Lịch sử').first);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Đặt lại'));
        await tester.tap(find.text('Đặt lại'));
        await tester.pump();
        return api;
      }

      final selectedApi = await mount(address('42'));
      expect(find.text('Đặt lại đơn hàng?'), findsOneWidget);
      await tester.tap(find.text('Xác nhận đặt lại'));
      await tester.pump();
      expect(selectedApi.createdAddressIds, ['42']);

      await tester.pumpWidget(const SizedBox.shrink());
      final missingApi = await mount(null);
      expect(missingApi.createdAddressIds, isEmpty);
      expect(
        find.textContaining('Vui lòng chọn hoặc thêm địa chỉ'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      var created = false;
      OrderProvider.onOrderCreated = (_) => created = true;
      addTearDown(() => OrderProvider.onOrderCreated = null);
      final rejectedApi = await mount(
        address('42'),
        createError: ApiException(
          message: 'Địa chỉ giao hàng nằm ngoài phạm vi 5 km của cửa hàng.',
          statusCode: 409,
          errorCode: 'ADDRESS_OUTSIDE_DELIVERY_AREA',
        ),
      );
      await tester.tap(find.text('Xác nhận đặt lại'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(rejectedApi.createdAddressIds, ['42']);
      expect(
        find.textContaining(
          'Địa chỉ giao hàng nằm ngoài phạm vi 5 km của cửa hàng.',
        ),
        findsOneWidget,
      );
      expect(created, isFalse);
    },
  );
}
