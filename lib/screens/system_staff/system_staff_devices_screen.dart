import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../services/api_client.dart';
import '../../services/device_csv_parser.dart';
import '../../services/system_staff_api_service.dart';
import '../../widgets/sample_a.dart';

/// Màn hình Kho nút bấm, Cấp phát cửa hàng & Mẫu thiết bị dành riêng cho SYSTEM_STAFF.
class SystemStaffDevicesScreen extends StatefulWidget {
  final int initialSubTab;

  final SystemStaffApiService? api;
  final Future<String?> Function()? pickCsvText;

  const SystemStaffDevicesScreen({
    super.key,
    this.initialSubTab = 0,
    this.api,
    this.pickCsvText,
  });

  @override
  State<SystemStaffDevicesScreen> createState() =>
      _SystemStaffDevicesScreenState();
}

class _SystemStaffDevicesScreenState extends State<SystemStaffDevicesScreen> {
  late final SystemStaffApiService _api = widget.api ?? SystemStaffApiService();

  late int _subTab =
      widget.initialSubTab; // 0: Kho nút, 1: Cấp phát, 2: Mẫu nút
  List<Map<String, dynamic>> _stores = [];
  Map<String, dynamic> _fleetStats = {};

  // Sub-tab 0: Devices
  List<Map<String, dynamic>> _devices = [];
  bool _loadingDevices = true;
  String _search = '';
  String _custodyStoreFilter = '';
  String _inventoryStateFilter = '';
  bool _allocatedOnly = false;
  int _page = 1;
  int _totalPages = 1;
  int _totalItems = 0;

  // Sub-tab 1: Unassigned & Store Inventory
  static const _unassignedPageSize = 40;
  static const _unassignedDebounce = Duration(milliseconds: 350);
  List<Map<String, dynamic>> _unassigned = [];
  bool _loadingUnassigned = false;
  String _unassignedSearch = '';
  String _unassignedPendingSearch = '';
  Timer? _unassignedSearchTimer;
  int _unassignedPage = 1;
  int _unassignedTotalPages = 1;
  int _unassignedTotalItems = 0;
  int _unassignedLoadGeneration = 0;
  final Set<String> _selectedAllocateIds = {};
  String _inspectStoreId = '';
  Map<String, dynamic>? _storeInventory;

  // Sub-tab 2: Templates
  List<Map<String, dynamic>> _templates = [];
  List<Map<String, dynamic>> _products = [];
  bool _loadingTemplates = false;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _unassignedLoadGeneration++;
    _unassignedSearchTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    await Future.wait([
      _loadStores(),
      _loadFleetStats(),
      if (_subTab == 1)
        _loadUnassigned()
      else if (_subTab == 2)
        _loadTemplates()
      else
        _loadDevices(),
    ]);
  }

  Future<void> _loadStores() async {
    try {
      final list = await _api.listStores();
      if (!mounted) return;
      setState(() {
        _stores = list;
        if (_inspectStoreId.isEmpty && list.isNotEmpty) {
          _inspectStoreId = (list.first['storeId'] ?? list.first['id'] ?? '')
              .toString();
        }
      });
    } catch (_) {}
  }

  Future<void> _loadFleetStats() async {
    try {
      final stats = await _api.getFleetStats();
      if (mounted) setState(() => _fleetStats = stats);
    } catch (_) {}
  }

  Future<void> _loadDevices() async {
    if (!mounted) return;
    setState(() => _loadingDevices = true);
    try {
      final res = await _api.listDevices(
        page: _page,
        pageSize: 20,
        search: _search,
        custodyStoreId: _custodyStoreFilter,
        inventoryState: _inventoryStateFilter,
        allocatedOnly: _allocatedOnly,
      );
      if (!mounted) return;
      setState(() {
        _devices = res.items;
        _totalItems =
            int.tryParse(
              (res.pagination['totalItems'] ??
                      res.pagination['total'] ??
                      res.items.length)
                  .toString(),
            ) ??
            res.items.length;
        _totalPages =
            (int.tryParse((res.pagination['totalPages'] ?? 1).toString()) ?? 1)
                .clamp(1, 999);
        _loadingDevices = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingDevices = false);
        _snack(
          e is ApiException ? e.message : 'Không tải được kho nút.',
          error: true,
        );
      }
    }
  }

  int _parsePagInt(dynamic value, int fallback) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  bool _isCurrentUnassignedLoad(int generation) =>
      mounted && generation == _unassignedLoadGeneration;

  Future<void> _loadUnassigned({int? page, bool resetPage = false}) async {
    if (!mounted) return;
    final generation = ++_unassignedLoadGeneration;
    final requestedPage = resetPage ? 1 : (page ?? _unassignedPage);
    final requestedSearch = _unassignedSearch.trim();
    setState(() {
      _loadingUnassigned = true;
      if (resetPage) _unassignedPage = 1;
    });
    try {
      final res = await _api.listUnassignedDevices(
        page: requestedPage,
        pageSize: _unassignedPageSize,
        search: requestedSearch.isEmpty ? null : requestedSearch,
      );
      if (!_isCurrentUnassignedLoad(generation)) return;
      final respPage = _parsePagInt(res.pagination['page'], requestedPage);
      final respTotalPages = _parsePagInt(res.pagination['totalPages'], 1);
      final respTotalItems = _parsePagInt(
        res.pagination['totalItems'] ?? res.pagination['total'],
        res.items.length,
      );
      setState(() {
        _unassigned = res.items;
        _unassignedPage = respPage < 1 ? 1 : respPage;
        _unassignedTotalPages = respTotalPages < 1 ? 1 : respTotalPages;
        _unassignedTotalItems = respTotalItems;
        _loadingUnassigned = false;
      });
    } catch (e) {
      if (_isCurrentUnassignedLoad(generation)) {
        setState(() => _loadingUnassigned = false);
        _snack(
          e is ApiException ? e.message : 'Không tải được nút chưa cấp phát.',
          error: true,
        );
      }
    }
    if (_inspectStoreId.isNotEmpty && _isCurrentUnassignedLoad(generation)) {
      await _loadStoreInventory(_inspectStoreId);
    }
  }

  void _onUnassignedSearchChanged(String value) {
    _unassignedPendingSearch = value;
    _unassignedLoadGeneration++;
    _unassignedSearchTimer?.cancel();
    _unassignedSearchTimer = Timer(_unassignedDebounce, () {
      if (!mounted) return;
      _unassignedSearch = _unassignedPendingSearch.trim();
      _loadUnassigned(resetPage: true);
    });
  }

  Future<void> _loadStoreInventory(String storeId) async {
    try {
      final inv = await _api.getStoreInventory(storeId);
      if (mounted) setState(() => _storeInventory = inv);
    } catch (_) {}
  }

  Future<void> _loadTemplates() async {
    if (!mounted) return;
    setState(() => _loadingTemplates = true);
    try {
      final results = await Future.wait([
        _api.listTemplates(),
        _api.listProducts(),
      ]);
      if (!mounted) return;
      setState(() {
        _templates = results[0];
        _products = results[1];
        _loadingTemplates = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingTemplates = false);
        _snack(
          e is ApiException ? e.message : 'Không tải được mẫu cấu hình.',
          error: true,
        );
      }
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error
            ? const Color(0xFFDC2626)
            : const Color(0xFF0E6BA8),
        content: Text(msg),
      ),
    );
  }

  String _storeName(dynamic id, [dynamic embedded]) {
    if (embedded is Map) {
      final n = embedded['name'] ?? embedded['storeName'];
      if (n != null && n.toString().isNotEmpty) return n.toString();
    }
    if (id == null || id.toString().isEmpty) return 'Kho tổng';
    final s = _stores
        .where((x) => (x['storeId'] ?? x['id']).toString() == id.toString())
        .firstOrNull;
    return (s?['name'] ?? s?['storeName'] ?? 'CH #$id').toString();
  }

  Future<void> _switchSubTab(int tab) async {
    setState(() => _subTab = tab);
    if (tab == 0) await _loadDevices();
    if (tab == 1) await _loadUnassigned();
    if (tab == 2) await _loadTemplates();
  }

  // ==================== DIALOGS ====================

  Future<void> _showBatchGenerateDialog() async {
    final prefixCtrl = TextEditingController(text: 'SOB');
    final countCtrl = TextEditingController(text: '10');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Sinh mã nút theo lô',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: prefixCtrl,
              decoration: const InputDecoration(labelText: 'Tiền tố (Prefix)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: countCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Số lượng (1–100)'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Lưu ý: Hệ thống hiện tự sinh mã theo quy chuẩn mặc định của máy chủ (tiền tố hoặc model tuỳ chỉnh có thể bị bỏ qua).',
              key: ValueKey('batch-generate-honest-note'),
              style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sinh lô'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final count = (int.tryParse(countCtrl.text) ?? 10).clamp(1, 100);
      final res = await _api.batchGenerateDevices(
        prefix: prefixCtrl.text,
        count: count,
      );
      _snack(res['message']?.toString() ?? 'Sinh lô nút thành công!');
      _loadFleetStats();
      _subTab == 1 ? _loadUnassigned() : _loadDevices();
    } catch (e) {
      _snack(e is ApiException ? e.message : 'Sinh lô thất bại.', error: true);
    }
  }

  Future<void> _showRegisterDialog() async {
    final devIdCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final macCtrl = TextEditingController();
    String selectedStore = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text(
            'Đăng ký nút mới',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: devIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Device ID (tuỳ chọn)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Tên gợi nhớ'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: macCtrl,
                  decoration: const InputDecoration(
                    labelText: 'MAC Address (tuỳ chọn)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: selectedStore,
                  decoration: const InputDecoration(
                    labelText: 'Cửa hàng (tuỳ chọn)',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Giữ tại kho tổng'),
                    ),
                    ..._stores.map((s) {
                      final id = (s['storeId'] ?? s['id']).toString();
                      return DropdownMenuItem(
                        value: id,
                        child: Text(
                          (s['name'] ?? 'CH #$id').toString(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (v) => setLocal(() => selectedStore = v ?? ''),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Đăng ký'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final res = await _api.registerDevice({
        if (devIdCtrl.text.trim().isNotEmpty) 'deviceId': devIdCtrl.text.trim(),
        if (nameCtrl.text.trim().isNotEmpty) 'customName': nameCtrl.text.trim(),
        if (macCtrl.text.trim().isNotEmpty) 'macAddress': macCtrl.text.trim(),
        if (selectedStore.isNotEmpty) 'storeId': selectedStore,
      });
      _snack(res['message']?.toString() ?? 'Đăng ký nút thành công!');
      _loadFleetStats();
      _loadDevices();
    } catch (e) {
      _snack(e is ApiException ? e.message : 'Đăng ký thất bại.', error: true);
    }
  }

  Future<String?> _pickCsvFromDevice() async {
    if (widget.pickCsvText != null) return widget.pickCsvText!();
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
      withData: true,
    );
    final file = picked?.files.singleOrNull;
    if (file == null || file.bytes == null) return null;
    return utf8.decode(file.bytes!, allowMalformed: true);
  }

  Future<void> _showBulkImportDialog() async {
    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _BulkImportDevicesDialog(api: _api, pickCsvText: _pickCsvFromDevice),
    );
    if (res == null || !mounted) return;
    _snack(res['message']?.toString() ?? 'Đã hoàn tất nhập CSV!');
    await Future.wait([_loadFleetStats(), _loadDevices()]);
  }

  Future<void> _showLookupDialog() async {
    final codeCtrl = TextEditingController();
    Map<String, dynamic>? result;
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text(
            'Tra mã nút',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Device ID / PIN 6 số / QR',
                ),
              ),
              const SizedBox(height: 10),
              if (err != null)
                Text(
                  err!,
                  style: const TextStyle(
                    color: Color(0xFFDC2626),
                    fontSize: 12,
                  ),
                ),
              if (result != null) ...[
                Text(
                  'Device ID: ${result!['deviceId']}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text('Trạng thái: ${result!['status']}'),
                Text(
                  'Đã gắn khách: ${result!['isClaimed'] == true ? 'Có' : 'Chưa'}',
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  final r = await _api.lookupCode(codeCtrl.text);
                  setLocal(() {
                    result = r;
                    err = null;
                  });
                } catch (e) {
                  setLocal(() {
                    result = null;
                    err = e is ApiException
                        ? e.message
                        : 'Không tìm thấy thiết bị.';
                  });
                }
              },
              child: const Text('Tra cứu'),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _activeStores => _stores.where((s) {
    if (s['isActive'] == false) return false;
    final status = s['status']?.toString().trim().toUpperCase();
    if (status != null && status.isNotEmpty && status != 'ACTIVE') {
      return false;
    }
    return true;
  }).toList();

  Future<void> _showAllocateDialog() async {
    if (_selectedAllocateIds.isEmpty) return;
    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AllocateDevicesDialog(
        api: _api,
        activeStores: _activeStores,
        deviceIds: _selectedAllocateIds.toList(),
      ),
    );
    if (res == null || !mounted) return;
    _snack(res['message']?.toString() ?? 'Cấp phát nút thành công!');
    setState(() => _selectedAllocateIds.clear());
    await Future.wait([_loadUnassigned(), _loadDevices(), _loadFleetStats()]);
  }

  /// BottomSheet vận hành đầy đủ 1 thiết bị
  Future<void> _showDeviceOpsSheet(Map<String, dynamic> dev) async {
    final devId = (dev['deviceId'] ?? dev['id'] ?? '').toString();
    if (_products.isEmpty) {
      try {
        final list = await _api.listProducts();
        if (mounted) setState(() => _products = list);
      } catch (_) {}
    }
    if (!mounted) return;
    final batteryCtrl = TextEditingController(
      text: (dev['batteryLevel'] ?? 100).toString(),
    );
    final warrantyCtrl = TextEditingController(text: '12');
    final wifiSsidCtrl = TextEditingController();
    final wifiPassCtrl = TextEditingController();
    final holdCtrl = TextEditingController(
      text: (dev['holdDurationMs'] ?? 2000).toString(),
    );
    final pairCodeCtrl = TextEditingController(
      text: (dev['pairingCode'] ?? '').toString(),
    );
    final assignCustCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(
      text: (dev['quantity'] ?? 1).toString(),
    );
    String assignStoreVal = (dev['storeId'] ?? '').toString();
    if (assignStoreVal.isNotEmpty &&
        !_stores.any(
          (s) => (s['storeId'] ?? s['id']).toString() == assignStoreVal,
        )) {
      assignStoreVal = '';
    }
    String selectedProductVal = (dev['productId'] ?? '').toString();
    if (selectedProductVal.isNotEmpty &&
        !_products.any(
          (p) => (p['productId'] ?? p['id']).toString() == selectedProductVal,
        )) {
      selectedProductVal = '';
    }
    String behavior = (dev['clickBehavior'] ?? 'SINGLE').toString();
    String statusVal = (dev['status'] ?? 'ACTIVE').toString();
    if (![
      'ACTIVE',
      'INACTIVE',
      'LOCKED',
      'SUSPENDED',
      'UNASSIGNED',
      'MAINTENANCE',
    ].contains(statusVal)) {
      statusVal = 'ACTIVE';
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Vận hành: $devId',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Kho giữ: ${_storeName(dev['custodyStoreId'], dev['custodyStore'])} • Định tuyến: ${_storeName(dev['storeId'], dev['store'])}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const Divider(height: 20),

              // 1. Bật / tắt / trạng thái
              const Text(
                'Trạng thái & Kích hoạt',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await _api.enableDevice(devId);
                        _snack('Đã bật nút $devId');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi bật nút',
                          error: true,
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.power, size: 15),
                    label: const Text('Bật nút'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await _api.disableDevice(devId);
                        _snack('Đã tắt nút $devId');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi tắt nút',
                          error: true,
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.powerOff, size: 15),
                    label: const Text('Tắt nút'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final res = await _api.repairDevice(devId);
                        final d = res['data'] ?? res;
                        _snack(
                          'Đã tạo lại QR/Code: ${d['pairingCode'] ?? 'OK'}',
                        );
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi re-pair',
                          error: true,
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.qrCode, size: 15),
                    label: const Text('Re-pair QR'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await _api.removeProduct(devId);
                        _snack('Đã gỡ sản phẩm khỏi $devId');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi gỡ sản phẩm',
                          error: true,
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.packageX, size: 15),
                    label: const Text('Gỡ SP'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final next = statusVal == 'ACTIVE'
                          ? 'INACTIVE'
                          : 'ACTIVE';
                      try {
                        await _api.toggleActive(devId, next);
                        setLocal(() => statusVal = next);
                        _snack('Đã chuyển toggle-active → $next');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi toggle-active',
                          error: true,
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.toggleRight, size: 15),
                    label: const Text('Toggle Active'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Ghép nối (Pair / Claim) & Gán cửa hàng / Khách',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: pairCodeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mã ghép / Claim code',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: () async {
                      if (pairCodeCtrl.text.trim().isEmpty) return;
                      try {
                        await _api.pairDevice(devId, pairCodeCtrl.text);
                        _snack('Ghép nối (pair) thành công!');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi pair',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Pair'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: () async {
                      if (pairCodeCtrl.text.trim().isEmpty) return;
                      try {
                        await _api.claimDevice(devId, pairCodeCtrl.text);
                        _snack('Kích hoạt (claim) thành công!');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi claim',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Claim'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: assignStoreVal,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Store định tuyến (assign)',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('-- Giữ nguyên --'),
                        ),
                        ..._stores.map((s) {
                          final sid = (s['storeId'] ?? s['id']).toString();
                          return DropdownMenuItem(
                            value: sid,
                            child: Text(
                              (s['name'] ?? 'CH #$sid').toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }),
                      ],
                      onChanged: (v) =>
                          setLocal(() => assignStoreVal = v ?? ''),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: assignCustCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Cust ID',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: () async {
                      if (assignStoreVal.isEmpty &&
                          assignCustCtrl.text.trim().isEmpty)
                        return;
                      try {
                        await _api.assignDevice(
                          devId,
                          storeId: assignStoreVal.isEmpty
                              ? null
                              : assignStoreVal,
                          customerId: assignCustCtrl.text.trim().isEmpty
                              ? null
                              : assignCustCtrl.text.trim(),
                        );
                        _snack('Đã gán nút (assign) thành công!');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi assign',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Gán'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Gán sản phẩm cho nút (assign-product)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: selectedProductVal,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Chọn sản phẩm',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('-- Chọn SP --'),
                        ),
                        ..._products.map((p) {
                          final pid = (p['productId'] ?? p['id']).toString();
                          return DropdownMenuItem(
                            value: pid,
                            child: Text(
                              (p['name'] ?? p['productName'] ?? 'SP #$pid')
                                  .toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }),
                      ],
                      onChanged: (v) =>
                          setLocal(() => selectedProductVal = v ?? ''),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 58,
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'SL',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: () async {
                      if (selectedProductVal.isEmpty) return;
                      try {
                        final q = (int.tryParse(qtyCtrl.text) ?? 1).clamp(
                          1,
                          100,
                        );
                        await _api.assignProduct(
                          devId,
                          productId: selectedProductVal,
                          quantity: q,
                        );
                        _snack('Đã gán sản phẩm cho $devId');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi gán sản phẩm',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Gán SP'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: statusVal,
                      decoration: const InputDecoration(
                        labelText: 'PATCH trạng thái',
                        isDense: true,
                      ),
                      items:
                          const [
                                'ACTIVE',
                                'INACTIVE',
                                'LOCKED',
                                'SUSPENDED',
                                'UNASSIGNED',
                                'MAINTENANCE',
                              ]
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                      onChanged: (v) =>
                          setLocal(() => statusVal = v ?? 'ACTIVE'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      try {
                        await _api.updateDeviceStatus(devId, statusVal);
                        _snack('Đã chuyển trạng thái → $statusVal');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException
                              ? e.message
                              : 'Lỗi cập nhật trạng thái',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Lưu'),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const Text(
                'Cập nhật Pin & Gia hạn bảo hành',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: batteryCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Pin (0–100%)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      try {
                        final lvl = (int.tryParse(batteryCtrl.text) ?? 100)
                            .clamp(0, 100);
                        await _api.updateBattery(devId, lvl);
                        _snack('Đã cập nhật pin $lvl%');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi cập nhật pin',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Lưu pin'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: warrantyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Gia hạn bảo hành (tháng)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      try {
                        final m = (int.tryParse(warrantyCtrl.text) ?? 12).clamp(
                          1,
                          120,
                        );
                        await _api.extendWarranty(devId, m);
                        _snack('Đã gia hạn bảo hành +$m tháng');
                        _loadDevices();
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi gia hạn',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Gia hạn'),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const Text(
                'Cấu hình hành vi nút (PUT :id/behavior)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue:
                          ['SINGLE', 'DOUBLE', 'HOLD'].contains(behavior)
                          ? behavior
                          : 'SINGLE',
                      decoration: const InputDecoration(
                        labelText: 'Kiểu bấm',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'SINGLE',
                          child: Text('SINGLE'),
                        ),
                        DropdownMenuItem(
                          value: 'DOUBLE',
                          child: Text('DOUBLE'),
                        ),
                        DropdownMenuItem(value: 'HOLD', child: Text('HOLD')),
                      ],
                      onChanged: (v) =>
                          setLocal(() => behavior = v ?? 'SINGLE'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: holdCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Hold (ms)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      try {
                        await _api.updateBehavior(
                          devId,
                          clickBehavior: behavior,
                          holdDurationMs: (int.tryParse(holdCtrl.text) ?? 2000)
                              .clamp(500, 10000),
                        );
                        _snack('Đã lưu hành vi nút $devId');
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi lưu hành vi',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Lưu'),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const Text(
                'Đổi Wi-Fi thiết bị (change-wifi)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: wifiSsidCtrl,
                      decoration: const InputDecoration(
                        labelText: 'SSID',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: wifiPassCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Mật khẩu',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      if (wifiSsidCtrl.text.trim().isEmpty) return;
                      try {
                        await _api.changeWifi(
                          devId,
                          ssid: wifiSsidCtrl.text,
                          password: wifiPassCtrl.text,
                        );
                        _snack('Đã gửi đổi Wi-Fi cho $devId');
                      } catch (e) {
                        _snack(
                          e is ApiException ? e.message : 'Lỗi đổi Wi-Fi',
                          error: true,
                        );
                      }
                    },
                    child: const Text('Đổi'),
                  ),
                ],
              ),

              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFD97706),
                      ),
                      onPressed: () async {
                        try {
                          final tel = await _api.getTelemetry(devId);
                          if (!mounted) return;
                          final latest = tel.isNotEmpty ? tel.first : null;
                          _snack(
                            latest == null
                                ? 'Chưa có bản ghi telemetry.'
                                : 'Telemetry: Pin ${latest['batteryLevel'] ?? '--'}% · RSSI ${latest['wifiRSSI'] ?? '--'} dBm · FW ${latest['firmwareVersion'] ?? '--'}',
                          );
                        } catch (e) {
                          _snack(
                            e is ApiException
                                ? e.message
                                : 'Không tải được telemetry',
                            error: true,
                          );
                        }
                      },
                      icon: const Icon(LucideIcons.activity, size: 15),
                      label: const Text('Telemetry'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                      ),
                      onPressed: () async {
                        try {
                          await _api.factoryReset(devId);
                          if (ctx.mounted) Navigator.pop(ctx);
                          _snack('Đã khôi phục cài đặt gốc $devId');
                          _loadDevices();
                        } catch (e) {
                          _snack(
                            e is ApiException ? e.message : 'Lỗi factory reset',
                            error: true,
                          );
                        }
                      },
                      icon: const Icon(LucideIcons.rotateCcw, size: 15),
                      label: const Text('Factory Reset'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  side: const BorderSide(color: Color(0xFFFECACA)),
                ),
                onPressed: () async {
                  try {
                    await _api.deleteDevice(devId);
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack('Đã xóa nút $devId');
                    _loadDevices();
                  } catch (e) {
                    _snack(
                      e is ApiException ? e.message : 'Không thể xóa nút',
                      error: true,
                    );
                  }
                },
                icon: const Icon(LucideIcons.trash2, size: 15),
                label: const Text('Xóa nút bấm (DELETE :id)'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showTemplateFormDialog({Map<String, dynamic>? editing}) async {
    final isEdit = editing != null;
    final tmplId = editing != null
        ? (editing['id'] ?? editing['templateId']).toString()
        : '';
    final nameCtrl = TextEditingController(
      text: editing?['name']?.toString() ?? '',
    );
    final descCtrl = TextEditingController(
      text: editing?['description']?.toString() ?? '',
    );
    String storeId = editing?['storeId']?.toString() ?? '';
    if (storeId.isNotEmpty &&
        !_stores.any((s) => (s['storeId'] ?? s['id']).toString() == storeId)) {
      storeId = '';
    }
    String productId = editing?['defaultProductId']?.toString() ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final storeProducts = _products
              .where(
                (p) =>
                    storeId.isNotEmpty && p['storeId']?.toString() == storeId,
              )
              .toList();
          if (productId.isNotEmpty &&
              !storeProducts.any(
                (p) => (p['productId'] ?? p['id']).toString() == productId,
              )) {
            productId = '';
          }
          return AlertDialog(
            title: Text(
              isEdit ? 'Sửa mẫu thiết bị' : 'Tạo mẫu thiết bị',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Tên mẫu *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Mô tả'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: storeId,
                    decoration: const InputDecoration(labelText: 'Phạm vi mẫu'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Dùng chung toàn hệ thống'),
                      ),
                      ..._stores.map((s) {
                        final id = (s['storeId'] ?? s['id']).toString();
                        return DropdownMenuItem(
                          value: id,
                          child: Text(
                            (s['name'] ?? 'CH #$id').toString(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }),
                    ],
                    onChanged: isEdit
                        ? null
                        : (v) => setLocal(() {
                            storeId = v ?? '';
                            productId = '';
                          }),
                  ),
                  if (storeId.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: productId,
                      decoration: const InputDecoration(
                        labelText: 'Sản phẩm mặc định',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('-- Không gắn cố định --'),
                        ),
                        ...storeProducts.map((p) {
                          final id = (p['productId'] ?? p['id']).toString();
                          return DropdownMenuItem(
                            value: id,
                            child: Text(
                              (p['name'] ?? p['productName'] ?? id).toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }),
                      ],
                      onChanged: (v) => setLocal(() => productId = v ?? ''),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(isEdit ? 'Lưu thay đổi' : 'Tạo mẫu'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    try {
      final payload = <String, dynamic>{
        'name': nameCtrl.text.trim(),
        if (descCtrl.text.trim().isNotEmpty)
          'description': descCtrl.text.trim(),
        if (!isEdit && storeId.isNotEmpty) 'storeId': storeId,
        if (storeId.isNotEmpty)
          'defaultProductId': productId.isEmpty ? null : productId,
        if (!isEdit) ...{
          'singlePressAction': 'CREATE_ORDER',
          'doublePressAction': 'CANCEL_ORDER',
          'longPressAction': 'WIFI_CONFIGURATION',
          'defaultQuantity': 1,
          'cancelWindowSeconds': 60,
        },
      };
      if (isEdit) {
        await _api.updateTemplate(tmplId, payload);
        _snack('Đã cập nhật mẫu thiết bị!');
      } else {
        await _api.createTemplate(payload);
        _snack('Đã tạo mẫu thiết bị thành công!');
      }
      _loadTemplates();
    } catch (e) {
      _snack(
        e is ApiException
            ? e.message
            : (isEdit ? 'Cập nhật mẫu thất bại.' : 'Tạo mẫu thất bại.'),
        error: true,
      );
    }
  }

  Future<void> _showDeployTemplateDialog(Map<String, dynamic> tmpl) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeployTemplateDialog(api: _api, tmpl: tmpl),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: AContent(
        maxWidth: SampleA.listWidth,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Kho nút hệ thống', style: SampleA.title),
                          SizedBox(height: 2),
                          Text(
                            'Vận hành, cấp phát & mẫu thiết bị (SYSTEM_STAFF)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _switchSubTab(_subTab),
                      icon: const Icon(LucideIcons.refreshCw, size: 19),
                      tooltip: 'Làm mới',
                    ),
                  ],
                ),
              ),

              // 3 Sub-tab Pills
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    _pill(0, 'Kho nút', LucideIcons.cpu),
                    const SizedBox(width: 8),
                    _pill(1, 'Cấp phát', LucideIcons.send),
                    const SizedBox(width: 8),
                    _pill(2, 'Mẫu nút', LucideIcons.layers),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              Expanded(
                child: _subTab == 0
                    ? _buildDevicesTab()
                    : _subTab == 1
                    ? _buildAllocateTab()
                    : _buildTemplatesTab(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(int idx, String label, IconData icon) {
    final active = _subTab == idx;
    return Expanded(
      child: InkWell(
        onTap: () => _switchSubTab(idx),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF0E6BA8) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? const Color(0xFF0E6BA8) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: active ? Colors.white : const Color(0xFF475569),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDevicesTab() {
    return RefreshIndicator(
      onRefresh: _loadDevices,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        children: [
          if (_fleetStats.isNotEmpty) ...[
            Row(
              children: [
                _kpi(
                  'Tổng',
                  '${_fleetStats['total'] ?? _totalItems}',
                  const Color(0xFF0E6BA8),
                ),
                const SizedBox(width: 8),
                _kpi(
                  'Online',
                  '${_fleetStats['online'] ?? 0}',
                  const Color(0xFF059669),
                ),
                const SizedBox(width: 8),
                _kpi(
                  'Pin yếu',
                  '${_fleetStats['lowBattery'] ?? 0}',
                  const Color(0xFFD97706),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _showRegisterDialog,
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text('Đăng ký'),
              ),
              OutlinedButton.icon(
                onPressed: _showBatchGenerateDialog,
                icon: const Icon(LucideIcons.boxes, size: 15),
                label: const Text('Sinh lô'),
              ),
              OutlinedButton.icon(
                onPressed: _showBulkImportDialog,
                icon: const Icon(LucideIcons.fileSpreadsheet, size: 15),
                label: const Text('Nhập CSV'),
              ),
              OutlinedButton.icon(
                onPressed: _showLookupDialog,
                icon: const Icon(LucideIcons.qrCode, size: 15),
                label: const Text('Tra mã'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) {
              _search = v;
              _page = 1;
              _loadDevices();
            },
            decoration: InputDecoration(
              hintText: 'Tìm mã nút, serial, tên...',
              prefixIcon: const Icon(LucideIcons.search, size: 17),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _custodyStoreFilter,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Lọc theo cửa hàng giữ nút (custodyStoreId)',
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('Tất cả cửa hàng giữ nút'),
              ),
              ..._stores.map((s) {
                final id = (s['storeId'] ?? s['id']).toString();
                return DropdownMenuItem(
                  value: id,
                  child: Text(
                    (s['name'] ?? 'CH #$id').toString(),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }),
            ],
            onChanged: (v) {
              setState(() {
                _custodyStoreFilter = v ?? '';
                _page = 1;
              });
              _loadDevices();
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _inventoryStateFilter,
                  isExpanded: true,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Tất cả kho')),
                    DropdownMenuItem(
                      value: 'IN_PLATFORM_WAREHOUSE',
                      child: Text('Kho tổng'),
                    ),
                    DropdownMenuItem(
                      value: 'ALLOCATED_TO_STORE',
                      child: Text('Kho cửa hàng'),
                    ),
                    DropdownMenuItem(
                      value: 'IN_CUSTOMER_CUSTODY',
                      child: Text('Khách thuê'),
                    ),
                    DropdownMenuItem(value: 'LOCKED', child: Text('Đã khóa')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _inventoryStateFilter = v ?? '';
                      _page = 1;
                    });
                    _loadDevices();
                  },
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text(
                  'Đã cấp phát',
                  style: TextStyle(fontSize: 11.5),
                ),
                selected: _allocatedOnly,
                onSelected: (v) {
                  setState(() {
                    _allocatedOnly = v;
                    _page = 1;
                  });
                  _loadDevices();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loadingDevices)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_devices.isEmpty)
            const ACard(
              child: Text(
                'Không tìm thấy thiết bị phù hợp.',
                textAlign: TextAlign.center,
              ),
            )
          else
            ..._devices.map((dev) {
              final id = (dev['deviceId'] ?? dev['id'] ?? '').toString();
              final status = (dev['status'] ?? '—').toString();
              final invState = (dev['inventoryState'] ?? '—').toString();
              final bat = dev['batteryLevel'];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            id,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: status == 'ACTIVE'
                                ? const Color(0xFFECFDF5)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: status == 'ACTIVE'
                                  ? const Color(0xFF047857)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kho giữ: ${_storeName(dev['custodyStoreId'], dev['custodyStore'])} • Định tuyến: ${_storeName(dev['storeId'], dev['store'])}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          '$invState • Pin ${bat ?? '--'}%',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _showDeviceOpsSheet(dev),
                          icon: const Icon(LucideIcons.wrench, size: 14),
                          label: const Text('Vận hành'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          if (_totalPages > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _page > 1
                      ? () {
                          setState(() => _page--);
                          _loadDevices();
                        }
                      : null,
                  child: const Text('← Trang trước'),
                ),
                Text(
                  'Trang $_page/$_totalPages',
                  style: const TextStyle(fontSize: 12),
                ),
                TextButton(
                  onPressed: _page < _totalPages
                      ? () {
                          setState(() => _page++);
                          _loadDevices();
                        }
                      : null,
                  child: const Text('Trang sau →'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildAllocateTab() {
    return RefreshIndicator(
      onRefresh: _loadUnassigned,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        children: [
          // Store Inventory Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tồn kho nút theo cửa hàng',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _inspectStoreId.isEmpty
                      ? null
                      : _inspectStoreId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: _stores.map((s) {
                    final id = (s['storeId'] ?? s['id']).toString();
                    return DropdownMenuItem(
                      value: id,
                      child: Text(
                        (s['name'] ?? 'CH #$id').toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (v) {
                    setState(() => _inspectStoreId = v ?? '');
                    if (_inspectStoreId.isNotEmpty)
                      _loadStoreInventory(_inspectStoreId);
                  },
                ),
                if (_storeInventory != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _kpi(
                        'Kho CH',
                        '${_storeInventory!['inStockInStore'] ?? 0}',
                        const Color(0xFF0E6BA8),
                      ),
                      const SizedBox(width: 8),
                      _kpi(
                        'Khách thuê',
                        '${_storeInventory!['rentedByCustomers'] ?? 0}',
                        const Color(0xFF059669),
                      ),
                      const SizedBox(width: 8),
                      _kpi(
                        'Tổng giữ',
                        '${_storeInventory!['totalCustody'] ?? 0}',
                        const Color(0xFF334155),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Kho tổng chưa cấp phát ($_unassignedTotalItems)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              FilledButton.icon(
                key: const ValueKey('unassigned-allocate-btn'),
                onPressed: _selectedAllocateIds.isEmpty
                    ? null
                    : _showAllocateDialog,
                icon: const Icon(LucideIcons.send, size: 14),
                label: Text('Cấp phát (${_selectedAllocateIds.length})'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('unassigned-search'),
            onChanged: _onUnassignedSearchChanged,
            decoration: InputDecoration(
              hintText: 'Tìm nút chưa cấp phát (deviceId, serial)...',
              prefixIcon: const Icon(LucideIcons.search, size: 16),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_loadingUnassigned)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_unassigned.isEmpty)
            const ACard(
              child: Text(
                'Kho tổng chưa cấp phát đang trống.',
                textAlign: TextAlign.center,
              ),
            )
          else
            ..._unassigned.map((dev) {
              final id = (dev['deviceId'] ?? dev['id'] ?? '').toString();
              final checked = _selectedAllocateIds.contains(id);
              return CheckboxListTile(
                value: checked,
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selectedAllocateIds.add(id);
                  } else {
                    _selectedAllocateIds.remove(id);
                  }
                }),
                tileColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text(
                  id,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  'Mã ghép: ${dev['pairingCode'] ?? '—'} • Serial: ${dev['serialNumber'] ?? '—'}',
                  style: const TextStyle(fontSize: 11.5),
                ),
              );
            }),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Semantics(
                label: 'Trang trước',
                button: true,
                enabled: !_loadingUnassigned && _unassignedPage > 1,
                child: IconButton(
                  key: const ValueKey('unassigned-previous-page'),
                  tooltip: 'Trang trước',
                  onPressed: _loadingUnassigned || _unassignedPage <= 1
                      ? null
                      : () => _loadUnassigned(page: _unassignedPage - 1),
                  icon: const Icon(LucideIcons.chevronLeft),
                ),
              ),
              Flexible(
                child: Text(
                  'Trang $_unassignedPage / $_unassignedTotalPages · $_unassignedTotalItems nút',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
              Semantics(
                label: 'Trang sau',
                button: true,
                enabled:
                    !_loadingUnassigned &&
                    _unassignedPage < _unassignedTotalPages,
                child: IconButton(
                  key: const ValueKey('unassigned-next-page'),
                  tooltip: 'Trang sau',
                  onPressed:
                      _loadingUnassigned ||
                          _unassignedPage >= _unassignedTotalPages
                      ? null
                      : () => _loadUnassigned(page: _unassignedPage + 1),
                  icon: const Icon(LucideIcons.chevronRight),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTemplatesTab() {
    return RefreshIndicator(
      onRefresh: _loadTemplates,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        children: [
          FilledButton.icon(
            onPressed: () => _showTemplateFormDialog(),
            icon: const Icon(LucideIcons.plus, size: 15),
            label: const Text('Tạo mẫu cấu hình thiết bị'),
          ),
          const SizedBox(height: 12),
          if (_loadingTemplates)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_templates.isEmpty)
            const ACard(
              child: Text(
                'Chưa có mẫu cấu hình nào.',
                textAlign: TextAlign.center,
              ),
            )
          else
            ..._templates.map((t) {
              final tmplId = (t['id'] ?? t['templateId']).toString();
              final isGlobal = t['storeId'] == null;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (t['name'] ?? 'Mẫu').toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isGlobal
                                ? const Color(0xFFEEF2FF)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isGlobal
                                ? 'Toàn hệ thống'
                                : _storeName(t['storeId']),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isGlobal
                                  ? const Color(0xFF4338CA)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if ((t['description'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        t['description'].toString(),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: () => _showDeployTemplateDialog(t),
                          icon: const Icon(LucideIcons.rocket, size: 14),
                          label: const Text('Triển khai'),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton.icon(
                          onPressed: () => _showTemplateFormDialog(editing: t),
                          icon: const Icon(LucideIcons.pencil, size: 13),
                          label: const Text('Sửa'),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () async {
                            try {
                              await _api.deleteTemplate(tmplId);
                              _snack('Đã xóa mẫu thiết bị.');
                              _loadTemplates();
                            } catch (e) {
                              _snack(
                                e is ApiException
                                    ? e.message
                                    : 'Không thể xóa mẫu.',
                                error: true,
                              );
                            }
                          },
                          icon: const Icon(
                            LucideIcons.trash2,
                            size: 17,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _kpi(String label, String val, Color color) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(
            val,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
        ],
      ),
    ),
  );
}

class _AllocateDevicesDialog extends StatefulWidget {
  const _AllocateDevicesDialog({
    required this.api,
    required this.activeStores,
    required this.deviceIds,
  });

  final SystemStaffApiService api;
  final List<Map<String, dynamic>> activeStores;
  final List<String> deviceIds;

  @override
  State<_AllocateDevicesDialog> createState() => _AllocateDevicesDialogState();
}

class _AllocateDevicesDialogState extends State<_AllocateDevicesDialog> {
  late String _targetStore;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _targetStore = widget.activeStores.isNotEmpty
        ? (widget.activeStores.first['storeId'] ??
                  widget.activeStores.first['id'] ??
                  '')
              .toString()
        : '';
  }

  Future<void> _submit() async {
    if (_submitting || _targetStore.isEmpty) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await widget.api.allocateToStore(
        storeId: _targetStore,
        deviceIds: widget.deviceIds,
      );
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e is ApiException ? e.message : 'Cấp phát thất bại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: Text(
          'Cấp phát ${widget.deviceIds.length} nút',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chuyển nút về kho cửa hàng (custodyStoreId); giữ riêng storeId định tuyến đơn.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              if (widget.activeStores.isEmpty)
                const Text(
                  'Không có cửa hàng đang hoạt động để cấp phát.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFFB45309),
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _targetStore.isEmpty ? null : _targetStore,
                  decoration: const InputDecoration(
                    labelText: 'Cửa hàng nhận nút',
                  ),
                  items: widget.activeStores.map((s) {
                    final id = (s['storeId'] ?? s['id']).toString();
                    return DropdownMenuItem(
                      value: id,
                      child: Text(
                        (s['name'] ?? 'CH #$id').toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _targetStore = v ?? ''),
                ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('allocate-confirm-cancel'),
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('allocate-confirm-submit'),
            onPressed:
                (_submitting ||
                    widget.activeStores.isEmpty ||
                    _targetStore.isEmpty)
                ? null
                : _submit,
            child: _submitting
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        key: ValueKey('allocate-confirm-busy'),
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Text('Đang cấp phát...'),
                    ],
                  )
                : const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }
}

class _BulkImportDevicesDialog extends StatefulWidget {
  const _BulkImportDevicesDialog({
    required this.api,
    required this.pickCsvText,
  });

  final SystemStaffApiService api;
  final Future<String?> Function() pickCsvText;

  @override
  State<_BulkImportDevicesDialog> createState() =>
      _BulkImportDevicesDialogState();
}

class _BulkImportDevicesDialogState extends State<_BulkImportDevicesDialog> {
  final _textCtrl = TextEditingController(
    text: 'SOB-M-001,SN-M-001,Nút mẫu 1\nSOB-M-002,SN-M-002,Nút mẫu 2',
  );
  late DeviceCsvParseResult _parseResult;
  bool _submitting = false;
  String? _error;
  Map<String, dynamic>? _importResult;

  @override
  void initState() {
    super.initState();
    _parseResult = DeviceCsvParser.parseAndValidate(_textCtrl.text);
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _reparse(String text) {
    setState(() {
      _error = null;
      _parseResult = DeviceCsvParser.parseAndValidate(text);
    });
  }

  Future<void> _pickFile() async {
    if (_submitting) return;
    try {
      final content = await widget.pickCsvText();
      if (content == null || !mounted) return;
      _textCtrl.text = content;
      _reparse(content);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Không đọc được tệp CSV: $e');
    }
  }

  void _removeRow(int index) {
    final next = List<DeviceCsvRow>.from(_parseResult.rows)..removeAt(index);
    setState(() {
      _error = null;
      _parseResult = DeviceCsvParser.validateRows(
        next,
        delimiter: _parseResult.delimiter,
      );
    });
  }

  void _removeAllInvalid() {
    final next = _parseResult.rows.where((r) => r.isValid).toList();
    setState(() {
      _error = null;
      _parseResult = DeviceCsvParser.validateRows(
        next,
        delimiter: _parseResult.delimiter,
      );
    });
  }

  Future<void> _editRow(int index) async {
    final row = _parseResult.rows[index];
    final updated = await showDialog<DeviceCsvRow>(
      context: context,
      builder: (_) => _EditCsvRowDialog(row: row),
    );
    if (updated == null || !mounted) return;
    final next = List<DeviceCsvRow>.from(_parseResult.rows);
    next[index] = updated;
    setState(() {
      _error = null;
      _parseResult = DeviceCsvParser.validateRows(
        next,
        delimiter: _parseResult.delimiter,
      );
    });
  }

  Future<void> _submit() async {
    if (_submitting || !_parseResult.canSubmit || _importResult != null) return;
    final payload = _parseResult.rows.map((r) => r.toPayload()).toList();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await widget.api.bulkImportDevices(rows: payload);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _importResult = res;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e is ApiException ? e.message : 'Nhập hàng loạt thất bại.';
      });
    }
  }

  Widget _buildResultView(Map<String, dynamic> res) {
    final total = res['total'] ?? _parseResult.rows.length;
    final succeeded =
        res['succeeded'] ?? res['imported'] ?? res['created'] ?? total;
    final failed = res['failed'] ?? 0;
    final results = (res['results'] is List)
        ? (res['results'] as List).whereType<Map>().toList()
        : (res['errors'] is List)
        ? (res['errors'] as List).whereType<Map>().toList()
        : const <Map>[];
    return SingleChildScrollView(
      key: const ValueKey('bulk-import-result'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tổng: $total • Thành công: $succeeded • Lỗi: $failed',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          if (res['message'] != null) ...[
            const SizedBox(height: 6),
            Text(
              res['message'].toString(),
              style: const TextStyle(fontSize: 12),
            ),
          ],
          if (results.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...results.take(20).map((item) {
              final id = item['deviceId'] ?? item['row'] ?? '';
              final reason =
                  item['error'] ?? item['message'] ?? item['status'] ?? '';
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $id: $reason',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF475569),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = _importResult;
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: Text(
          res != null ? 'Kết quả nhập CSV' : 'Nhập hàng loạt (CSV)',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: res != null
              ? _buildResultView(res)
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('bulk-import-pick-file'),
                        onPressed: _submitting ? null : _pickFile,
                        icon: const Icon(LucideIcons.upload, size: 15),
                        label: const Text('Chọn tệp CSV (UTF-8)'),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('bulk-import-text'),
                        controller: _textCtrl,
                        enabled: !_submitting,
                        maxLines: 4,
                        onChanged: _reparse,
                        decoration: const InputDecoration(
                          labelText: 'Hoặc dán nội dung CSV (, hoặc ;)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Hợp lệ: ${_parseResult.validCount} • Lỗi: ${_parseResult.invalidCount}'
                        '${_parseResult.exceededLimit ? ' (Vượt quá ${DeviceCsvParser.maxRows} dòng)' : ''}',
                        key: const ValueKey('bulk-import-summary'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color:
                              _parseResult.invalidCount > 0 ||
                                  _parseResult.exceededLimit
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFF166534),
                        ),
                      ),
                      if (_parseResult.invalidCount > 0) ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const ValueKey('bulk-import-remove-invalid'),
                            onPressed: _submitting ? null : _removeAllInvalid,
                            icon: const Icon(LucideIcons.trash2, size: 14),
                            label: const Text('Xoá tất cả dòng lỗi'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      ...List.generate(
                        _parseResult.rows.length > 50
                            ? 50
                            : _parseResult.rows.length,
                        (i) {
                          final r = _parseResult.rows[i];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: r.isValid
                                  ? const Color(0xFFF8FAFC)
                                  : const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: r.isValid
                                    ? const Color(0xFFE2E8F0)
                                    : const Color(0xFFFECACA),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.deviceId.isEmpty
                                            ? '(Thiếu ID)'
                                            : r.deviceId,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (!r.isValid)
                                        Text(
                                          r.errors.join(' • '),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFFB91C1C),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey('bulk-row-edit-$i'),
                                  tooltip: 'Sửa dòng',
                                  onPressed: _submitting
                                      ? null
                                      : () => _editRow(i),
                                  icon: const Icon(
                                    LucideIcons.pencil,
                                    size: 15,
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey('bulk-row-remove-$i'),
                                  tooltip: 'Xoá dòng',
                                  onPressed: _submitting
                                      ? null
                                      : () => _removeRow(i),
                                  icon: const Icon(LucideIcons.x, size: 15),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB91C1C),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
        actions: res != null
            ? [
                FilledButton(
                  key: const ValueKey('bulk-import-close'),
                  onPressed: () => Navigator.of(context).pop(res),
                  child: const Text('Đóng'),
                ),
              ]
            : [
                TextButton(
                  key: const ValueKey('bulk-import-cancel'),
                  onPressed: _submitting ? null : () => Navigator.pop(context),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const ValueKey('bulk-import-submit'),
                  onPressed: (_submitting || !_parseResult.canSubmit)
                      ? null
                      : _submit,
                  child: _submitting
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              key: ValueKey('bulk-import-busy'),
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('Đang nhập...'),
                          ],
                        )
                      : const Text('Nhập ngay'),
                ),
              ],
      ),
    );
  }
}

class _EditCsvRowDialog extends StatefulWidget {
  const _EditCsvRowDialog({required this.row});

  final DeviceCsvRow row;

  @override
  State<_EditCsvRowDialog> createState() => _EditCsvRowDialogState();
}

class _EditCsvRowDialogState extends State<_EditCsvRowDialog> {
  late final TextEditingController _idCtrl;
  late final TextEditingController _snCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _macCtrl;
  late final TextEditingController _codeCtrl;

  @override
  void initState() {
    super.initState();
    _idCtrl = TextEditingController(text: widget.row.deviceId);
    _snCtrl = TextEditingController(text: widget.row.serialNumber);
    _nameCtrl = TextEditingController(text: widget.row.customName);
    _macCtrl = TextEditingController(text: widget.row.macAddress);
    _codeCtrl = TextEditingController(text: widget.row.buttonCode);
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _snCtrl.dispose();
    _nameCtrl.dispose();
    _macCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Sửa dòng ${widget.row.lineNumber}',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('bulk-edit-device-id'),
              controller: _idCtrl,
              decoration: const InputDecoration(labelText: 'Device ID *'),
            ),
            TextField(
              controller: _snCtrl,
              decoration: const InputDecoration(labelText: 'Serial Number'),
            ),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên gợi nhớ'),
            ),
            TextField(
              key: const ValueKey('bulk-edit-mac'),
              controller: _macCtrl,
              decoration: const InputDecoration(labelText: 'MAC Address'),
            ),
            TextField(
              key: const ValueKey('bulk-edit-button-code'),
              controller: _codeCtrl,
              decoration: const InputDecoration(labelText: 'Button Code'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const ValueKey('bulk-edit-save'),
          onPressed: () => Navigator.pop(
            context,
            widget.row.copyWith(
              deviceId: _idCtrl.text.trim(),
              serialNumber: _snCtrl.text.trim(),
              customName: _nameCtrl.text.trim(),
              macAddress: _macCtrl.text.trim(),
              buttonCode: _codeCtrl.text.trim(),
            ),
          ),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

class _DeployTemplateDialog extends StatefulWidget {
  const _DeployTemplateDialog({required this.api, required this.tmpl});

  final SystemStaffApiService api;
  final Map<String, dynamic> tmpl;

  @override
  State<_DeployTemplateDialog> createState() => _DeployTemplateDialogState();
}

class _DeployTemplateDialogState extends State<_DeployTemplateDialog> {
  final _idsCtrl = TextEditingController();
  final _prefixCtrl = TextEditingController(text: 'SOB-');
  final _startCtrl = TextEditingController(text: '1');
  final _endCtrl = TextEditingController(text: '10');
  final _padCtrl = TextEditingController(text: '6');

  bool _useRange = false;
  bool _submitting = false;
  String? _error;
  Map<String, dynamic>? _deployRes;

  @override
  void dispose() {
    _idsCtrl.dispose();
    _prefixCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _padCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final tmplId = (widget.tmpl['id'] ?? widget.tmpl['templateId']).toString();
    final Map<String, dynamic> body;

    if (!_useRange) {
      final normalized = _idsCtrl.text
          .split(RegExp(r'[,\s]+'))
          .map((s) => s.trim().toUpperCase())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      if (normalized.isEmpty || normalized.length > 100) {
        setState(() => _error = 'Cần từ 1 đến 100 mã thiết bị hợp lệ.');
        return;
      }
      body = {'deviceIds': normalized};
    } else {
      final prefix = _prefixCtrl.text.trim();
      final start = int.tryParse(_startCtrl.text.trim());
      final end = int.tryParse(_endCtrl.text.trim());
      final pad = int.tryParse(_padCtrl.text.trim());
      if (start == null || end == null || start < 0 || end < start) {
        setState(() => _error = 'Dải số bắt đầu/kết thúc không hợp lệ.');
        return;
      }
      if ((end - start + 1) > 100) {
        setState(() => _error = 'Dải mã hợp lệ tối đa 100 thiết bị.');
        return;
      }
      if (pad == null || pad < 1 || pad > 8) {
        setState(() => _error = 'Đệm 0 (padLength) phải từ 1 đến 8.');
        return;
      }
      body = {
        'prefix': prefix,
        'startRange': start,
        'endRange': end,
        'padLength': pad,
      };
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await widget.api.deployTemplate(tmplId, body);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _deployRes = res;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e is ApiException ? e.message : 'Triển khai thất bại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = _deployRes;
    final rawResults = res?['results'];
    final detailList = rawResults is List
        ? rawResults.whereType<Map>().toList()
        : const <Map>[];
    final total = res?['total'] ?? detailList.length;
    final succeeded = res?['succeeded'] ?? 0;
    final failed = res?['failed'] ?? 0;

    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: Text(
          'Triển khai: ${widget.tmpl['name']}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tối đa 100 nút/lần (padLength 1–8). BE kiểm tra SP mặc định theo storeId định tuyến.',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    key: const ValueKey('template-mode-list'),
                    label: const Text(
                      'Danh sách mã',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    selected: !_useRange,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() {
                            _useRange = false;
                            _error = null;
                          }),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: const ValueKey('template-mode-range'),
                    label: const Text(
                      'Dải mã',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    selected: _useRange,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() {
                            _useRange = true;
                            _error = null;
                          }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!_useRange)
                TextField(
                  key: const ValueKey('template-deploy-ids'),
                  controller: _idsCtrl,
                  enabled: !_submitting,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'SOB-000001, SOB-000002',
                    border: OutlineInputBorder(),
                  ),
                )
              else ...[
                TextField(
                  key: const ValueKey('template-deploy-prefix'),
                  controller: _prefixCtrl,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Tiền tố (Prefix)',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('template-deploy-start'),
                        controller: _startCtrl,
                        enabled: !_submitting,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Từ số',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('template-deploy-end'),
                        controller: _endCtrl,
                        enabled: !_submitting,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Đến số',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('template-deploy-pad'),
                        controller: _padCtrl,
                        enabled: !_submitting,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Đệm 0 (1-8)',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('template-deploy-error'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (res != null) ...[
                const SizedBox(height: 10),
                Container(
                  key: const ValueKey('template-deploy-result'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((res['message'] ?? '').toString().isNotEmpty) ...[
                        Text(
                          res['message'].toString(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        'Tổng: $total · Thành công: $succeeded · Thất bại: $failed',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (detailList.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        ...detailList.map((r) {
                          final ok = r['success'] == true;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '${ok ? "✓" : "✕"} ${r['deviceId'] ?? ''}: ${r['message'] ?? r['reason'] ?? r['error'] ?? (ok ? "Thành công" : "Thất bại")}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: ok
                                    ? const Color(0xFF047857)
                                    : const Color(0xFFDC2626),
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('template-deploy-close'),
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
          FilledButton(
            key: const ValueKey('template-deploy-submit'),
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        key: ValueKey('template-deploy-busy'),
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Text('Đang triển khai...'),
                    ],
                  )
                : const Text('Triển khai'),
          ),
        ],
      ),
    );
  }
}
