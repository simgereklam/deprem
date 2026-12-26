import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../models/earthquake.dart';
import 'earthquake_service.dart';

/// EMSC SeismicPortal gerçek zamanlı WebSocket akışı (sıfır gecikmeli, API anahtarsız, yalnızca Türkiye).
class EmscWebSocketService {
  static const String _wsUrl = 'wss://www.seismicportal.eu/standing_order/websocket';

  final StreamController<Earthquake> _quakeController = StreamController<Earthquake>.broadcast();
  final StreamController<bool> _statusController = StreamController<bool>.broadcast();

  WebSocket? _socket;
  Timer? _reconnectTimer;
  bool _disposed = false;
  bool _connected = false;
  int _retryAttempt = 0;

  Stream<Earthquake> get earthquakes => _quakeController.stream;
  Stream<bool> get connectionStatus => _statusController.stream;
  bool get isConnected => _connected;

  void start() {
    if (_disposed) return;
    _connect();
  }

  Future<void> _connect() async {
    if (_disposed) return;
    _cleanupSocket();

    try {
      final ws = await WebSocket.connect(_wsUrl).timeout(const Duration(seconds: 8));
      if (_disposed) {
        await ws.close();
        return;
      }
      _socket = ws;
      _retryAttempt = 0;
      _setConnected(true);
      ws.pingInterval = const Duration(seconds: 25);

      ws.listen(
        _handleMessage,
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _handleMessage(dynamic raw) {
    if (raw is! String || raw.isEmpty) return;
    try {
      final decoded = json.decode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final data = decoded['data'];
      if (data is! Map<String, dynamic>) return;

      final parsed = Earthquake.tryFromEmscFeature(data);
      if (parsed == null) return;

      // Yalnızca Türkiye sınırları içindeki depremler
      if (!EarthquakeService.isInsideTurkey(
        parsed.latitude,
        parsed.longitude,
        parsed.title,
      )) {
        return;
      }

      if (!_quakeController.isClosed) {
        _quakeController.add(parsed);
      }
    } catch (_) {
      // Hatalı tekil mesajları sessizce atla
    }
  }

  void _scheduleReconnect() {
    _setConnected(false);
    _cleanupSocket();
    if (_disposed) return;
    _retryAttempt = (_retryAttempt + 1).clamp(1, 6);
    final delaySec = _retryAttempt * 5;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySec), _connect);
  }

  void _setConnected(bool value) {
    if (_connected == value) return;
    _connected = value;
    if (!_statusController.isClosed) {
      _statusController.add(value);
    }
  }

  void _cleanupSocket() {
    try {
      _socket?.close();
    } catch (_) {}
    _socket = null;
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _cleanupSocket();
    _quakeController.close();
    _statusController.close();
  }
}
