import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Yakındaki toplanma alanı (park/açık alan) veya hastane kaydı.
class ShelterPoint {
  final String name;
  final String type; // 'park' | 'hospital'
  final String address;
  final double latitude;
  final double longitude;
  final double distanceMeters;

  const ShelterPoint({
    required this.name,
    required this.type,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
  });

  bool get isHospital => type == 'hospital';

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type,
        'address': address,
        'lat': latitude,
        'lon': longitude,
        'distM': distanceMeters.round(),
      };

  static ShelterPoint? tryFromJson(dynamic raw, {double? refLat, double? refLon}) {
    if (raw is! Map) return null;
    final name = (raw['name'] ?? '').toString().trim();
    final lat = double.tryParse(raw['lat']?.toString() ?? '');
    final lon = double.tryParse(raw['lon']?.toString() ?? '');
    if (name.isEmpty || lat == null || lon == null) return null;
    final type = (raw['type'] ?? 'park').toString();
    final address = (raw['address'] ?? '').toString();
    final dist = (refLat != null && refLon != null)
        ? ShelterService.distanceMetersBetween(refLat, refLon, lat, lon)
        : (double.tryParse(raw['distM']?.toString() ?? '') ?? 0.0);
    return ShelterPoint(
      name: name,
      type: type,
      address: address,
      latitude: lat,
      longitude: lon,
      distanceMeters: dist,
    );
  }
}

/// Çevredeki toplanma alanlarını ve hastaneleri API anahtarsız bulur ve çevrimdışı önbellekler.
class ShelterService {
  static const _cacheKey = 'cached_nearby_shelters_v1';
  http.Client? _client;
  final bool _ownsClient;

  ShelterService({http.Client? client})
      : _client = client,
        _ownsClient = client == null;

  http.Client get _http => _client ??= http.Client();

  Future<List<ShelterPoint>> loadCached(double lat, double lon) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = json.decode(raw);
      if (decoded is! List) return const [];
      final list = <ShelterPoint>[];
      for (final item in decoded) {
        final p = ShelterPoint.tryFromJson(item, refLat: lat, refLon: lon);
        if (p != null) list.add(p);
      }
      list.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
      return list;
    } catch (_) {
      return const [];
    }
  }

  /// Konum çevresindeki park/toplanma alanlarını ve hastaneleri getirip çevrimdışı önbellekler.
  Future<List<ShelterPoint>> fetchNearby(double lat, double lon) async {
    const deltaLat = 0.045; // ~5 km
    const deltaLon = 0.055;
    final left = (lon - deltaLon).toStringAsFixed(5);
    final right = (lon + deltaLon).toStringAsFixed(5);
    final top = (lat + deltaLat).toStringAsFixed(5);
    final bottom = (lat - deltaLat).toStringAsFixed(5);
    final viewbox = '$left,$top,$right,$bottom';

    final results = await Future.wait<List<ShelterPoint>>([
      _queryNominatim('park', 'park', viewbox, lat, lon).catchError((_) => <ShelterPoint>[]),
      _queryNominatim('hastane', 'hospital', viewbox, lat, lon).catchError((_) => <ShelterPoint>[]),
    ]);

    final combined = <ShelterPoint>[...results[0], ...results[1]];
    if (combined.isEmpty) {
      return loadCached(lat, lon);
    }

    // Aynı isimli tekrarları temizle ve mesafeye göre sırala
    final unique = <String, ShelterPoint>{};
    for (final s in combined) {
      unique.putIfAbsent('${s.type}_${s.name.toLowerCase()}', () => s);
    }
    final sorted = unique.values.toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    final trimmed = sorted.take(14).toList();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        json.encode(trimmed.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}

    return trimmed;
  }

  Future<List<ShelterPoint>> _queryNominatim(
    String query,
    String type,
    String viewbox,
    double refLat,
    double refLon,
  ) async {
    final uri = Uri.parse(
      'https://nominatim.openstreetmap.org/search?format=json&countrycodes=tr&accept-language=tr&limit=8&bounded=1&viewbox=$viewbox&q=${Uri.encodeQueryComponent(query)}',
    );
    final response = await _http.get(
      uri,
      headers: const {
        'Accept': 'application/json',
        'User-Agent': 'AnadoluDepremRadari/4.0',
      },
    ).timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return const [];
    final decoded = json.decode(utf8.decode(response.bodyBytes, allowMalformed: true));
    if (decoded is! List) return const [];

    final out = <ShelterPoint>[];
    for (final row in decoded) {
      if (row is! Map) continue;
      final lat = double.tryParse(row['lat']?.toString() ?? '');
      final lon = double.tryParse(row['lon']?.toString() ?? '');
      if (lat == null || lon == null) continue;
      final displayName = (row['display_name'] ?? '').toString();
      final parts = displayName.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      final rawName = (row['name'] ?? '').toString().trim();
      final name = rawName.isNotEmpty
          ? rawName
          : (parts.isNotEmpty ? parts.first : (type == 'hospital' ? 'Hastane' : 'Toplanma Parkı'));
      final addr = parts.length > 1 ? parts.skip(1).take(3).join(', ') : 'Türkiye';
      final distM = distanceMetersBetween(refLat, refLon, lat, lon);
      out.add(
        ShelterPoint(
          name: name,
          type: type,
          address: addr,
          latitude: lat,
          longitude: lon,
          distanceMeters: distM,
        ),
      );
    }
    return out;
  }

  static double distanceMetersBetween(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  void dispose() {
    if (_ownsClient) {
      _client?.close();
    }
  }
}
