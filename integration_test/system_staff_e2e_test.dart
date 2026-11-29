// Isolated SYSTEM_STAFF E2E journey (Story 4.1).
// Requires an isolated, pre-seeded local Backend, valid SYSTEM_STAFF token,
// STAFF_E2E_ALLOW_MUTATION=true, and seeded fixture IDs; fails closed otherwise.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_order_button/screens/main_layout.dart';
import 'package:smart_order_button/screens/system_staff/system_staff_devices_screen.dart';
import 'package:smart_order_button/screens/system_staff/system_staff_returns_screen.dart';
import 'package:smart_order_button/screens/system_staff/system_staff_warranty_screen.dart';
import 'package:smart_order_button/services/api_client.dart';
import 'package:smart_order_button/services/api_config.dart';
import 'package:smart_order_button/services/staff_e2e_guard.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const allowMutation = bool.fromEnvironment('STAFF_E2E_ALLOW_MUTATION');
  const token = String.fromEnvironment('STAFF_E2E_TOKEN');
  const warrantyId = String.fromEnvironment('STAFF_E2E_WARRANTY_ID');
  const returnId = String.fromEnvironment('STAFF_E2E_RETURN_ID');
  const deviceId = String.fromEnvironment('STAFF_E2E_DEVICE_ID');

  setUpAll(() async {
    StaffE2eGuard.validate(
      StaffE2eConfig(
        baseUrl: ApiConfig.baseUrl,
        allowMutation: allowMutation,
        accessToken: token,
        warrantyId: warrantyId,
        returnId: returnId,
        deviceId: deviceId,
      ),
    );
    await ApiClient().init();
    await ApiClient().setTokens(accessToken: token);
  });

  tearDownAll(() async => ApiClient().clearTokens());

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var attempt = 0; attempt < 40; attempt++) {
      await tester.pump(const Duration(milliseconds: 250));
      if (finder.evaluate().isNotEmpty) return;
    }
    expect(finder, findsWidgets, reason: 'Expected UI did not appear in time.');
  }

  testWidgets(
    'SYSTEM_STAFF workspace routing and seeded warranty/return/device flows',
    (tester) async {
      // 1. Staff workspace routing
      await tester.pumpWidget(const MaterialApp(home: MainLayout()));
      await waitFor(tester, find.byType(SystemStaffWarrantyScreen));

      // 2. Warranty screen loads seeded ticket
      await waitFor(tester, find.textContaining(warrantyId));

      // 3. Returns screen loads seeded return request
      await tester.pumpWidget(
        const MaterialApp(home: SystemStaffReturnsScreen()),
      );
      await waitFor(tester, find.textContaining(returnId));

      // 4. Devices warehouse screen loads seeded device
      await tester.pumpWidget(
        const MaterialApp(home: SystemStaffDevicesScreen(initialSubTab: 1)),
      );
      await waitFor(tester, find.textContaining(deviceId));
    },
  );
}
