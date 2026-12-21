import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/earthquake.dart';

/// Deprem veri akışı sonucu.
class EarthquakeFetchResult {
  final List<Earthquake> earthquakes;
  final EarthquakeProvider activeProvider;
  final bool usedFallback;
  final DateTime fetchedAtUtc;
  final List<String> activeSources;

  const EarthquakeFetchResult({
    required this.earthquakes,
    required this.activeProvider,
    required this.usedFallback,
    required this.fetchedAtUtc,
    this.activeSources = const [],
  });
}

/// Kandilli, AFAD, EMSC ve USGS canlı deprem servislerinden 4'lü paralel UTF-8 güvenli veri çeker.
class EarthquakeService {
  static const String _orhanBaseUrl = 'https://api.orhanaydogdu.com.tr/deprem';
  static const String _emscUrl =
      'https://www.seismicportal.eu/fdsnws/event/1/query?limit=40&format=json&minlat=35.0&maxlat=43.0&minlon=25.0&maxlon=45.5';
  static const String _usgsUrl =
      'https://earthquake.usgs.gov/fdsnws/event/1/query?format=geojson&minlatitude=35.0&maxlatitude=43.0&minlongitude=25.0&maxlongitude=45.5&limit=35';

  final http.Client _client;
  final Duration timeout;

  EarthquakeService({
    http.Client? client,
    this.timeout = const Duration(seconds: 9),
  }) : _client = client ?? http.Client();

  /// Seçili kaynaktan veya 4'lü Süper modda Kandilli + AFAD + EMSC + USGS'den paralel veri çeker.
  Future<EarthquakeFetchResult> fetchLive({
    required EarthquakeProvider preferredProvider,
    int limit = 100,
  }) async {
    if (preferredProvider == EarthquakeProvider.allFast) {
      return _fetchAllParallel(limit: limit);
    }

    try {
      final list = await _fetchSingleProvider(preferredProvider, limit: limit);
      return EarthquakeFetchResult(
        earthquakes: list,
        activeProvider: preferredProvider,
        usedFallback: false,
        fetchedAtUtc: DateTime.now().toUtc(),
        activeSources: [preferredProvider.label],
      );
    } catch (_) {
      final fallbackOrder = [
        EarthquakeProvider.kandilli,
        EarthquakeProvider.afad,
        EarthquakeProvider.emsc,
        EarthquakeProvider.usgs,
      ].where((p) => p != preferredProvider);

      for (final fb in fallbackOrder) {
        try {
          final list = await _fetchSingleProvider(fb, limit: limit);
          return EarthquakeFetchResult(
            earthquakes: list,
            activeProvider: fb,
            usedFallback: true,
            fetchedAtUtc: DateTime.now().toUtc(),
            activeSources: [fb.label],
          );
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// 4 kaynağı paralel çağırır; aynı depremi eşleştirip doğrulama sayısını (örn. 3/4) işler.
  Future<EarthquakeFetchResult> _fetchAllParallel({required int limit}) async {
    final results = await Future.wait<List<Earthquake>>([
      _fetchOrhan('kandilli', limit: limit).catchError((_) => <Earthquake>[]),
      _fetchOrhan('afad', limit: limit).catchError((_) => <Earthquake>[]),
      _fetchEmsc().catchError((_) => <Earthquake>[]),
      _fetchUsgs().catchError((_) => <Earthquake>[]),
    ]);

    final kandilli = results[0];
    final afad = results[1];
    final emsc = results[2];
    final usgs = results[3];

    final sources = <String>[
      if (kandilli.isNotEmpty) 'Kandilli',
      if (afad.isNotEmpty) 'AFAD',
      if (emsc.isNotEmpty) 'EMSC',
      if (usgs.isNotEmpty) 'USGS',
    ];

    if (sources.isEmpty) {
      throw Exception('Kandilli, AFAD, EMSC ve USGS kaynaklarına ulaşılamadı.');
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
    addWithDedup(afad);
    addWithDedup(emsc);
    addWithDedup(usgs);

    merged.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return EarthquakeFetchResult(
      earthquakes: merged.take(limit).toList(),
      activeProvider: EarthquakeProvider.allFast,
      usedFallback: sources.length < 2,
      fetchedAtUtc: DateTime.now().toUtc(),
      activeSources: sources,
    );
  }

  Future<List<Earthquake>> _fetchSingleProvider(
    EarthquakeProvider provider, {
    required int limit,
  }) {
    if (provider == EarthquakeProvider.emsc) return _fetchEmsc();
    if (provider == EarthquakeProvider.usgs) return _fetchUsgs();
    return _fetchOrhan(provider.apiKey, limit: limit);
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
        if (parsed != null) earthquakes.add(parsed);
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
        if (parsed != null) earthquakes.add(parsed);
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
        if (parsed != null) earthquakes.add(parsed);
      }
    }

    earthquakes.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return earthquakes;
  }

  void dispose() {
    _client.close();
  }
}
