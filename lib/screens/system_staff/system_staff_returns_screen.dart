import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../services/api_client.dart';
import '../../services/system_staff_api_service.dart';
import '../../widgets/sample_a.dart';

/// Màn hình Thu hồi nút thuê cho SYSTEM_STAFF:
/// - GET /rentals/returns (lọc PENDING_RECEIPT / RECEIVED / ALL)
/// - POST /rentals/returns/:returnId/confirm-receipt kèm biên bản kiểm tra ngoại quan
class SystemStaffReturnsScreen extends StatefulWidget {
  const SystemStaffReturnsScreen({super.key, this.api});

  final SystemStaffReturnsApi? api;

  @override
  State<SystemStaffReturnsScreen> createState() =>
      _SystemStaffReturnsScreenState();
}

class _SystemStaffReturnsScreenState extends State<SystemStaffReturnsScreen> {
  static const _pageSize = 30;
  static const _searchDebounce = Duration(milliseconds: 350);

  late final SystemStaffReturnsApi _api;
  Timer? _searchTimer;

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _status = 'PENDING_RECEIPT';
  String _search = '';
  String _pendingSearch = '';
  int _page = 1;
  int _totalPages = 1;
  int _totalItems = 0;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? SystemStaffApiService();
    _load();
  }

  @override
  void dispose() {
    _loadGeneration++;
    _searchTimer?.cancel();
    super.dispose();
  }

  int _paginationInt(dynamic value, int fallback) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  bool _isCurrentLoad(int generation) =>
      mounted && generation == _loadGeneration;

  Future<void> _load({int? page, bool resetPage = false}) async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    final requestedPage = resetPage ? 1 : (page ?? _page);
    final requestedStatus = _status;
    final requestedSearch = _search.trim();
    setState(() {
      _loading = true;
      if (resetPage) _page = 1;
    });
    try {
      final res = await _api.listReturnRequests(
        status: requestedStatus,
        search: requestedSearch.isEmpty ? null : requestedSearch,
        page: requestedPage,
        pageSize: _pageSize,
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
      setState(() {
        _items = res.items;
        _page = responsePage;
        _totalPages = responseTotalPages < 1 ? 1 : responseTotalPages;
        _totalItems = responseTotalItems;
        _loading = false;
      });
    } catch (e) {
      if (_isCurrentLoad(generation)) {
        setState(() => _loading = false);
        _snack(
          e is ApiException ? e.message : 'Không tải được phiếu thu hồi.',
          error: true,
        );
      }
    }
  }

  void _onSearchChanged(String value) {
    _pendingSearch = value;
    _loadGeneration++;
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDebounce, () {
      if (!mounted) return;
      _search = _pendingSearch.trim();
      _load(resetPage: true);
    });
  }

  void _onStatusChanged(String? value) {
    if (value == null || value == _status) return;
    _searchTimer?.cancel();
    _search = _pendingSearch.trim();
    setState(() => _status = value);
    _load(resetPage: true);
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

  Future<void> _confirmReceipt(Map<String, dynamic> row) async {
    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReturnReceiptDialog(row: row, api: _api),
    );
    if (res == null || !mounted) return;
    _snack(res['message']?.toString() ?? 'Đã xác nhận tiếp nhận nút trả kho!');
    _load();
  }

  Future<void> _openReadOnlyResult(Map<String, dynamic> row) async {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          _ReturnReceiptDialog(row: row, api: _api, initialResult: row),
    );
  }

  Widget _buildSearchField() => TextField(
    key: const ValueKey('returns-search'),
    onChanged: _onSearchChanged,
    decoration: InputDecoration(
      hintText: 'Tìm mã trả, mã nút...',
      prefixIcon: const Icon(LucideIcons.search, size: 16),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Widget _buildStatusFilter() => DropdownButtonFormField<String>(
    key: const ValueKey('returns-status-filter'),
    initialValue: _status,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Trạng thái', isDense: true),
    items: const [
      DropdownMenuItem(value: 'PENDING_RECEIPT', child: Text('Chờ nhận')),
      DropdownMenuItem(value: 'RECEIVED', child: Text('Đã nhận')),
      DropdownMenuItem(value: 'ALL', child: Text('Tất cả')),
    ],
    onChanged: _onStatusChanged,
  );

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
                          Text('Thu hồi nút thuê', style: SampleA.title),
                          SizedBox(height: 2),
                          Text(
                            'Kiểm tra nút khách trả về kho & xác nhận tiếp nhận',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _load,
                      icon: const Icon(LucideIcons.refreshCw, size: 19),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 480) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSearchField(),
                          const SizedBox(height: 8),
                          _buildStatusFilter(),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: _buildSearchField()),
                        const SizedBox(width: 8),
                        SizedBox(width: 160, child: _buildStatusFilter()),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const LinearProgressIndicator(
                    key: ValueKey('returns-loading'),
                  ),
                if (_loading) const SizedBox(height: 12),
                if (!_loading && _items.isEmpty)
                  const ACard(
                    child: Text(
                      'Không có yêu cầu thu hồi nút nào.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else if (_items.isNotEmpty)
                  ..._items.map((r) {
                    final st = (r['status'] ?? 'PENDING_RECEIPT').toString();
                    final isPending =
                        st == 'PENDING_RECEIPT' ||
                        st == 'PENDING' ||
                        st == 'IN_TRANSIT';
                    final refund = r['depositRefund'];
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
                                  '${r['deviceId'] ?? '#${r['buttonId']}'} · ${r['returnCode'] ?? ''}',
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
                                  color: isPending
                                      ? const Color(0xFFFFFBEB)
                                      : const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isPending ? 'Chờ nhận kho' : 'Đã nhận kho',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: isPending
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF047857),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Khách: ${r['customerName'] ?? '—'} • HĐ: ${r['rentalCode'] ?? '#${r['rentalId']}'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF475569),
                            ),
                          ),
                          if (refund is Map) ...[
                            const SizedBox(height: 3),
                            Text(
                              'Hoàn cọc: ${refund['refundAmount']}₫ (${refund['status']})',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0E6BA8),
                              ),
                            ),
                          ],
                          if ((r['inspectionNote'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              r['inspectionNote'].toString(),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                          if (isPending) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => _confirmReceipt(r),
                                icon: const Icon(
                                  LucideIcons.checkCircle2,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Kiểm tra & Xác nhận nhận nút',
                                ),
                              ),
                            ),
                          ] else ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: ValueKey(
                                  'return-view-result-${r['returnId'] ?? r['id']}',
                                ),
                                onPressed: () => _openReadOnlyResult(r),
                                icon: const Icon(
                                  LucideIcons.fileText,
                                  size: 15,
                                ),
                                label: const Text('Xem kết quả tiếp nhận'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Semantics(
                      label: 'Trang trước',
                      button: true,
                      enabled: !_loading && _page > 1,
                      child: IconButton(
                        key: const ValueKey('returns-previous-page'),
                        tooltip: 'Trang trước',
                        onPressed: _loading || _page <= 1
                            ? null
                            : () => _load(page: _page - 1),
                        icon: const Icon(LucideIcons.chevronLeft),
                      ),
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
                    Semantics(
                      label: 'Trang sau',
                      button: true,
                      enabled: !_loading && _page < _totalPages,
                      child: IconButton(
                        key: const ValueKey('returns-next-page'),
                        tooltip: 'Trang sau',
                        onPressed: _loading || _page >= _totalPages
                            ? null
                            : () => _load(page: _page + 1),
                        icon: const Icon(LucideIcons.chevronRight),
                      ),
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

class _ReturnReceiptDialog extends StatefulWidget {
  const _ReturnReceiptDialog({
    required this.row,
    required this.api,
    this.initialResult,
  });

  final Map<String, dynamic> row;
  final SystemStaffReturnsApi api;
  final Map<String, dynamic>? initialResult;

  @override
  State<_ReturnReceiptDialog> createState() => _ReturnReceiptDialogState();
}

class _ReturnReceiptDialogState extends State<_ReturnReceiptDialog> {
  static const _inspectionPresets = <String>[
    'Ngoại quan bình thường, đã nhận lại thiết bị về kho.',
    'Trầy xước nhẹ vỏ ngoài, nút vẫn hoạt động bình thường.',
    'Hư hỏng nhẹ hoặc thiếu phụ kiện, cần kiểm tra thêm.',
  ];

  late final TextEditingController _noteCtrl;
  bool _submitting = false;
  String? _error;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    _result = widget.initialResult;
    _noteCtrl = TextEditingController(text: _inspectionPresets.first);
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _asMapOrNull(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  Future<void> _submit() async {
    if (_submitting || _result != null) return;
    final returnId = (widget.row['returnId'] ?? widget.row['id']).toString();
    final note = _noteCtrl.text.trim();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await widget.api.confirmReturnReceipt(
        returnId,
        inspectionNote: note,
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _result = res;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e is ApiException ? e.message : 'Xác nhận thất bại.';
      });
    }
  }

  Widget _buildResultContent(Map<String, dynamic> result) {
    final row = widget.row;
    final returnReq = _asMapOrNull(result['returnRequest']);
    final button =
        _asMapOrNull(result['button']) ?? _asMapOrNull(row['button']);
    final movement =
        _asMapOrNull(result['movement']) ?? _asMapOrNull(row['movement']);
    final rental =
        _asMapOrNull(result['rental']) ?? _asMapOrNull(row['rental']);
    final refund =
        _asMapOrNull(result['depositRefund']) ??
        _asMapOrNull(row['depositRefund']);

    final receiptStatus =
        (returnReq?['status'] ?? result['status'] ?? row['status'])?.toString();
    final inventoryState =
        (button?['status'] ??
                button?['inventoryStatus'] ??
                result['deviceStatus'] ??
                result['inventoryStatus'])
            ?.toString();
    final movementLabel = [
      movement?['movementType']?.toString(),
      movement?['toLocation']?.toString(),
    ].where((e) => e != null && e.isNotEmpty).join(' → ');
    final rentalLabel = [
      rental?['rentalCode']?.toString(),
      rental?['status']?.toString(),
    ].where((e) => e != null && e.isNotEmpty).join(' • ');
    final noteText =
        (returnReq?['inspectionNote'] ??
                result['inspectionNote'] ??
                row['inspectionNote'])
            ?.toString();

    final refundCode = (refund?['refundCode'] ?? refund?['code'])?.toString();
    final refundAmount = refund?['refundAmount'] ?? refund?['amount'];
    final refundStatus = refund?['status']?.toString();

    return SingleChildScrollView(
      key: const ValueKey('return-result-view'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: 'Kết quả tiếp nhận thiết bị',
            child: Container(
              key: const ValueKey('return-result-hardware'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '1. Tiếp nhận thiết bị (Kỹ thuật)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF166534),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Trạng thái phiếu: ${receiptStatus ?? 'Chưa có thông tin'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    'Trạng thái thiết bị: ${inventoryState ?? 'Chưa có thông tin'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  if (movementLabel.isNotEmpty)
                    Text(
                      'Điều chuyển kho: $movementLabel',
                      style: const TextStyle(fontSize: 12),
                    ),
                  if (rentalLabel.isNotEmpty)
                    Text(
                      'Hợp đồng thuê: $rentalLabel',
                      style: const TextStyle(fontSize: 12),
                    ),
                  if (noteText != null && noteText.isNotEmpty)
                    Text(
                      'Ghi chú: $noteText',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF475569),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            container: true,
            label: 'Kết quả hoàn cọc tài chính',
            child: Container(
              key: const ValueKey('return-result-financial'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '2. Hoàn cọc (Tài chính - độc lập)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (refund == null)
                    const Text(
                      'Chưa có thông tin hoàn cọc từ hệ thống.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                    )
                  else ...[
                    Text(
                      'Mã hoàn cọc: ${refundCode ?? 'Chưa có'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      'Số tiền hoàn: ${refundAmount != null ? '$refundAmount₫' : 'Chưa có'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      'Trạng thái hoàn cọc: ${refundStatus ?? 'Chưa có'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final result = _result;
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: Text(
          result != null
              ? 'Kết quả thu hồi ${row['deviceId'] ?? row['returnCode']}'
              : 'Xác nhận nhận nút ${row['deviceId'] ?? row['returnCode']}',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
        content: result != null
            ? _buildResultContent(result)
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Phiếu: ${row['returnCode']} • HĐ: ${row['rentalCode'] ?? '#${row['rentalId']}'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < _inspectionPresets.length; i++)
                          ActionChip(
                            key: ValueKey('return-preset-$i'),
                            label: Text(
                              _inspectionPresets[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onPressed: _submitting
                                ? null
                                : () {
                                    _noteCtrl.text = _inspectionPresets[i];
                                    _noteCtrl.selection =
                                        TextSelection.collapsed(
                                          offset: _noteCtrl.text.length,
                                        );
                                  },
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const ValueKey('return-note-field'),
                      controller: _noteCtrl,
                      enabled: !_submitting,
                      maxLines: 3,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú kiểm tra nút',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Lưu ý: Xác nhận nhận nút chỉ cập nhật thiết bị về kho; yêu cầu hoàn cọc vẫn chuyển PENDING_APPROVAL để Admin phê duyệt tài chính.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFB45309),
                      ),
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
        actions: result != null
            ? [
                FilledButton(
                  key: const ValueKey('return-result-close'),
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(widget.initialResult == null ? result : null),
                  child: const Text('Đóng'),
                ),
              ]
            : [
                TextButton(
                  key: const ValueKey('return-confirm-cancel'),
                  onPressed: _submitting ? null : () => Navigator.pop(context),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const ValueKey('return-confirm-submit'),
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              key: ValueKey('return-confirm-busy'),
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('Đang xác nhận...'),
                          ],
                        )
                      : const Text('Xác nhận'),
                ),
              ],
      ),
    );
  }
}
