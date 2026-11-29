import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_order_button/providers/user_provider.dart';
import 'package:smart_order_button/screens/dashboard_screen.dart';
import 'package:smart_order_button/screens/welcome_screen.dart';
import 'package:smart_order_button/screens/splash_screen.dart';
import 'package:smart_order_button/services/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SplashScreen Session Verification & Auto-Routing (Story 1.3)', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ApiClient().clearTokens();
    });

    testWidgets('Routes to WelcomeScreen when no token is present', (
      WidgetTester tester,
    ) async {
      // Unauthenticated state
      final client = ApiClient();
      await client.clearTokens();

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => UserProvider(),
          child: const MaterialApp(home: SplashScreen()),
        ),
      );

      // Verify SplashScreen rendered
      expect(find.byType(SplashScreen), findsOneWidget);

      // Tap skip button ('Bỏ qua →')
      final skipButton = find.text('Bỏ qua →');
      expect(skipButton, findsOneWidget);
      await tester.tap(skipButton);

      // Pump through async verification and transition animation
      await tester.pumpAndSettle();

      // Should be on WelcomeScreen, not DashboardScreen
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
    });

    testWidgets('Routes to DashboardScreen when valid token exists', (
      WidgetTester tester,
    ) async {
      // Authenticated state
      SharedPreferences.setMockInitialValues({
        'auth_access_token': 'valid_authenticated_token',
        'auth_refresh_token': 'valid_refresh_token',
      });
      final client = ApiClient();
      await client.init(force: true);
      client.testClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'data': {
                'id': 'customer-1',
                'email': 'customer@smartorder.local',
                'role': 'CUSTOMER',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(jsonEncode({'data': []}), 200);
      });
      addTearDown(() => client.testClient = http.Client());

      expect(client.isAuthenticated, isTrue);

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => UserProvider(),
          child: const MaterialApp(home: SplashScreen()),
        ),
      );

      // Verify SplashScreen rendered
      expect(find.byType(SplashScreen), findsOneWidget);

      // Tap skip button ('Bỏ qua →')
      final skipButton = find.text('Bỏ qua →');
      expect(skipButton, findsOneWidget);
      await tester.tap(skipButton);

      // Pump through async verification and transition animation
      await tester.pumpAndSettle();

      // Should be on DashboardScreen, not WelcomeScreen
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.byType(WelcomeScreen), findsNothing);
    });

    testWidgets(
      'Rejects an expired saved session instead of opening customer UI',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({
          'auth_access_token': 'expired_access_token',
          'auth_refresh_token': 'expired_refresh_token',
        });
        final client = ApiClient();
        await client.init(force: true);
        var authMeCalls = 0;
        client.testClient = MockClient((request) async {
          if (request.url.path.endsWith('/auth/me')) authMeCalls++;
          return http.Response(
            jsonEncode({'statusCode': 401, 'message': 'Phiên đã hết hạn'}),
            401,
            headers: {'content-type': 'application/json'},
          );
        });
        addTearDown(() => client.testClient = http.Client());

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => UserProvider(),
            child: const MaterialApp(home: SplashScreen()),
          ),
        );

        await tester.tap(find.text('Bỏ qua →'));
        await tester.pumpAndSettle();

        expect(authMeCalls, 1);
        final prefs = await SharedPreferences.getInstance();
        expect(client.accessToken, isNull);
        expect(client.refreshToken, isNull);
        expect(prefs.getString('auth_access_token'), isNull);
        expect(prefs.getString('auth_refresh_token'), isNull);
        expect(find.byType(WelcomeScreen), findsOneWidget);
        expect(find.byType(DashboardScreen), findsNothing);
      },
    );

    testWidgets('Rejects a forbidden saved session and clears its tokens', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'auth_access_token': 'forbidden_access_token',
        'auth_refresh_token': 'forbidden_refresh_token',
      });
      final client = ApiClient();
      await client.init(force: true);
      client.testClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'statusCode': 403, 'message': 'Forbidden'}),
          403,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(() => client.testClient = http.Client());

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => UserProvider(),
          child: const MaterialApp(home: SplashScreen()),
        ),
      );

      await tester.tap(find.text('Bỏ qua →'));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(client.accessToken, isNull);
      expect(client.refreshToken, isNull);
      expect(prefs.getString('auth_access_token'), isNull);
      expect(prefs.getString('auth_refresh_token'), isNull);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
    });

    testWidgets('Does not authenticate an incomplete profile as a customer', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'auth_access_token': 'profileless_access_token',
        'auth_refresh_token': 'profileless_refresh_token',
      });
      final client = ApiClient();
      await client.init(force: true);
      client.testClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'data': <String, dynamic>{}}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(() => client.testClient = http.Client());

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => UserProvider(),
          child: const MaterialApp(home: SplashScreen()),
        ),
      );

      await tester.tap(find.text('Bỏ qua →'));
      await tester.pumpAndSettle();

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
    });

    testWidgets('Refreshes an expired access token before restoring staff', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'auth_access_token': 'expired_access_token',
        'auth_refresh_token': 'valid_refresh_token',
      });
      final client = ApiClient();
      await client.init(force: true);
      var profileCalls = 0;
      client.testClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return http.Response(
            jsonEncode({
              'data': {
                'token': 'refreshed_access_token',
                'refreshToken': 'rotated_refresh_token',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/auth/me')) {
          profileCalls++;
          if (profileCalls == 1) {
            return http.Response(
              jsonEncode({
                'statusCode': 401,
                'message': 'Access token expired',
              }),
              401,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({
              'data': {
                'id': 'staff-1',
                'email': 'staff@smartorder.local',
                'role': 'SYSTEM_STAFF',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });
      addTearDown(() => client.testClient = http.Client());

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => UserProvider(),
          child: const MaterialApp(home: SplashScreen()),
        ),
      );

      await tester.tap(find.text('Bỏ qua →'));
      await tester.pumpAndSettle();

      expect(client.accessToken, 'refreshed_access_token');
      expect(find.text('Vận hành thiết bị IoT'), findsOneWidget);
      expect(find.byType(WelcomeScreen), findsNothing);
    });

    testWidgets('Restores SYSTEM_STAFF workspace from a saved session', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'auth_access_token': 'saved_staff_token',
        'auth_refresh_token': 'saved_staff_refresh_token',
      });
      final client = ApiClient();
      await client.init(force: true);
      client.testClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'data': {
                'id': 'staff-1',
                'email': 'staff@smartorder.local',
                'fullName': 'Nhân viên kỹ thuật',
                'role': 'SYSTEM_STAFF',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(jsonEncode({'data': []}), 200);
      });
      addTearDown(() => client.testClient = http.Client());

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => UserProvider(),
          child: const MaterialApp(home: SplashScreen()),
        ),
      );

      await tester.tap(find.text('Bỏ qua →'));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('Vận hành thiết bị IoT'), findsOneWidget);
      expect(find.text('Hôm nay nhà mình cần gì?'), findsNothing);
    });
  });
}
