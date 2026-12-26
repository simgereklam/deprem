import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/earthquake.dart';

/// Her bir sismik veri kaynağının anlık hız (ms) ve sağlık durumu.
class SourceLatency {
  final String name;
  final int latencyMs;
  final bool ok;
  final int count;

  const SourceLatency({
    required this.name,
    required this.latencyMs,
    required this.ok,
    required this.count,
  });
}

/// Deprem veri akışı sonucu (5'li Süper Çekirdek + Canlı Kaynak Sağlık Telemetrisi).
class EarthquakeFetchResult {
  final List<Earthquake> earthquakes;
  final EarthquakeProvider activeProvider;
  final bool usedFallback;
  final DateTime fetchedAtUtc;
  final List<String> activeSources;
  final List<SourceLatency> sourceTelemetry;

  const EarthquakeFetchResult({
    required this.earthquakes,
    required this.activeProvider,
    required this.usedFallback,
    required this.fetchedAtUtc,
    this.activeSources = const [],
    this.sourceTelemetry = const [],
  });
}

/// AFAD Resmi (Doğrudan), Kandilli, AFAD Yedek, EMSC ve USGS canlı deprem servislerinden paralel UTF-8 güvenli veri çeker.
class EarthquakeService {
  static const String _orhanBaseUrl = 'https://api.orhanaydogdu.com.tr/deprem';
  static const String _afadDirectBaseUrl =
      'https://servisnet.afad.gov.tr/apigateway/deprem/apiv2/event/filter';
  static const String _emscUrl =
      'https://www.seismicportal.eu/fdsnws/event/1/query?limit=40&format=json&minlat=35.8&maxlat=42.2&minlon=25.65&maxlon=44.85';
  static const String _usgsUrl =
      'https://earthquake.usgs.gov/fdsnws/event/1/query?format=geojson&minlatitude=35.8&maxlatitude=42.2&minlongitude=25.65&maxlongitude=44.85&limit=35';

  static const List<String> _foreignKeywords = [
    'GREECE',
    'CRETE',
    'DODECANESE',
    'CYPRUS',
    'SYRIA',
    'IRAQ',
    'IRAN',
    'ARMENIA',
    'GEORGIA',
    'AZERBAIJAN',
    'BULGARIA',
    'ROMANIA',
    'ITALY',
    'EGYPT',
    'LEBANON',
    'ISRAEL',
    'YUNANISTAN',
    'YUNANİSTAN',
    'GIRIT',
    'GİRİT',
    'KIBRIS',
    'SURIYE',
    'SURİYE',
    'IRAK',
    'İRAN',
    'GÜRCİSTAN',
    'GURCISTAN',
    'ERMENİSTAN',
    'ERMENISTAN',
    'BULGARİSTAN',
    'BULGARISTAN',
    'RODOS',
    'ONIKI ADA',
    'ONİKİ ADA',
  ];

  /// Yalnızca Türkiye sınırları ve yakın Türk kıyı sularındaki depremleri kabul eder.
  static bool isInsideTurkey(double lat, double lon, String title) {
    if (lat < 35.80 || lat > 42.15 || lon < 25.65 || lon > 44.85) return false;
    // Güney Kıbrıs bölgesi hariç
    if (lat < 36.45 && lon > 31.80 && lon < 35.50) return false;
    // Güneydoğu Irak/İran köşesi hariç
    if (lat < 37.00 && lon > 42.30) return false;
    // Kuzeydoğu Gürcistan/Ermenistan köşesi hariç
    if (lat > 41.35 && lon > 41.60) return false;
    // Kuzeybatı Bulgaristan köşesi hariç
    if (lat > 41.95 && lon < 28.00) return false;

    final upper = title.toUpperCase();
    final hasTurkeyExplicit = upper.contains('TURKEY') || upper.contains('TÜRKİYE') || upper.contains('TURKIYE');
    if (!hasTurkeyExplicit) {
      for (final kw in _foreignKeywords) {
        if (upper.contains(kw)) return false;
      }
    }
    return true;
  }

  final http.Client _client;
  final Duration timeout;

  EarthquakeService({
    http.Client? client,
    this.timeout = const Duration(seconds: 9),
  }) : _client = client ?? http.Client();

  /// Seçili kaynaktan veya 5'li Süper modda tüm kaynaklardan paralel veri çeker ve gecikmelerini (ms) ölçer.
  Future<EarthquakeFetchResult> fetchLive({
    required EarthquakeProvider preferredProvider,
    int limit = 100,
  }) async {
    if (preferredProvider == EarthquakeProvider.allFast) {
      return _fetchAllParallel(limit: limit);
    }

    final sw = Stopwatch()..start();
    try {
      final list = await _fetchSingleProvider(preferredProvider, limit: limit);
      sw.stop();
      return EarthquakeFetchResult(
        earthquakes: list,
        activeProvider: preferredProvider,
        usedFallback: false,
        fetchedAtUtc: DateTime.now().toUtc(),
        activeSources: [preferredProvider.label],
        sourceTelemetry: [
          SourceLatency(
            name: preferredProvider.label,
            latencyMs: sw.elapsedMilliseconds,
            ok: true,
            count: list.length,
          ),
        ],
      );
    } catch (_) {
      final fallbackOrder = [
        EarthquakeProvider.afad,
        EarthquakeProvider.kandilli,
        EarthquakeProvider.emsc,
        EarthquakeProvider.usgs,
      ].where((p) => p != preferredProvider);

      for (final fb in fallbackOrder) {
        final fbSw = Stopwatch()..start();
        try {
          final list = await _fetchSingleProvider(fb, limit: limit);
          fbSw.stop();
          return EarthquakeFetchResult(
            earthquakes: list,
            activeProvider: fb,
            usedFallback: true,
            fetchedAtUtc: DateTime.now().toUtc(),
            activeSources: [fb.label],
            sourceTelemetry: [
              SourceLatency(
                name: fb.label,
                latencyMs: fbSw.elapsedMilliseconds,
                ok: true,
                count: list.length,
              ),
            ],
          );
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<(List<Earthquake>, SourceLatency)> _timedFetch(
    String label,
    Future<List<Earthquake>> Function() runner,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final list = await runner();
      sw.stop();
      return (
        list,
        SourceLatency(
          name: label,
          latencyMs: sw.elapsedMilliseconds,
          ok: list.isNotEmpty,
          count: list.length,
        ),
      );
    } catch (_) {
      sw.stop();
      return (
        <Earthquake>[],
        SourceLatency(
          name: label,
          latencyMs: sw.elapsedMilliseconds,
          ok: false,
          count: 0,
        ),
      );
    }
  }

  /// 5 hattı (AFAD Resmi + Kandilli + AFAD Yedek + EMSC + USGS) paralel çağırır ve çapraz doğrulama yapar.
  Future<EarthquakeFetchResult> _fetchAllParallel({required int limit}) async {
    final results = await Future.wait([
      _timedFetch('AFAD Resmi', () => _fetchAfadDirect(limit: limit)),
      _timedFetch('Kandilli', () => _fetchOrhan('kandilli', limit: limit)),
      _timedFetch('AFAD Yedek', () => _fetchOrhan('afad', limit: limit)),
      _timedFetch('EMSC', _fetchEmsc),
      _timedFetch('USGS', _fetchUsgs),
    ]);

    final afadDirect = results[0].$1;
    final kandilli = results[1].$1;
    final afadMirror = results[2].$1;
    final emsc = results[3].$1;
    final usgs = results[4].$1;
    final telemetry = [
      results[0].$2,
      results[1].$2,
      results[3].$2,
      results[4].$2,
    ];

    final sources = <String>[
      if (afadDirect.isNotEmpty || afadMirror.isNotEmpty) 'AFAD',
      if (kandilli.isNotEmpty) 'Kandilli',
      if (emsc.isNotEmpty) 'EMSC',
      if (usgs.isNotEmpty) 'USGS',
    ];

    if (sources.isEmpty) {
      throw Exception('AFAD Resmi, Kandilli, EMSC ve USGS kaynaklarına ulaşılamadı.');
    }

    final merged = <Earthquake>[];
    void addWithDedup(List<Earthquake> batch) {
      for (final eq in batch) {
        var matchedIndex = -1;
        for (var i = 0; i < merged.length; i++) {
          final existing = merged[i];
          final dtSec = existing.dateTime.difference(eq.dateTime).inSeconds.abs();
          if (dtSec > 90) continue;
          final km = existing.distanceKmTo(eq.latitude, eq.longitude);
          if (km <= 35.0 && (existing.magnitude - eq.magnitude).abs() <= 0.6) {
            matchedIndex = i;
            break;
          }
        }
        if (matchedIndex >= 0) {
          merged[matchedIndex] = merged[matchedIndex].withConfirmedSource(eq.providerLabel);
        } else {
          merged.add(eq);
        }
      }
    }

    addWithDedup(kandilli);
    addWithDedup(afadDirect.isNotEmpty ? afadDirect : afadMirror);
    addWithDedup(emsc);
    addWithDedup(usgs);

    merged.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return EarthquakeFetchResult(
      earthquakes: merged.take(limit).toList(),
      activeProvider: EarthquakeProvider.allFast,
      usedFallback: sources.length < 2,
      fetchedAtUtc: DateTime.now().toUtc(),
      activeSources: sources,
      sourceTelemetry: telemetry,
    );
  }

  Future<List<Earthquake>> _fetchSingleProvider(
    EarthquakeProvider provider, {
    required int limit,
  }) async {
    if (provider == EarthquakeProvider.emsc) return _fetchEmsc();
    if (provider == EarthquakeProvider.usgs) return _fetchUsgs();
    if (provider == EarthquakeProvider.afad) {
      try {
        final direct = await _fetchAfadDirect(limit: limit);
        if (direct.isNotEmpty) return direct;
      } catch (_) {}
      return _fetchOrhan('afad', limit: limit);
    }
    return _fetchOrhan(provider.apiKey, limit: limit);
  }

  Future<List<Earthquake>> _fetchAfadDirect({required int limit}) async {
    final nowUtc = DateTime.now().toUtc();
    final start = nowUtc.subtract(const Duration(hours: 24));
    final end = nowUtc.add(const Duration(hours: 1));
    String fmt(DateTime dt) =>
        '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}T'
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}:'
        '${dt.second.toString().padLeft(2, '0')}';

    final uri = Uri.parse(
      '$_afadDirectBaseUrl?start=${fmt(start)}&end=${fmt(end)}&limit=${limit.clamp(10, 80)}&orderby=timedesc',
    );
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json; charset=utf-8'},
    ).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('AFAD Resmi API yanıt vermedi (HTTP ${response.statusCode}).');
    }

    final decodedBody = utf8.decode(response.bodyBytes, allowMalformed: true);
    final payload = json.decode(decodedBody);
    if (payload is! List) {
      throw Exception('AFAD Resmi veri biçimi beklenmedik.');
    }

    final earthquakes = <Earthquake>[];
    for (final item in payload) {
      if (item is Map<String, dynamic>) {
        final parsed = Earthquake.tryFromAfadDirect(item);
        if (parsed != null && isInsideTurkey(parsed.latitude, parsed.longitude, parsed.title)) {
          earthquakes.add(parsed);
        }
      }
    }
    earthquakes.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return earthquakes;
  }

  Future<List<Earthquake>> _fetchOrhan(
    String providerKey, {
    required int limit,
  }) async {
    final uri = Uri.parse('$_orhanBaseUrl/$providerKey/live?limit=$limit');
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json; charset=utf-8'},
    ).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('$providerKey sunucusu yanıt vermedi (HTTP ${response.statusCode}).');
    }

    final decodedBody = utf8.decode(response.bodyBytes, allowMalformed: true);
    final payload = json.decode(decodedBody);
    if (payload is! Map<String, dynamic> || payload['result'] is! List) {
      throw Exception('$providerKey veri biçimi beklenmedik.');
    }

    final rawList = payload['result'] as List<dynamic>;
    final earthquakes = <Earthquake>[];
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        final parsed = Earthquake.tryFromJson(
          item,
          fallbackProvider: providerKey,
        );
        if (parsed != null && isInsideTurkey(parsed.latitude, parsed.longitude, parsed.title)) {
          earthquakes.add(parsed);
        }
      }
    }

    earthquakes.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return earthquakes;
  }

  Future<List<Earthquake>> _fetchEmsc() async {
    final uri = Uri.parse(_emscUrl);
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json; charset=utf-8'},
    ).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('EMSC sunucusu yanıt vermedi (HTTP ${response.statusCode}).');
    }

    final decodedBody = utf8.decode(response.bodyBytes, allowMalformed: true);
    final payload = json.decode(decodedBody);
    if (payload is! Map<String, dynamic> || payload['features'] is! List) {
      throw Exception('EMSC veri biçimi beklenmedik.');
    }

    final features = payload['features'] as List<dynamic>;
    final earthquakes = <Earthquake>[];
    for (final feat in features) {
      if (feat is Map<String, dynamic>) {
        final parsed = Earthquake.tryFromEmscFeature(feat);
        if (parsed != null && isInsideTurkey(parsed.latitude, parsed.longitude, parsed.title)) {
          earthquakes.add(parsed);
        }
      }
    }

    earthquakes.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return earthquakes;
  }

  Future<List<Earthquake>> _fetchUsgs() async {
    final uri = Uri.parse(_usgsUrl);
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json; charset=utf-8'},
    ).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('USGS sunucusu yanıt vermedi (HTTP ${response.statusCode}).');
    }

    final decodedBody = utf8.decode(response.bodyBytes, allowMalformed: true);
    final payload = json.decode(decodedBody);
    if (payload is! Map<String, dynamic> || payload['features'] is! List) {
      throw Exception('USGS veri biçimi beklenmedik.');
    }

    final features = payload['features'] as List<dynamic>;
    final earthquakes = <Earthquake>[];
    for (final feat in features) {
      if (feat is Map<String, dynamic>) {
        final parsed = Earthquake.tryFromUsgsFeature(feat);
        if (parsed != null && isInsideTurkey(parsed.latitude, parsed.longitude, parsed.title)) {
          earthquakes.add(parsed);
        }
      }
    }

    earthquakes.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return earthquakes;
  }

  void dispose() {
    _client.close();
  }
}
