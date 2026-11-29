import 'package:flutter_test/flutter_test.dart';
import 'package:smart_order_button/services/staff_e2e_guard.dart';

void main() {
  group('StaffE2eGuard', () {
    const valid = StaffE2eConfig(
      baseUrl: 'http://127.0.0.1:3000/api/v1',
      allowMutation: true,
      accessToken: 'secret-staff-token-do-not-print',
      warrantyId: 'war-1',
      returnId: 'ret-1',
      deviceId: 'SOB-1',
    );

    test('accepts authorized local host, opt-in, and all fixtures', () {
      expect(() => StaffE2eGuard.validate(valid), returnsNormally);
    });

    test(
      'fails closed when mutation opt-in is absent without printing secret',
      () {
        const cfg = StaffE2eConfig(
          baseUrl: 'http://127.0.0.1:3000/api/v1',
          allowMutation: false,
          accessToken: 'secret-staff-token-do-not-print',
          warrantyId: 'war-1',
          returnId: 'ret-1',
          deviceId: 'SOB-1',
        );
        expect(
          () => StaffE2eGuard.validate(cfg),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('STAFF_E2E_ALLOW_MUTATION'),
                isNot(contains('secret-staff-token-do-not-print')),
              ),
            ),
          ),
        );
      },
    );

    test('fails closed on non-local host without printing secret', () {
      const cfg = StaffE2eConfig(
        baseUrl: 'https://prod.example.com/api/v1',
        allowMutation: true,
        accessToken: 'secret-staff-token-do-not-print',
        warrantyId: 'war-1',
        returnId: 'ret-1',
        deviceId: 'SOB-1',
      );
      expect(
        () => StaffE2eGuard.validate(cfg),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('API_BASE_URL'),
              isNot(contains('secret-staff-token-do-not-print')),
            ),
          ),
        ),
      );
    });

    test('fails closed when any required fixture is missing', () {
      const cfg = StaffE2eConfig(
        baseUrl: 'http://10.0.2.2:3000/api/v1',
        allowMutation: true,
        accessToken: 'secret-staff-token-do-not-print',
        warrantyId: '',
        returnId: 'ret-1',
        deviceId: 'SOB-1',
      );
      expect(
        () => StaffE2eGuard.validate(cfg),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('STAFF_E2E_WARRANTY_ID'),
          ),
        ),
      );
    });
  });
}
