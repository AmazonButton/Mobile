import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_order_button/models/device_model.dart';
import 'package:smart_order_button/providers/device_provider.dart';
import 'package:smart_order_button/screens/device_detail_screen.dart';
import 'package:smart_order_button/screens/store_selection_screen.dart';
import 'package:smart_order_button/services/api_client.dart';
import 'package:smart_order_button/widgets/modals/product_selection_sheet.dart';
import 'package:smart_order_button/widgets/modals/wifi_provisioning_sheet.dart';

void main() {
  late DeviceProvider provider;
  late Map<String, dynamic> device;
  http.Response response(dynamic data) => http.Response(
    jsonEncode({'success': true, 'data': data}),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiClient().setTokens(accessToken: 'test-token');
    device = {
      'deviceId': '12',
      'buttonName': 'Nút Nước Lavie Bếp Ăn E2E',
      'roomLocation': 'Kho trung tâm',
      'storeId': '7',
      'store': {'name': 'LêBảoStore'},
      'wifiSsid': 'Kitchen_Wifi',
      'batteryLevel': 100,
      'products': [
        {'productId': '88', 'productName': 'Candy Sweet', 'price': 2000},
      ],
    };
    provider = DeviceProvider(initialDevices: [DeviceModel.fromJson(device)]);
    ApiClient().testClient = MockClient((request) async {
      if (request.method == 'PUT') {
        device = {
          ...device,
          'storeId': '8',
          'store': {'name': 'Cửa hàng mới'},
          'products': [],
        };
        return response(device);
      }
      if (request.url.path.endsWith('/stores')) {
        return response([
          {'storeId': '7', 'name': 'LêBảoStore', 'status': 'ACTIVE'},
          {'storeId': '8', 'name': 'Cửa hàng mới', 'status': 'ACTIVE'},
        ]);
      }
      if (request.url.path.endsWith('/products')) return response([]);
      return response(device);
    });
  });
  tearDown(() {
    ApiClient().testClient = http.Client();
    provider.dispose();
  });

  Future<void> open(WidgetTester tester, {bool small = false}) async {
    tester.view.physicalSize = small
        ? const Size(320, 640)
        : const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(small ? 1.6 : 1)),
            child: child!,
          ),
          home: const DeviceDetailScreen(deviceId: '12'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Overview keeps detail content above the bottom-anchored order bar',
    (tester) async {
      await open(tester);

      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.text('Nút Nước Lavie Bếp Ăn E2E').last).dy,
        lessThan(100),
      );

      final deliveryRect = tester.getRect(find.text('Giao đến'));
      final orderButton = find.widgetWithText(ElevatedButton, 'Đặt 1 chạm');
      final orderButtonRect = tester.getRect(orderButton);
      final orderBarSafeArea = find
          .ancestor(of: orderButton, matching: find.byType(SafeArea))
          .first;
      final orderBarRect = tester.getRect(orderBarSafeArea);
      final viewportHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(deliveryRect.bottom, lessThan(orderButtonRect.top));
      expect(orderBarRect.bottom, closeTo(viewportHeight, 0.1));
      expect(orderButtonRect.bottom, lessThan(orderBarRect.bottom));

      final lastOverviewAction = find.text('Xóa nút khỏi tài khoản');
      await tester.scrollUntilVisible(
        lastOverviewAction,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.getRect(lastOverviewAction).bottom,
        lessThanOrEqualTo(tester.getRect(orderButton).top),
      );

      await tester.tap(orderButton);
      await tester.pumpAndSettle();
      expect(find.text('Xác nhận đặt hàng'), findsOneWidget);
    },
  );

  testWidgets('Overview omits room banner and opens the store list directly', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('LêBảoStore'), findsNWidgets(2));
    expect(find.text('Candy Sweet'), findsOneWidget);
    expect(find.text('Kho trung tâm'), findsNothing);
    expect(find.text('Kitchen_Wifi'), findsNWidgets(2));
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Xác nhận kép'), findsNothing);
    expect(find.text('VÙNG NGUY HIỂM'), findsNothing);
    await tester.ensureVisible(find.text('Đổi cửa hàng cung cấp'));
    await tester.tap(find.text('Đổi cửa hàng cung cấp'));
    await tester.pumpAndSettle();
    expect(find.byType(StoreSelectionScreen), findsOneWidget);
    expect(find.text('Cửa hàng mới'), findsOneWidget);
    expect(find.text('Xóa thiết bị'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sản phẩm gắn với nút'), findsOneWidget);
  });

  testWidgets(
    'System back returns from connection and Wi-Fi updates overview',
    (tester) async {
      await open(tester);
      await tester.ensureVisible(find.text('Cài đặt mạng Wi-Fi cho nút'));
      await tester.tap(find.text('Cài đặt mạng Wi-Fi cho nút'));
      await tester.pumpAndSettle();
      expect(find.text('Kitchen_Wifi'), findsOneWidget);
      expect(find.text('Thông tin thiết bị'), findsNothing);
      expect(find.text('Xóa thiết bị'), findsNothing);
      await tester.tap(find.text('Cấu hình mạng Wi-Fi mới'));
      await tester.pumpAndSettle();
      final sheet = tester.widget<WifiProvisioningSheet>(
        find.byType(WifiProvisioningSheet),
      );
      expect(sheet.initialSsid, 'Kitchen_Wifi');
      sheet.onConnected!('New_Wifi');
      Navigator.of(tester.element(find.byType(WifiProvisioningSheet))).pop();
      await tester.pumpAndSettle();
      expect(find.text('New_Wifi'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Sản phẩm gắn với nút'), findsOneWidget);
      expect(find.text('New_Wifi'), findsNWidgets(2));
    },
  );

  testWidgets('Store save clears stale product and returns to overview', (
    tester,
  ) async {
    await open(tester);
    await tester.ensureVisible(find.text('Đổi cửa hàng cung cấp'));
    await tester.tap(find.text('Đổi cửa hàng cung cấp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cửa hàng mới'));
    await tester.pump();
    await tester.tap(find.text('Lưu cửa hàng'));
    await tester.pumpAndSettle();
    expect(find.text('Cửa hàng mới'), findsNWidgets(2));
    expect(find.text('Chưa gán sản phẩm'), findsOneWidget);
    expect(find.textContaining('Candy Sweet'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Đổi món'));
    await tester.tap(find.text('Đổi món'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductSelectionSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(ProductSelectionSheet))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Cửa hàng mới'), findsNWidgets(2));
    expect(find.text('Chưa gán sản phẩm'), findsOneWidget);
  });

  testWidgets('Rental device has no standalone unlink action', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('deleteDevice')), findsNothing);
    expect(find.text('Xóa thiết bị'), findsNothing);
    expect(provider.devices, hasLength(1));
    expect(find.byType(DeviceDetailScreen), findsOneWidget);
  });

  testWidgets(
    'Long names and large text keep store and Wi-Fi actions reachable',
    (tester) async {
      await open(tester, small: true);
      expect(tester.takeException(), isNull);
      final quickWifi = find.text('Cài Wi-Fi');
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(quickWifi).bottom,
        lessThan(tester.getRect(find.text('Đặt 1 chạm')).top),
      );
      await tester.tap(quickWifi);
      await tester.pumpAndSettle();
      expect(find.text('Cấu hình Wi-Fi'), findsOneWidget);
      await tester.tap(find.text('Quay lại chi tiết nút'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Đổi cửa hàng cung cấp'));
      await tester.tap(find.text('Đổi cửa hàng cung cấp'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lưu cửa hàng'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cài đặt mạng Wi-Fi cho nút'));
      await tester.tap(find.text('Cài đặt mạng Wi-Fi cho nút'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Quay lại chi tiết nút'));
      expect(tester.takeException(), isNull);
    },
  );
}
