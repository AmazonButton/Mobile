import '../models/page_result.dart';
import '../models/order_timeline_entry.dart';
import 'stock_service.dart';
import 'products_api_service.dart';
import '../models/order_model.dart';
import 'api_client.dart';
import 'api_config.dart';

class DeliveryQuote {
  final bool eligible;
  final int distanceMeters;
  final int maxDistanceMeters;
  final num shippingFee;
  final String? reasonCode;
  final String message;

  const DeliveryQuote({
    required this.eligible,
    required this.distanceMeters,
    required this.maxDistanceMeters,
    required this.shippingFee,
    required this.message,
    this.reasonCode,
  });

  factory DeliveryQuote.fromResponse(Map<String, dynamic> response) {
    if (response['success'] == false) {
      throw const FormatException(
        'Thông tin giao hàng từ máy chủ không hợp lệ',
      );
    }
    final raw = response['data'];
    if (raw is! Map) {
      throw const FormatException('Không thể đọc thông tin giao hàng');
    }
    final data = Map<String, dynamic>.from(raw);
    final eligible = data['eligible'];
    final distance = data['distanceMeters'];
    final maximum = data['maxDistanceMeters'];
    final fee = data['shippingFee'];
    bool validDistance(Object? value) =>
        value is num &&
        value.isFinite &&
        value >= 0 &&
        value == value.truncateToDouble();
    if (eligible is! bool ||
        !validDistance(distance) ||
        !validDistance(maximum) ||
        fee is! num ||
        !fee.isFinite ||
        fee != 0 ||
        (eligible && (distance as num) > (maximum as num))) {
      throw const FormatException(
        'Thông tin giao hàng từ máy chủ không hợp lệ',
      );
    }
    final serverMessage = response['message']?.toString().trim() ?? '';
    return DeliveryQuote(
      eligible: eligible,
      distanceMeters: (distance as num).toInt(),
      maxDistanceMeters: (maximum as num).toInt(),
      shippingFee: fee,
      reasonCode: data['reasonCode']?.toString(),
      message: serverMessage.isNotEmpty
          ? serverMessage
          : eligible
          ? 'Địa chỉ nằm trong phạm vi giao hàng miễn phí'
          : 'Địa chỉ nằm ngoài phạm vi giao hàng',
    );
  }
}

class OrdersApiService {
  static final OrdersApiService _instance = OrdersApiService._internal();
  factory OrdersApiService() => _instance;
  OrdersApiService._internal();

  final ApiClient _client = ApiClient();
  final Set<String> _ordering = {};

  /// Lấy danh sách lịch sử đơn hàng của người dùng được ánh xạ thành strongly-typed OrderModel
  Future<List<OrderModel>> getOrders({String? status}) async {
    final orders = <String, OrderModel>{};
    var page = 1;
    while (true) {
      final batch = await getOrdersPage(page: page, status: status);
      for (final order in batch.items) {
        orders[order.id] = order;
      }
      if (!batch.hasNextPage) return orders.values.toList();
      page++;
    }
  }

  Future<PageResult<OrderModel>> getOrdersPage({
    int page = 1,
    int pageSize = 20,
    String? status,
    String? paymentStatus,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'pageSize': pageSize,
      'paymentStatus': ?paymentStatus,
      if (fromDate != null) 'fromDate': fromDate.toUtc().toIso8601String(),
      if (toDate != null) 'toDate': toDate.toUtc().toIso8601String(),
    };
    if (status != null && status.isNotEmpty) query['status'] = status;

    final response = await _client.get(ApiConfig.orders, queryParams: query);
    final batch = PageResult<Map<String, dynamic>>.fromResponse(
      response,
      (row) => row,
      requestedPage: page,
      pageSize: pageSize,
    );
    final data = batch.items;
    {
      // Older order responses omit images; resolve via 3-min cached product map
      // only if any order line is missing an image.
      final needsCatalog = data.any((raw) {
        final items = raw['items'] is List ? raw['items'] : raw['orderItems'];
        if (items is! List) return false;
        return items.any((line) {
          if (line is! Map) return false;
          final nested = line['product'];
          final hasImg =
              (line['imageUrl'] ?? line['thumbnailUrl']) != null ||
              (nested is Map &&
                  (nested['imageUrl'] ?? nested['thumbnailUrl']) != null);
          return !hasImg;
        });
      });
      var catalog = <String, Map>{};
      if (needsCatalog) {
        try {
          catalog = await ProductsApiService().getProductMapCached().timeout(
            const Duration(seconds: 2),
            onTimeout: () => {},
          );
        } catch (_) {
          // Product lookup must not prevent customers from viewing their orders.
        }
      }
      final orders = data.map((raw) {
        final item = Map<String, dynamic>.from(raw);
        final key = item['items'] is List ? 'items' : 'orderItems';
        final items = item[key];
        if (items is List) {
          item[key] = items.map((line) {
            if (line is! Map) return line;
            final copy = Map<String, dynamic>.from(line);
            final nested = copy['product'];
            final id =
                copy['productId'] ??
                (nested is Map ? nested['productId'] ?? nested['id'] : null);
            final product = id == null ? null : catalog[id.toString()];
            if (product != null) {
              copy['product'] = {
                ...product,
                if (nested is Map) ...nested,
                'imageUrl': product['imageUrl'] ?? product['thumbnailUrl'],
                'images': product['images'],
              };
            }
            return copy;
          }).toList();
        }
        return OrderModel.fromJson(item);
      }).toList();
      return PageResult(
        items: orders,
        page: batch.page,
        pageSize: batch.pageSize,
        totalItems: batch.totalItems,
        hasNextPage: batch.hasNextPage,
      );
    }
  }

  Future<List<OrderTimelineEntry>> getTimeline(String id) async {
    final response = await _client.get(
      '/orders/${Uri.encodeComponent(id)}/timeline',
    );
    final rows = response['data']?['timeline'];
    if (rows is! List) {
      throw const FormatException('Không thể tải lịch sử đơn hàng');
    }
    final entries = rows
        .map<OrderTimelineEntry>(
          (row) => OrderTimelineEntry.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
    entries.sort(
      (a, b) => (a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0)),
    );
    return entries;
  }

  /// Lấy thông tin chi tiết một đơn hàng theo ID
  Future<Map<String, dynamic>> getOrderById(String id) async {
    final response = await _client.get(ApiConfig.orderDetail(id));
    return response['data'] ?? response;
  }

  Future<DeliveryQuote> getDeliveryQuote({
    required String deviceId,
    required String addressId,
  }) async {
    final device = deviceId.trim();
    final address = _requiredAddressId(addressId);
    try {
      final response = await _client.post(
        ApiConfig.ordersDeliveryQuote,
        body: {'deviceId': device, 'addressId': address},
      );
      return DeliveryQuote.fromResponse(Map<String, dynamic>.from(response));
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(
        message: error is FormatException
            ? error.message.toString()
            : 'Thông tin giao hàng từ máy chủ không hợp lệ',
        statusCode: 502,
        errorCode: 'INVALID_DELIVERY_QUOTE_RESPONSE',
      );
    }
  }

  String _requiredAddressId(String addressId) {
    final id = addressId.trim();
    if (id.isEmpty) {
      throw ApiException(
        message:
            'Vui lòng chọn hoặc thêm địa chỉ giao hàng trước khi đặt hàng.',
        statusCode: 400,
        errorCode: 'DELIVERY_ADDRESS_REQUIRED',
      );
    }
    return id;
  }

  /// Đặt hàng siêu tốc 1 chạm bằng deviceId và địa chỉ đã lưu.
  Future<Map<String, dynamic>> quickReorder({
    required String deviceId,
    required String addressId,
  }) async {
    final id = deviceId.trim();
    final address = _requiredAddressId(addressId);
    if (!_ordering.add(id)) {
      throw ApiException(message: 'Đang xử lý đặt hàng', statusCode: 409);
    }
    try {
      await StockService.instance.verify(id);
      final response = await _client.post(
        ApiConfig.ordersQuickReorder,
        body: {'deviceId': id, 'addressId': address},
      );
      await StockService.instance.refreshDevice(id);
      return response;
    } catch (error) {
      try {
        await StockService.instance.refreshDevice(id);
      } catch (_) {
        // Refreshing cached stock must not replace the authoritative order error.
      }
      if (error is ApiException &&
          error.errorCode != 'MOBILE_STOCK_UNAVAILABLE' &&
          (error.message.contains('P0007') ||
              error.message.toLowerCase().contains('không đủ tồn kho'))) {
        throw ApiException(
          message:
              'Sản phẩm vừa hết hoặc không đủ số lượng. Vui lòng kiểm tra lại tồn kho.',
          statusCode: error.statusCode,
          errorCode: 'MOBILE_STOCK_UNAVAILABLE',
        );
      }
      rethrow;
    } finally {
      _ordering.remove(id);
    }
  }

  /// Hủy đơn hàng với lý do cụ thể
  Future<Map<String, dynamic>> cancelOrder(String id, {String? reason}) async {
    final response = await _client.post(
      ApiConfig.orderCancel(id),
      body: {if (reason != null && reason.isNotEmpty) 'reason': reason},
    );
    return response;
  }

  /// Cập nhật trạng thái đơn hàng (Store Owner / Staff: CONFIRMED, PREPARING, READY_FOR_DELIVERY, SHIPPING, DELIVERED, COMPLETED)
  Future<Map<String, dynamic>> updateOrderStatus(
    String id, {
    required String status,
    String? note,
  }) async {
    final response = await _client.patch(
      ApiConfig.orderStatus(id),
      body: {
        'status': status,
        if (note != null && note.isNotEmpty) 'note': note,
      },
    );
    return response['data'] is Map<String, dynamic>
        ? response['data'] as Map<String, dynamic>
        : response;
  }

  /// Giả lập sự kiện nút bấm vật lý tạo đơn hàng
  Future<Map<String, dynamic>> simulateButtonPress({
    required String deviceId,
    String eventType = 'SINGLE_PRESS',
  }) async {
    final response = await _client.post(
      ApiConfig.ordersSimulatePress,
      body: {'deviceId': deviceId, 'eventType': eventType},
    );
    return response;
  }
}
