import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../services/api_client.dart';
import '../../services/system_staff_api_service.dart';
import '../../services/system_staff_warranty_events.dart';
import '../../widgets/sample_a.dart';

/// Màn hình Bảo hành kỹ thuật cho SYSTEM_STAFF:
/// - Xem danh sách & chi tiết phiếu bảo hành (có ảnh chụp rentalId/khách/cửa hàng)
/// - Apply only Backend-supported warranty transitions with confirmation.
class SystemStaffWarrantyScreen extends StatefulWidget {
  const SystemStaffWarrantyScreen({super.key, this.api, this.eventSource});

  final SystemStaffWarrantyApi? api;
  final SystemStaffWarrantyEventSource? eventSource;

  @override
  State<SystemStaffWarrantyScreen> createState() =>
      _SystemStaffWarrantyScreenState();
}

class _SystemStaffWarrantyScreenState extends State<SystemStaffWarrantyScreen> {
  late final SystemStaffWarrantyApi _api;
  late final SystemStaffWarrantyEventSource _eventSource;
  WarrantyEventSubscription? _eventSubscription;
  final _deviceFilterController = TextEditingController();
  final _storeFilterController = TextEditingController();

  List<Map<String, dynamic>> _tickets = [];
  bool _loading = true;
  String _statusFilter = '';
  String _groupFilter = '';
  int _page = 1;
  int _totalPages = 1;
  int _totalItems = 0;
  int _loadGeneration = 0;
  final Set<String> _busyTicketIds = {};
  final Set<String> _blockedExtensionIds = {};
  final Set<String> _extensionLandedIds = {};

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? SystemStaffApiService();
    _eventSource =
        widget.eventSource ?? SocketIoSystemStaffWarrantyEventSource();
    _load();
    try {
      _eventSubscription = _eventSource.subscribe((_) {
        if (mounted) _load(recoverOutOfRange: true);
      });
    } catch (_) {
      // Realtime is progressive enhancement; HTTP remains fully usable.
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    _eventSubscription?.cancel();
    _deviceFilterController.dispose();
    _storeFilterController.dispose();
    super.dispose();
  }

  int _paginationInt(dynamic value, int fallback) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  bool _isCurrentLoad(int generation) =>
      mounted && generation == _loadGeneration;

  Future<void> _load({
    int? page,
    bool resetPage = false,
    bool recoverOutOfRange = false,
  }) async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    final requestedPage = resetPage ? 1 : (page ?? _page);
    setState(() {
      _loading = true;
      if (resetPage) {
        _tickets = [];
        _page = 1;
        _totalPages = 1;
        _totalItems = 0;
      }
    });
    try {
      final res = await _api.listWarrantyTickets(
        status: _statusFilter.isEmpty ? null : _statusFilter,
        faultGroup: _groupFilter.isEmpty ? null : _groupFilter,
        deviceId: _deviceFilterController.text.trim().isEmpty
            ? null
            : _deviceFilterController.text.trim(),
        storeId: _storeFilterController.text.trim().isEmpty
            ? null
            : _storeFilterController.text.trim(),
        page: requestedPage,
        pageSize: 20,
      );
      if (!_isCurrentLoad(generation)) return;
      final responsePage = _paginationInt(
        res.pagination['page'],
        requestedPage,
      );
      final responseTotalPages = _paginationInt(
        res.pagination['totalPages'],
        1,
      );
      final responseTotalItems = _paginationInt(
        res.pagination['totalItems'] ?? res.pagination['total'],
        res.items.length,
      );
      if (recoverOutOfRange &&
          res.items.isEmpty &&
          requestedPage > responseTotalPages) {
        await _load(page: responseTotalPages < 1 ? 1 : responseTotalPages);
        return;
      }
      setState(() {
        _tickets = res.items;
        _page = responsePage;
        _totalPages = responseTotalPages < 1 ? 1 : responseTotalPages;
        _totalItems = responseTotalItems;
        _blockedExtensionIds.clear();
      });
    } catch (e) {
      if (!_isCurrentLoad(generation)) return;
      _snack(
        e is ApiException ? e.message : 'Không tải được phiếu bảo hành.',
        error: true,
      );
    } finally {
      if (_isCurrentLoad(generation)) {
        setState(() => _loading = false);
      }
    }
  }

  void _applyFilters() => _load(resetPage: true);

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

  String _errText(Object e, String fallback) {
    if (e is ApiException) {
      if (e.statusCode == 409) {
        return 'Xung đột (409): ${e.message}';
      }
      return e.message;
    }
    return fallback;
  }

  String _formatMoney(dynamic value) {
    final amount = value is num
        ? value.round()
        : int.tryParse(value?.toString() ?? '');
    if (amount == null) return 'Chưa có';
    final negative = amount < 0;
    final digits = amount.abs().toString();
    final grouped = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return '${negative ? '-' : ''}$grouped ₫';
  }

  String _formatPercent(dynamic value) {
    final percent = value is num
        ? value
        : num.tryParse(value?.toString() ?? '');
    if (percent == null) return 'Chưa có';
    return '${percent % 1 == 0 ? percent.toInt() : percent}%';
  }

  Future<void> _showDetail(Map<String, dynamic> rawTicket) async {
    final id = (rawTicket['ticketId'] ?? rawTicket['id']).toString();
    Map<String, dynamic> detail = rawTicket;
    try {
      detail = await _api.getWarrantyTicket(id);
    } catch (_) {}
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Phiếu ${detail['ticketCode'] ?? '#$id'}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _row(
                'Mã nút lỗi',
                (detail['deviceId'] ?? detail['button']?['deviceId'] ?? '—')
                    .toString(),
              ),
              _row(
                'Nút đổi 1-1',
                (detail['replacementDeviceId'] ??
                        detail['replacementButton']?['deviceId'] ??
                        '—')
                    .toString(),
              ),
              _row(
                'Nhóm / Mã lỗi',
                '${detail['faultGroup']} · ${detail['faultCode']}',
              ),
              _row('Trạng thái', (detail['status'] ?? '—').toString()),
              _row(
                'Rental Snapshot',
                (detail['rentalId'] ?? detail['snapshotRentalId'] ?? '—')
                    .toString(),
              ),
              _row(
                'Ghi chú kiểm tra',
                (detail['inspectionNote'] ?? '—').toString(),
              ),
              if (detail['adminNote'] != null)
                _row('Ghi chú xử lý', detail['adminNote'].toString()),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B)),
        children: [
          TextSpan(
            text: '$k: ',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: v),
        ],
      ),
    ),
  );

  Future<void> _showCreateTicketDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _CreateWarrantyTicketDialog(api: _api),
    );
    if (ok == true) {
      _snack('Đã tạo phiếu bảo hành thành công!');
      await _load(recoverOutOfRange: true);
    }
  }

  Future<void> _showSwapDialog(Map<String, dynamic> ticket) async {
    final id = (ticket['ticketId'] ?? ticket['id']).toString();
    if (_busyTicketIds.contains(id)) return;
    final replaceCtrl = TextEditingController();
    final noteCtrl = TextEditingController(
      text: 'Đã duyệt đổi mới 1-1 từ kho.',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Duyệt đổi nút 1-1',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nút thay thế tự động kế thừa hợp đồng thuê, khách hàng và cấu hình.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: replaceCtrl,
              decoration: const InputDecoration(
                labelText: 'Mã nút thay thế (để trống = tự chọn)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Ghi chú kỹ thuật'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('warranty-swap-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận đổi'),
          ),
        ],
      ),
    );
    final replacementDeviceId = replaceCtrl.text.trim();
    final adminNote = noteCtrl.text.trim();
    replaceCtrl.dispose();
    noteCtrl.dispose();
    if (ok != true) return;
    if (!_beginAction(id)) return;
    try {
      await _api.approveSwap(
        id,
        replacementDeviceId: replacementDeviceId,
        adminNote: adminNote,
      );
      _snack('Duyệt đổi 1-1 thành công!');
      await _load(recoverOutOfRange: true);
    } catch (e) {
      _snack(_errText(e, 'Không thể duyệt đổi 1-1.'), error: true);
    } finally {
      _endAction(id);
    }
  }

  bool _beginAction(String id) {
    if (_busyTicketIds.contains(id)) return false;
    setState(() => _busyTicketIds.add(id));
    return true;
  }

  void _endAction(String id) {
    if (mounted) setState(() => _busyTicketIds.remove(id));
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    required String keyName,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(message)),
          actions: [
            TextButton(
              key: ValueKey('$keyName-cancel'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              key: ValueKey('$keyName-confirm'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _runConfirmedAction(
    Map<String, dynamic> ticket, {
    required String title,
    required String message,
    required String confirmLabel,
    required String keyName,
    required Future<void> Function(String id) action,
    required String successMessage,
    required String failureMessage,
  }) async {
    final id = (ticket['ticketId'] ?? ticket['id']).toString();
    if (_busyTicketIds.contains(id)) return;
    final confirmed = await _confirmAction(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      keyName: keyName,
    );
    if (!confirmed || !_beginAction(id)) return;
    try {
      await action(id);
      _snack(successMessage);
      await _load(recoverOutOfRange: true);
    } catch (e) {
      _snack(_errText(e, failureMessage), error: true);
    } finally {
      _endAction(id);
    }
  }

  String _deviceId(Map<String, dynamic> ticket) =>
      (ticket['deviceId'] ?? ticket['button']?['deviceId'] ?? '').toString();

  DateTime? _warrantyUntil(Map<String, dynamic> device) => DateTime.tryParse(
    (device['warrantyUntil'] ?? device['data']?['warrantyUntil'] ?? '')
        .toString(),
  );

  bool _isUncertain(Object error) =>
      error is ApiException &&
      (error.statusCode <= 0 ||
          error.statusCode == 408 ||
          error.statusCode == 504);

  Future<void> _extendWarranty(Map<String, dynamic> ticket) async {
    final id = (ticket['ticketId'] ?? ticket['id']).toString();
    final deviceId = _deviceId(ticket);
    if (_busyTicketIds.contains(id) || _blockedExtensionIds.contains(id)) {
      return;
    }
    final confirmed = await _confirmAction(
      title: 'Gia hạn bảo hành',
      message: _extensionLandedIds.contains(id)
          ? 'Gia hạn đã được máy chủ ghi nhận. Chỉ hoàn tất phiếu, không gia hạn lại.'
          : 'Gia hạn thiết bị thêm 6 tháng rồi hoàn tất phiếu?',
      confirmLabel: 'Xác nhận',
      keyName: 'warranty-extend',
    );
    if (!confirmed || !_beginAction(id)) return;
    DateTime? beforeWarranty;
    try {
      if (!_extensionLandedIds.contains(id)) {
        final beforeDevice = await _api.getWarrantyDevice(deviceId);
        final beforeTicket = await _api.getWarrantyTicket(id);
        if ((beforeTicket['status'] ?? '').toString() != 'PENDING') {
          throw ApiException(
            message: 'Phiếu không còn ở trạng thái chờ xử lý.',
            statusCode: 409,
          );
        }
        beforeWarranty = _warrantyUntil(beforeDevice);
        if (beforeWarranty == null) {
          throw ApiException(
            message: 'Không đọc được hạn bảo hành hiện tại. Hãy làm mới.',
            statusCode: 409,
          );
        }
        await _api.extendWarrantyDevice(deviceId, months: 6);
        _extensionLandedIds.add(id);
      }
      await _api.resolveWarrantyTicket(
        id,
        adminNote: 'Gia hạn bảo hành 6 tháng và hoàn tất phiếu.',
      );
      _extensionLandedIds.remove(id);
      _snack('Đã gia hạn bảo hành và hoàn tất phiếu.');
      await _load(recoverOutOfRange: true);
    } catch (e) {
      if (_isUncertain(e)) {
        await _reconcileExtension(
          ticketId: id,
          deviceId: deviceId,
          beforeWarranty: beforeWarranty,
        );
      } else if (_extensionLandedIds.contains(id)) {
        _snack(
          'Gia hạn đã được ghi nhận nhưng chưa hoàn tất phiếu. Thử lại sẽ chỉ hoàn tất phiếu.',
          error: true,
        );
      } else {
        _snack(_errText(e, 'Không thể gia hạn bảo hành.'), error: true);
      }
    } finally {
      _endAction(id);
    }
  }

  Future<void> _reconcileExtension({
    required String ticketId,
    required String deviceId,
    required DateTime? beforeWarranty,
  }) async {
    try {
      final device = await _api.getWarrantyDevice(deviceId);
      final ticket = await _api.getWarrantyTicket(ticketId);
      final status = (ticket['status'] ?? '').toString();
      final afterWarranty = _warrantyUntil(device);
      if (status == 'RESOLVED') {
        _extensionLandedIds.remove(ticketId);
        _snack('Máy chủ xác nhận phiếu đã hoàn tất.');
        await _load(recoverOutOfRange: true);
        return;
      }
      if (status == 'PENDING' &&
          beforeWarranty != null &&
          afterWarranty != null &&
          afterWarranty.isAfter(beforeWarranty)) {
        _extensionLandedIds.add(ticketId);
        try {
          await _api.resolveWarrantyTicket(
            ticketId,
            adminNote: 'Hoàn tất phiếu sau khi đối soát gia hạn.',
          );
          _extensionLandedIds.remove(ticketId);
          _snack('Đã đối soát gia hạn và hoàn tất phiếu.');
          await _load(recoverOutOfRange: true);
        } catch (e) {
          _snack(
            'Gia hạn đã được ghi nhận; chưa thể hoàn tất phiếu. Thử lại để chỉ hoàn tất.',
            error: true,
          );
        }
        return;
      }
      if (status == 'PENDING' &&
          beforeWarranty != null &&
          afterWarranty != null &&
          afterWarranty.isAtSameMomentAs(beforeWarranty)) {
        _extensionLandedIds.remove(ticketId);
        _snack('Gia hạn chưa được ghi nhận. Có thể thử lại.', error: true);
        return;
      }
      _blockedExtensionIds.add(ticketId);
      _snack(
        'Không thể đối soát trạng thái gia hạn. Hãy làm mới trước khi thao tác lại.',
        error: true,
      );
    } catch (_) {
      _blockedExtensionIds.add(ticketId);
      _snack(
        'Không thể đọc trạng thái máy chủ. Hãy làm mới trước khi thao tác lại.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: AContent(
        maxWidth: SampleA.listWidth,
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Row(
                  children: [
                    if (Navigator.of(context).canPop()) ...[
                      IconButton(
                        tooltip: 'Quay lại',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(LucideIcons.arrowLeft, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bảo hành kỹ thuật', style: SampleA.title),
                          SizedBox(height: 2),
                          Text(
                            'Thao tác bảo hành theo trạng thái máy chủ',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Làm mới',
                      onPressed: _loading ? null : _load,
                      icon: const Icon(LucideIcons.refreshCw, size: 19),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _showCreateTicketDialog,
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Lập phiếu'),
                  ),
                ),
                const SizedBox(height: 10),
                ACard(
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        key: const ValueKey('warranty-status-filter'),
                        initialValue: _statusFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Trạng thái',
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: '',
                            child: Text('Mọi trạng thái'),
                          ),
                          DropdownMenuItem(
                            value: 'PENDING',
                            child: Text('Chờ xử lý'),
                          ),
                          DropdownMenuItem(
                            value: 'APPROVED_SWAP',
                            child: Text('Đã đổi 1-1'),
                          ),
                          DropdownMenuItem(
                            value: 'RESOLVED',
                            child: Text('Hoàn tất'),
                          ),
                          DropdownMenuItem(
                            value: 'REJECTED',
                            child: Text('Từ chối'),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _statusFilter = v ?? '');
                          _applyFilters();
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        key: const ValueKey('warranty-group-filter'),
                        initialValue: _groupFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Nhóm lỗi',
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: '',
                            child: Text('Mọi nhóm lỗi'),
                          ),
                          DropdownMenuItem(
                            value: 'GROUP_A',
                            child: Text('Nhóm A'),
                          ),
                          DropdownMenuItem(
                            value: 'GROUP_B',
                            child: Text('Nhóm B'),
                          ),
                          DropdownMenuItem(
                            value: 'GROUP_C',
                            child: Text('Nhóm C'),
                          ),
                          DropdownMenuItem(
                            value: 'GROUP_D',
                            child: Text('Nhóm D'),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _groupFilter = v ?? '');
                          _applyFilters();
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const ValueKey('warranty-device-filter'),
                        controller: _deviceFilterController,
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          labelText: 'Mã thiết bị',
                          isDense: true,
                        ),
                        onChanged: (_) => _applyFilters(),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const ValueKey('warranty-store-filter'),
                        controller: _storeFilterController,
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          labelText: 'Mã cửa hàng',
                          isDense: true,
                        ),
                        onChanged: (_) => _applyFilters(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_tickets.isEmpty)
                  const ACard(
                    child: Text(
                      'Chưa có phiếu bảo hành nào.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ..._tickets.map((t) {
                    final code =
                        (t['ticketCode'] ?? '#${t['ticketId'] ?? t['id']}')
                            .toString();
                    final devId =
                        (t['deviceId'] ?? t['button']?['deviceId'] ?? '—')
                            .toString();
                    final group = (t['faultGroup'] ?? '').toString();
                    final status = (t['status'] ?? '').toString();
                    final ticketId = (t['ticketId'] ?? t['id']).toString();
                    final busy = _busyTicketIds.contains(ticketId);
                    final knownGroup = const {
                      'GROUP_A',
                      'GROUP_B',
                      'GROUP_C',
                      'GROUP_D',
                    }.contains(group);
                    final knownStatus = const {
                      'PENDING',
                      'APPROVED_SWAP',
                    }.contains(status);
                    final hasKnownPolicy = knownGroup && knownStatus;
                    final hasFinancialData = [
                      t['depositAmount'],
                      t['deductionPercent'],
                      t['deductionAmount'],
                      t['refundAmount'],
                    ].any((value) => value != null);
                    return Container(
                      key: ValueKey('warranty-ticket-$ticketId'),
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
                                  '$devId · $code',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: status == 'PENDING'
                                      ? const Color(0xFFFFFBEB)
                                      : status == 'RESOLVED'
                                      ? const Color(0xFFECFDF5)
                                      : const Color(0xFFE0F2FE),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  status,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$group · ${t['faultCode'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0E6BA8),
                            ),
                          ),
                          if ((t['inspectionNote'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              t['inspectionNote'].toString(),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                          if (hasFinancialData) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tiền cọc: ${_formatMoney(t['depositAmount'])}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Khấu trừ: ${_formatPercent(t['deductionPercent'])}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Tiền khấu trừ: ${_formatMoney(t['deductionAmount'])}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Tiền hoàn trả: ${_formatMoney(t['refundAmount'])}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          if (busy)
                            Semantics(
                              liveRegion: true,
                              label: 'Đang xử lý phiếu bảo hành',
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: LinearProgressIndicator(),
                              ),
                            ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: busy ? null : () => _showDetail(t),
                                icon: const Icon(LucideIcons.eye, size: 13),
                                label: const Text(
                                  'Chi tiết',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              if (hasKnownPolicy &&
                                  status == 'PENDING' &&
                                  group == 'GROUP_A')
                                FilledButton.icon(
                                  key: const ValueKey('warranty-swap-action'),
                                  onPressed: busy
                                      ? null
                                      : () => _showSwapDialog(t),
                                  icon: const Icon(
                                    LucideIcons.refreshCw,
                                    size: 13,
                                  ),
                                  label: const Text(
                                    'Đổi 1-1',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              if (hasKnownPolicy &&
                                  status == 'PENDING' &&
                                  (group == 'GROUP_C' || group == 'GROUP_D'))
                                FilledButton.icon(
                                  key: const ValueKey('warranty-lock-action'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC2626),
                                  ),
                                  onPressed: busy
                                      ? null
                                      : () => _runConfirmedAction(
                                          t,
                                          title: 'Khóa thiết bị',
                                          message:
                                              'Khóa thiết bị lỗi theo chính sách bảo hành?',
                                          confirmLabel: 'Khóa thiết bị',
                                          keyName: 'warranty-lock',
                                          action: (id) => _api.lockWarrantyDevice(
                                            id,
                                            adminNote:
                                                'Khóa thiết bị lỗi theo chính sách bảo hành.',
                                          ),
                                          successMessage:
                                              'Đã khóa thiết bị lỗi.',
                                          failureMessage:
                                              'Không thể khóa thiết bị.',
                                        ),
                                  icon: const Icon(LucideIcons.lock, size: 13),
                                  label: const Text(
                                    'Khóa nút',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              if (hasKnownPolicy &&
                                  status == 'PENDING' &&
                                  group == 'GROUP_B')
                                FilledButton.icon(
                                  key: const ValueKey('warranty-hold-action'),
                                  onPressed: busy
                                      ? null
                                      : () => _runConfirmedAction(
                                          t,
                                          title: 'Cấu hình nhấn giữ',
                                          message:
                                              'Đặt HOLD 2000 ms rồi hoàn tất phiếu?',
                                          confirmLabel: 'Áp dụng',
                                          keyName: 'warranty-hold',
                                          action: (id) async {
                                            await _api
                                                .updateWarrantyDeviceBehavior(
                                                  _deviceId(t),
                                                  clickBehavior: 'HOLD',
                                                  holdDurationMs: 2000,
                                                );
                                            await _api.resolveWarrantyTicket(
                                              id,
                                              adminNote:
                                                  'Đã cấu hình HOLD 2000 ms.',
                                            );
                                          },
                                          successMessage:
                                              'Đã cấu hình nhấn giữ và hoàn tất phiếu.',
                                          failureMessage:
                                              'Không thể cấu hình nhấn giữ.',
                                        ),
                                  icon: const Icon(LucideIcons.timer, size: 13),
                                  label: const Text(
                                    'Nhấn giữ 2 giây',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              if (hasKnownPolicy &&
                                  (status == 'PENDING' ||
                                      status == 'APPROVED_SWAP'))
                                OutlinedButton(
                                  key: const ValueKey(
                                    'warranty-resolve-action',
                                  ),
                                  onPressed: busy
                                      ? null
                                      : () => _runConfirmedAction(
                                          t,
                                          title: 'Hoàn tất phiếu',
                                          message:
                                              'Xác nhận hoàn tất phiếu bảo hành?',
                                          confirmLabel: 'Hoàn tất',
                                          keyName: 'warranty-resolve',
                                          action: (id) =>
                                              _api.resolveWarrantyTicket(
                                                id,
                                                adminNote:
                                                    'Hoàn tất xử lý bảo hành kỹ thuật.',
                                              ),
                                          successMessage:
                                              'Đã hoàn tất phiếu bảo hành.',
                                          failureMessage:
                                              'Không thể hoàn tất phiếu.',
                                        ),
                                  child: const Text(
                                    'Hoàn tất',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              if (hasKnownPolicy && status == 'PENDING')
                                TextButton(
                                  key: const ValueKey('warranty-reject-action'),
                                  onPressed: busy
                                      ? null
                                      : () => _runConfirmedAction(
                                          t,
                                          title: 'Từ chối phiếu',
                                          message:
                                              'Xác nhận từ chối phiếu bảo hành?',
                                          confirmLabel: 'Từ chối',
                                          keyName: 'warranty-reject',
                                          action: (id) =>
                                              _api.rejectWarrantyTicket(
                                                id,
                                                adminNote:
                                                    'Từ chối phiếu bảo hành.',
                                              ),
                                          successMessage:
                                              'Đã từ chối phiếu bảo hành.',
                                          failureMessage:
                                              'Không thể từ chối phiếu.',
                                        ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFDC2626),
                                  ),
                                  child: const Text(
                                    'Từ chối',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              if (hasKnownPolicy && status == 'PENDING')
                                OutlinedButton.icon(
                                  key: const ValueKey('warranty-extend-action'),
                                  onPressed:
                                      busy ||
                                          _blockedExtensionIds.contains(
                                            ticketId,
                                          )
                                      ? null
                                      : () => _extendWarranty(t),
                                  icon: const Icon(
                                    LucideIcons.calendarPlus,
                                    size: 13,
                                  ),
                                  label: Text(
                                    _extensionLandedIds.contains(ticketId)
                                        ? 'Hoàn tất gia hạn'
                                        : 'Gia hạn 6 tháng',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      key: const ValueKey('warranty-previous-page'),
                      tooltip: 'Trang trước',
                      onPressed: _loading || _page <= 1
                          ? null
                          : () => _load(page: _page - 1),
                      icon: const Icon(LucideIcons.chevronLeft),
                    ),
                    Flexible(
                      child: Text(
                        'Trang $_page / $_totalPages · $_totalItems phiếu',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('warranty-next-page'),
                      tooltip: 'Trang sau',
                      onPressed: _loading || _page >= _totalPages
                          ? null
                          : () => _load(page: _page + 1),
                      icon: const Icon(LucideIcons.chevronRight),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateWarrantyTicketDialog extends StatefulWidget {
  const _CreateWarrantyTicketDialog({required this.api});

  final SystemStaffWarrantyApi api;

  @override
  State<_CreateWarrantyTicketDialog> createState() =>
      _CreateWarrantyTicketDialogState();
}

class _CreateWarrantyTicketDialogState
    extends State<_CreateWarrantyTicketDialog> {
  static const _faults = <String, List<String>>{
    'GROUP_A': ['LOW_BATTERY', 'BUTTON_STUCK', 'HARDWARE_FAULT'],
    'GROUP_B': ['WIFI_CHANGED', 'CHILD_SPAM_DETECTED'],
    'GROUP_C': ['TIER_C_SHELL_CRACK_30%'],
    'GROUP_D': [
      'WATER_DAMAGE',
      'FIRE_HEAT_DAMAGE',
      'PCB_CRUSHED',
      'DEVICE_LOST',
    ],
  };

  final _formKey = GlobalKey<FormState>();
  final _deviceController = TextEditingController();
  final _storeController = TextEditingController();
  final _depositController = TextEditingController(text: '0');
  final _deductionController = TextEditingController(text: '0');
  final _noteController = TextEditingController();
  String _group = 'GROUP_A';
  String _fault = 'LOW_BATTERY';
  bool _busy = false;
  String? _submitError;

  @override
  void dispose() {
    _deviceController.dispose();
    _storeController.dispose();
    _depositController.dispose();
    _deductionController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _policyDeduction => switch (_group) {
    'GROUP_C' => 30,
    'GROUP_D' => 100,
    _ => 0,
  };

  void _changeGroup(String value) {
    setState(() {
      _group = value;
      _fault = _faults[value]!.first;
      _deductionController.text = _policyDeduction.toString();
      _submitError = null;
    });
  }

  String? _validateDeposit(String? raw) {
    final value = int.tryParse(raw?.trim() ?? '');
    if (value == null) return 'Tiền cọc phải là số nguyên VND.';
    if (value < 0) return 'Tiền cọc không được âm.';
    return null;
  }

  String? _validateStore(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty || RegExp(r'^\d+$').hasMatch(value)) return null;
    return 'Mã cửa hàng chỉ được chứa chữ số.';
  }

  String? _validateDeduction(String? raw) {
    final value = int.tryParse(raw?.trim() ?? '');
    if (value == null) return 'Khấu trừ phải là số nguyên.';
    if (_group == 'GROUP_D' && (value < 70 || value > 100)) {
      return 'Nhóm D chỉ cho phép khấu trừ từ 70 đến 100%.';
    }
    if (_group != 'GROUP_D' && value != _policyDeduction) {
      return 'Nhóm ${_group.substring(6)} bắt buộc mức $_policyDeduction%.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _submitError = null;
    });
    try {
      await widget.api.createWarrantyTicket(
        deviceId: _deviceController.text,
        faultGroup: _group,
        faultCode: _fault,
        storeId: _storeController.text,
        depositAmount: int.parse(_depositController.text.trim()),
        deductionPercent: int.parse(_deductionController.text.trim()),
        inspectionNote: _noteController.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _submitError = error is ApiException
            ? error.message
            : 'Không thể tạo phiếu bảo hành. Vui lòng thử lại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text(
          'Lập phiếu bảo hành',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 480,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              key: const ValueKey('warranty-create-scroll'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    key: const ValueKey('warranty-create-device'),
                    controller: _deviceController,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Mã thiết bị *',
                      hintText: 'VD: SOB-000003',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Vui lòng nhập mã thiết bị.'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: const ValueKey('warranty-create-group'),
                    initialValue: _group,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Nhóm lỗi *'),
                    items: const [
                      DropdownMenuItem(
                        value: 'GROUP_A',
                        child: Text('Nhóm A · 0%'),
                      ),
                      DropdownMenuItem(
                        value: 'GROUP_B',
                        child: Text('Nhóm B · 0%'),
                      ),
                      DropdownMenuItem(
                        value: 'GROUP_C',
                        child: Text('Nhóm C · 30%'),
                      ),
                      DropdownMenuItem(
                        value: 'GROUP_D',
                        child: Text('Nhóm D · 70–100%'),
                      ),
                    ],
                    onChanged: _busy ? null : (value) => _changeGroup(value!),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: const ValueKey('warranty-create-fault'),
                    initialValue: _fault,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Mã lỗi *'),
                    items: _faults[_group]!
                        .map(
                          (code) =>
                              DropdownMenuItem(value: code, child: Text(code)),
                        )
                        .toList(),
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _fault = value!),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const ValueKey('warranty-create-store'),
                    controller: _storeController,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Mã cửa hàng (không bắt buộc)',
                    ),
                    keyboardType: TextInputType.number,
                    validator: _validateStore,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const ValueKey('warranty-create-deposit'),
                    controller: _depositController,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Tiền cọc (VND) *',
                    ),
                    validator: _validateDeposit,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const ValueKey('warranty-create-deduction'),
                    controller: _deductionController,
                    enabled: !_busy && _group == 'GROUP_D',
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Khấu trừ (%) *',
                      helperText: _group == 'GROUP_D'
                          ? 'Nhập số nguyên từ 70 đến 100.'
                          : 'Mức cố định theo nhóm: $_policyDeduction%.',
                    ),
                    validator: _validateDeduction,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const ValueKey('warranty-create-note'),
                    controller: _noteController,
                    enabled: !_busy,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú kiểm tra (không bắt buộc)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Backend có thể ưu tiên tiền cọc từ hợp đồng thuê đang hoạt động và giới hạn lại tỷ lệ khấu trừ.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  if (_submitError != null) ...[
                    const SizedBox(height: 10),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _submitError!,
                        key: const ValueKey('warranty-create-error'),
                        style: const TextStyle(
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
        ),
        actions: [
          TextButton(
            key: const ValueKey('warranty-create-cancel'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('warranty-create-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Đang tạo…' : 'Tạo phiếu'),
          ),
        ],
      ),
    );
  }
}
