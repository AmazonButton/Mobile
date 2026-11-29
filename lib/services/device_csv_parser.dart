/// Pure CSV parser and validator for bulk device import (Story 3.2).
class DeviceCsvRow {
  const DeviceCsvRow({
    required this.lineNumber,
    required this.deviceId,
    this.serialNumber = '',
    this.customName = '',
    this.macAddress = '',
    this.buttonCode = '',
    this.model = '',
    this.errors = const [],
  });

  final int lineNumber;
  final String deviceId;
  final String serialNumber;
  final String customName;
  final String macAddress;
  final String buttonCode;
  final String model;
  final List<String> errors;

  bool get isValid => errors.isEmpty;

  DeviceCsvRow copyWith({
    int? lineNumber,
    String? deviceId,
    String? serialNumber,
    String? customName,
    String? macAddress,
    String? buttonCode,
    String? model,
    List<String>? errors,
  }) {
    return DeviceCsvRow(
      lineNumber: lineNumber ?? this.lineNumber,
      deviceId: deviceId ?? this.deviceId,
      serialNumber: serialNumber ?? this.serialNumber,
      customName: customName ?? this.customName,
      macAddress: macAddress ?? this.macAddress,
      buttonCode: buttonCode ?? this.buttonCode,
      model: model ?? this.model,
      errors: errors ?? this.errors,
    );
  }

  Map<String, dynamic> toPayload() {
    final id = deviceId.trim().toUpperCase();
    final sn = serialNumber.trim();
    final name = customName.trim();
    final mac = macAddress.trim().toUpperCase();
    final code = buttonCode.trim().toUpperCase();
    final mdl = model.trim();
    return <String, dynamic>{
      'deviceId': id,
      if (sn.isNotEmpty) 'serialNumber': sn,
      if (name.isNotEmpty) 'customName': name,
      if (mac.isNotEmpty) 'macAddress': mac,
      if (code.isNotEmpty) 'buttonCode': code,
      if (mdl.isNotEmpty) 'model': mdl,
    };
  }
}

class DeviceCsvParseResult {
  const DeviceCsvParseResult({
    required this.rows,
    required this.delimiter,
    required this.exceededLimit,
  });

  final List<DeviceCsvRow> rows;
  final String delimiter;
  final bool exceededLimit;

  int get validCount => rows.where((r) => r.isValid).length;
  int get invalidCount => rows.where((r) => !r.isValid).length;
  bool get canSubmit => rows.isNotEmpty && invalidCount == 0 && !exceededLimit;
}

class DeviceCsvParser {
  static const int maxRows = 500;

  static final RegExp _codeRegex = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{1,63}$');
  static final RegExp _macRegex = RegExp(
    r'^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$',
  );

  static const Map<String, String> _headerAliases = {
    'deviceid': 'deviceId',
    'id': 'deviceId',
    'manut': 'deviceId',
    'mathietbi': 'deviceId',
    'serialnumber': 'serialNumber',
    'serial': 'serialNumber',
    'sn': 'serialNumber',
    'customname': 'customName',
    'name': 'customName',
    'ten': 'customName',
    'macaddress': 'macAddress',
    'mac': 'macAddress',
    'buttoncode': 'buttonCode',
    'code': 'buttonCode',
    'macode': 'buttonCode',
    'model': 'model',
    'loai': 'model',
  };

  static String _normalizeHeader(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');

  static String detectDelimiter(String firstLine) {
    final commas = ','.allMatches(firstLine).length;
    final semis = ';'.allMatches(firstLine).length;
    return semis > commas ? ';' : ',';
  }

  static List<String> _splitCsvLine(String line, String delimiter) {
    final out = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == delimiter && !inQuotes) {
        out.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    out.add(buf.toString().trim());
    return out;
  }

  static DeviceCsvParseResult parseAndValidate(String rawText) {
    final cleaned = rawText.replaceFirst('\uFEFF', '');
    final rawLines = cleaned
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (rawLines.isEmpty) {
      return const DeviceCsvParseResult(
        rows: [],
        delimiter: ',',
        exceededLimit: false,
      );
    }

    final delimiter = detectDelimiter(rawLines.first);
    final firstCells = _splitCsvLine(rawLines.first, delimiter);
    final mappedHeaders = firstCells
        .map((c) => _headerAliases[_normalizeHeader(c)])
        .toList();
    final hasHeader = mappedHeaders.any((h) => h != null);

    final startIdx = hasHeader ? 1 : 0;
    final parsed = <DeviceCsvRow>[];

    for (var i = startIdx; i < rawLines.length; i++) {
      final cells = _splitCsvLine(rawLines[i], delimiter);
      String getField(String canonical, int fallbackIdx) {
        if (hasHeader) {
          final idx = mappedHeaders.indexOf(canonical);
          if (idx >= 0 && idx < cells.length) return cells[idx].trim();
          return '';
        }
        return fallbackIdx < cells.length ? cells[fallbackIdx].trim() : '';
      }

      parsed.add(
        DeviceCsvRow(
          lineNumber: i + 1,
          deviceId: getField('deviceId', 0),
          serialNumber: getField('serialNumber', 1),
          customName: getField('customName', 2),
          macAddress: getField('macAddress', 3),
          buttonCode: getField('buttonCode', 4),
          model: getField('model', 5),
        ),
      );
    }

    return validateRows(parsed, delimiter: delimiter);
  }

  static DeviceCsvParseResult validateRows(
    List<DeviceCsvRow> inputRows, {
    String delimiter = ',',
  }) {
    final exceededLimit = inputRows.length > maxRows;
    final deviceIdCounts = <String, int>{};
    final buttonCodeCounts = <String, int>{};

    for (final row in inputRows) {
      final id = row.deviceId.trim().toUpperCase();
      if (id.isNotEmpty) {
        deviceIdCounts[id] = (deviceIdCounts[id] ?? 0) + 1;
      }
      final code = row.buttonCode.trim().toUpperCase();
      if (code.isNotEmpty) {
        buttonCodeCounts[code] = (buttonCodeCounts[code] ?? 0) + 1;
      }
    }

    final validated = <DeviceCsvRow>[];
    for (var i = 0; i < inputRows.length; i++) {
      final row = inputRows[i];
      final errors = <String>[];
      final id = row.deviceId.trim();
      final code = row.buttonCode.trim();
      final mac = row.macAddress.trim();

      if (i >= maxRows) {
        errors.add('Vượt quá giới hạn $maxRows dòng');
      }
      if (id.isEmpty) {
        errors.add('Thiếu deviceId');
      } else if (!_codeRegex.hasMatch(id)) {
        errors.add('deviceId không hợp lệ');
      } else if ((deviceIdCounts[id.toUpperCase()] ?? 0) > 1) {
        errors.add('Trùng deviceId');
      }

      if (code.isNotEmpty) {
        if (!_codeRegex.hasMatch(code)) {
          errors.add('buttonCode không hợp lệ');
        } else if ((buttonCodeCounts[code.toUpperCase()] ?? 0) > 1) {
          errors.add('Trùng buttonCode');
        }
      }

      if (mac.isNotEmpty && !_macRegex.hasMatch(mac)) {
        errors.add('MAC address không hợp lệ');
      }

      validated.add(row.copyWith(errors: errors));
    }

    return DeviceCsvParseResult(
      rows: validated,
      delimiter: delimiter,
      exceededLimit: exceededLimit,
    );
  }
}
