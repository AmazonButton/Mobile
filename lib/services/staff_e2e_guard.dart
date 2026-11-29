/// Fail-closed configuration guard for isolated SYSTEM_STAFF E2E runs.
class StaffE2eConfig {
  const StaffE2eConfig({
    required this.baseUrl,
    required this.allowMutation,
    required this.accessToken,
    required this.warrantyId,
    required this.returnId,
    required this.deviceId,
  });

  final String baseUrl;
  final bool allowMutation;
  final String accessToken;
  final String warrantyId;
  final String returnId;
  final String deviceId;
}

class StaffE2eGuard {
  static const allowedLocalHosts = <String>{
    '127.0.0.1',
    'localhost',
    '10.0.2.2',
  };

  /// Validates that E2E runs only against an explicitly authorized local
  /// Backend with all required fixtures. Never includes secret values in errors.
  static void validate(StaffE2eConfig config) {
    if (!config.allowMutation) {
      throw StateError(
        'STAFF_E2E_ALLOW_MUTATION=true is required before running Staff E2E.',
      );
    }

    final uri = Uri.tryParse(config.baseUrl.trim());
    if (uri == null || !allowedLocalHosts.contains(uri.host)) {
      throw StateError(
        'API_BASE_URL must target an isolated local host '
        '(${allowedLocalHosts.join(', ')}).',
      );
    }

    if (config.accessToken.trim().isEmpty) {
      throw StateError('Missing required Staff E2E token (STAFF_E2E_TOKEN).');
    }
    if (config.warrantyId.trim().isEmpty) {
      throw StateError('Missing required fixture STAFF_E2E_WARRANTY_ID.');
    }
    if (config.returnId.trim().isEmpty) {
      throw StateError('Missing required fixture STAFF_E2E_RETURN_ID.');
    }
    if (config.deviceId.trim().isEmpty) {
      throw StateError('Missing required fixture STAFF_E2E_DEVICE_ID.');
    }
  }
}
