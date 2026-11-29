import 'package:socket_io_client/socket_io_client.dart' as io;

import 'api_client.dart';
import 'api_config.dart';

enum WarrantyEventKind { created, updated }

class WarrantyEventHint {
  const WarrantyEventHint({
    required this.kind,
    required this.ticketId,
    this.updatedAt,
  });

  final WarrantyEventKind kind;
  final String ticketId;
  final DateTime? updatedAt;
}

abstract interface class WarrantyEventSubscription {
  void cancel();
}

abstract interface class SystemStaffWarrantyEventSource {
  WarrantyEventSubscription subscribe(
    void Function(WarrantyEventHint hint) onHint,
  );
}

typedef WarrantySocketAuthProvider = Map<String, dynamic> Function();
typedef WarrantySocketFactory =
    WarrantySocketConnection Function(
      String origin,
      WarrantySocketAuthProvider authProvider,
    );

abstract interface class WarrantySocketConnection {
  void on(String event, void Function(dynamic payload) handler);
  void connect();
  void dispose();
}

class SocketIoSystemStaffWarrantyEventSource
    implements SystemStaffWarrantyEventSource {
  SocketIoSystemStaffWarrantyEventSource({
    ApiClient? apiClient,
    WarrantySocketFactory? socketFactory,
  }) : _apiClient = apiClient ?? ApiClient(),
       _socketFactory = socketFactory ?? _createSocket;

  final ApiClient _apiClient;
  final WarrantySocketFactory _socketFactory;

  static WarrantySocketConnection _createSocket(
    String origin,
    WarrantySocketAuthProvider authProvider,
  ) => _IoWarrantySocketConnection(
    io.io(
      origin,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableForceNew()
          .disableAutoConnect()
          .setAuthFn((done) => done(authProvider()))
          .build(),
    ),
  );

  @override
  WarrantyEventSubscription subscribe(
    void Function(WarrantyEventHint hint) onHint,
  ) {
    final token = _apiClient.accessToken?.trim();
    if (token == null || token.isEmpty) {
      throw StateError('A bearer token is required for warranty realtime.');
    }

    final baseUri = Uri.parse(ApiConfig.baseUrl);
    final origin = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
    ).toString();
    final socket = _socketFactory(
      origin,
      () => {'token': _apiClient.accessToken?.trim() ?? ''},
    );

    void listen(String event, WarrantyEventKind kind) {
      socket.on(event, (payload) {
        final hint = _normalize(payload, kind);
        if (hint != null) onHint(hint);
      });
    }

    listen('WARRANTY_TICKET_CREATED', WarrantyEventKind.created);
    listen('WARRANTY_TICKET_UPDATED', WarrantyEventKind.updated);
    socket.connect();
    return _SocketIoWarrantyEventSubscription(socket);
  }

  WarrantyEventHint? _normalize(dynamic payload, WarrantyEventKind kind) {
    if (payload is! Map) return null;
    final envelope = Map<String, dynamic>.from(payload);
    final rawData = envelope['data'] ?? envelope['ticket'] ?? envelope;
    if (rawData is! Map) return null;
    final data = Map<String, dynamic>.from(rawData);
    final ticketId = (data['ticketId'] ?? data['id'])?.toString().trim();
    if (ticketId == null || ticketId.isEmpty) return null;
    final rawUpdatedAt = data['updatedAt']?.toString();
    return WarrantyEventHint(
      kind: kind,
      ticketId: ticketId,
      updatedAt: rawUpdatedAt == null ? null : DateTime.tryParse(rawUpdatedAt),
    );
  }
}

class _SocketIoWarrantyEventSubscription implements WarrantyEventSubscription {
  _SocketIoWarrantyEventSubscription(this._socket);

  final WarrantySocketConnection _socket;
  bool _cancelled = false;

  @override
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _socket.dispose();
  }
}

class _IoWarrantySocketConnection implements WarrantySocketConnection {
  _IoWarrantySocketConnection(this._socket);

  final io.Socket _socket;

  @override
  void on(String event, void Function(dynamic payload) handler) {
    _socket.on(event, handler);
  }

  @override
  void connect() => _socket.connect();

  @override
  void dispose() => _socket.dispose();
}
