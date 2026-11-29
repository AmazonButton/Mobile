import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Shared native BLE GATT helper for ESP32-S3 Smart Order Button:
/// - FFF2: Write `ssid:password`
/// - FFF3: Listen/poll `CHECKING` / `WIFI_OK` / `CONFIG_OK` / `WIFI_FAIL`
/// - FFF4: Read/rescan real 2.4GHz Wi-Fi list
class BleGattWifiHelper {
  static Future<BluetoothService?> _findService(BluetoothDevice dev) async {
    try {
      await dev.connect(timeout: const Duration(seconds: 5));
    } catch (_) {}
    final services = await dev.discoverServices();
    for (final s in services) {
      if (s.uuid.toString().toLowerCase().contains('fff0')) return s;
    }
    return null;
  }

  static Future<List<String>> scanWifiNetworks(BluetoothDevice dev) async {
    final service = await _findService(dev);
    if (service == null) return [];
    BluetoothCharacteristic? scanChar;
    for (final c in service.characteristics) {
      if (c.uuid.toString().toLowerCase().contains('fff4')) {
        scanChar = c;
        break;
      }
    }
    if (scanChar == null) return [];
    try {
      final raw = await scanChar.read();
      final text = utf8.decode(raw).trim();
      return text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> writeWifiAndAwaitAck(
    BluetoothDevice dev,
    String ssid,
    String password,
  ) async {
    final service = await _findService(dev);
    if (service == null) return false;

    BluetoothCharacteristic? wifiChar;
    BluetoothCharacteristic? statusChar;
    for (final c in service.characteristics) {
      final u = c.uuid.toString().toLowerCase();
      if (u.contains('fff2')) wifiChar = c;
      if (u.contains('fff3')) statusChar = c;
    }
    if (wifiChar == null) return false;

    final completer = Completer<String>();
    StreamSubscription<List<int>>? sub;
    Timer? pollTimer;

    void handleStatus(String raw) {
      final msg = raw.trim();
      if (msg.isEmpty || completer.isCompleted) return;
      if (msg.startsWith('WIFI_OK') || msg.startsWith('CONFIG_OK')) {
        completer.complete(msg);
      } else if (msg.startsWith('WIFI_FAIL')) {
        completer.completeError(
          StateError(
            msg.contains('NO_AP') || msg.contains('NOT_FOUND')
                ? 'Nút không tìm thấy mạng Wi-Fi "$ssid" (chỉ hỗ trợ 2.4GHz).'
                : 'Sai mật khẩu Wi-Fi hoặc nút không thể kết nối. Vui lòng kiểm tra lại!',
          ),
        );
      }
    }

    if (statusChar != null) {
      try {
        await statusChar.setNotifyValue(true);
        sub = statusChar.onValueReceived.listen(
          (bytes) => handleStatus(utf8.decode(bytes)),
          onError: (_) {},
        );
      } catch (_) {}
      pollTimer = Timer.periodic(const Duration(milliseconds: 1200), (_) async {
        if (completer.isCompleted) return;
        try {
          final bytes = await statusChar!.read();
          handleStatus(utf8.decode(bytes));
        } catch (_) {}
      });
    }

    try {
      await wifiChar.write(
        utf8.encode('${ssid.trim()}:$password'),
        withoutResponse: false,
      );
      if (statusChar == null) return true;
      await completer.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => 'TIMEOUT',
      );
      return true;
    } finally {
      pollTimer?.cancel();
      await sub?.cancel();
    }
  }
}
