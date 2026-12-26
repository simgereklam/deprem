import 'dart:convert';
import 'package:http/http.dart' as http;

/// Aile / Tanıdık Ağı üzerinden gelen canlı acil veya "Güvendeyim" bildirimi.
class FamilyMeshAlert {
  final String id;
  final String sender;
  final String status; // 'SOS_GOCUK', 'YARDIM', 'GUVENDEYIM', 'ERKEN_UYARI'
  final String message;
  final double? latitude;
  final double? longitude;
  final int battery;
  final DateTime timestampUtc;

  const FamilyMeshAlert({
    required this.id,
    required this.sender,
    required this.status,
    required this.message,
    this.latitude,
    this.longitude,
    this.battery = -1,
    required this.timestampUtc,
  });

  bool get isEmergency =>
      status == 'SOS_GOCUK' || status == 'YARDIM' || status == 'ERKEN_UYARI';

  String get statusLabelTr {
    switch (status) {
      case 'SOS_GOCUK':
        return '🆘 GÖÇÜK SOS';
      case 'YARDIM':
        return '🚨 ACİL YARDIM';
      case 'ERKEN_UYARI':
        return '⚡ ERKEN UYARI';
      case 'GUVENDEYIM':
      default:
        return '✅ GÜVENDE';
    }
  }

  String get formattedTimeTr {
    final tr = timestampUtc.toUtc().add(const Duration(hours: 3));
    return '${tr.hour.toString().padLeft(2, '0')}:${tr.minute.toString().padLeft(2, '0')}';
  }
}

/// %100 ücretsiz, hesapsız ve sunucusuz Canlı Aile & Tanıdık Acil Bildirim Ağı (ntfy.sh).
/// Aynı Aile Kodu'nu giren tüm tanıdıklar deprem / Göçük SOS / Güvendeyim sinyallerini anında alır.
class FamilyMeshService {
  http.Client? _client;

  FamilyMeshService({http.Client? client}) : _client = client;

  http.Client get _http => _client ??= http.Client();

  /// Kullanıcı aile kodunu (örn. "YILMAZ-2026") güvenli ntfy kanal adına dönüştürür.
  static String buildTopicName(String roomCode) {
    final map = <String, String>{
      'Ç': 'c',
      'ç': 'c',
      'Ğ': 'g',
      'ğ': 'g',
      'İ': 'i',
      'I': 'i',
      'ı': 'i',
      'Ö': 'o',
      'ö': 'o',
      'Ş': 's',
      'ş': 's',
      'Ü': 'u',
      'ü': 'u',
    };
    final buf = StringBuffer();
    for (final rune in roomCode.trim().runes) {
      final ch = String.fromCharCode(rune);
      buf.write(map[ch] ?? ch.toLowerCase());
    }
    final slug = buf.toString().replaceAll(RegExp(r'[^a-z0-9]+'), '');
    if (slug.length < 3) return '';
    return 'anadolu-deprem-v10-$slug';
  }

  /// Aile odasına anlık durum veya acil SOS bildirimi yayınlar.
  Future<bool> publishStatus({
    required String roomCode,
    required String senderName,
    required String status,
    required String message,
    double? latitude,
    double? longitude,
    int battery = -1,
  }) async {
    final topic = buildTopicName(roomCode);
    if (topic.isEmpty) return false;
    try {
      final payload = json.encode({
        'sender': senderName.trim().isEmpty ? 'Aile Üyesi' : senderName.trim(),
        'status': status,
        'message': message,
        'lat': latitude,
        'lon': longitude,
        'battery': battery,
        'tsMs': DateTime.now().toUtc().millisecondsSinceEpoch,
      });
      final isUrgent =
          status == 'SOS_GOCUK' || status == 'YARDIM' || status == 'ERKEN_UYARI';
      final resp = await _http
          .post(
            Uri.parse('https://ntfy.sh/$topic'),
            headers: {
              'Title': isUrgent
                  ? 'ACIL SOS - Anadolu Deprem Radari'
                  : 'Guvendeyim - Anadolu Deprem Radari',
              'Priority': isUrgent ? 'urgent' : 'default',
              'Content-Type': 'text/plain; charset=utf-8',
              'User-Agent': 'AnadoluDepremRadari/10.0',
            },
            body: utf8.encode(payload),
          )
          .timeout(const Duration(seconds: 7));
      return resp.statusCode >= 200 && resp.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Aile odasındaki son 24 saatlik canlı durum ve SOS bildirimlerini çeker.
  Future<List<FamilyMeshAlert>> fetchRecentAlerts(String roomCode) async {
    final topic = buildTopicName(roomCode);
    if (topic.isEmpty) return const [];
    try {
      final resp = await _http
          .get(
            Uri.parse('https://ntfy.sh/$topic/json?poll=1&since=24h'),
            headers: const {'User-Agent': 'AnadoluDepremRadari/10.0'},
          )
          .timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return const [];

      final text = utf8.decode(resp.bodyBytes, allowMalformed: true);
      final out = <FamilyMeshAlert>[];
      for (final rawLine in text.split('\n')) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;
        try {
          final outer = json.decode(line);
          if (outer is! Map) continue;
          if (outer['event'] != 'message') continue;
          final msgId = (outer['id'] ?? '').toString();
          final bodyStr = (outer['message'] ?? '').toString();
          final timeSec = (outer['time'] as num?)?.toInt();
          final fallbackTs = timeSec != null
              ? DateTime.fromMillisecondsSinceEpoch(timeSec * 1000, isUtc: true)
              : DateTime.now().toUtc();

          String sender = 'Aile Üyesi';
          String status = 'GUVENDEYIM';
          String msg = bodyStr;
          double? lat;
          double? lon;
          int battery = -1;
          DateTime ts = fallbackTs;

          try {
            final inner = json.decode(bodyStr);
            if (inner is Map) {
              sender = (inner['sender'] ?? sender).toString();
              status = (inner['status'] ?? status).toString();
              msg = (inner['message'] ?? msg).toString();
              lat = (inner['lat'] as num?)?.toDouble();
              lon = (inner['lon'] as num?)?.toDouble();
              battery = (inner['battery'] as num?)?.toInt() ?? -1;
              final ms = (inner['tsMs'] as num?)?.toInt();
              if (ms != null) {
                ts = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
              }
            }
          } catch (_) {}

          out.add(
            FamilyMeshAlert(
              id: msgId.isNotEmpty ? msgId : '${ts.millisecondsSinceEpoch}_$sender',
              sender: sender,
              status: status,
              message: msg,
              latitude: lat,
              longitude: lon,
              battery: battery,
              timestampUtc: ts,
            ),
          );
        } catch (_) {}
      }
      out.sort((a, b) => b.timestampUtc.compareTo(a.timestampUtc));
      return out.take(15).toList();
    } catch (_) {
      return const [];
    }
  }

  void dispose() {
    _client?.close();
  }
}
