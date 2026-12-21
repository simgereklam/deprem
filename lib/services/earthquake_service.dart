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

  const EarthquakeFetchResult({
    required this.earthquakes,
    required this.activeProvider,
    required this.usedFallback,
    required this.fetchedAtUtc,
  });
}

/// Kandilli ve AFAD canlı deprem servisinden UTF-8 güvenli veri çeker.
class EarthquakeService {
  static const String _baseUrl = 'https://api.orhanaydogdu.com.tr/deprem';
  final http.Client _client;
  final Duration timeout;

  EarthquakeService({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  /// Seçili kaynaktan veri çeker; başarısız olursa otomatik diğer kaynağa düşer.
  Future<EarthquakeFetchResult> fetchLive({
    required EarthquakeProvider preferredProvider,
    int limit = 100,
  }) async {
    try {
      final list = await _fetchFromProvider(preferredProvider, limit: limit);
      return EarthquakeFetchResult(
        earthquakes: list,
        activeProvider: preferredProvider,
        usedFallback: false,
        fetchedAtUtc: DateTime.now().toUtc(),
      );
    } catch (_) {
      final fallback = preferredProvider == EarthquakeProvider.kandilli
          ? EarthquakeProvider.afad
          : EarthquakeProvider.kandilli;
      final list = await _fetchFromProvider(fallback, limit: limit);
      return EarthquakeFetchResult(
        earthquakes: list,
        activeProvider: fallback,
        usedFallback: true,
        fetchedAtUtc: DateTime.now().toUtc(),
      );
    }
  }

  Future<List<Earthquake>> _fetchFromProvider(
    EarthquakeProvider provider, {
    required int limit,
  }) async {
    final uri = Uri.parse('$_baseUrl/${provider.apiKey}/live?limit=$limit');
    final response = await _client.get(
      uri,
      headers: const {
        'Accept': 'application/json; charset=utf-8',
      },
    ).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('${provider.label} sunucusu yanıt vermedi (HTTP ${response.statusCode}).');
    }

    // Türkçe karakterlerin bozulmaması için her zaman ham baytlardan UTF-8 çözülür.
    final decodedBody = utf8.decode(response.bodyBytes, allowMalformed: true);
    final payload = json.decode(decodedBody);
    if (payload is! Map<String, dynamic> || payload['result'] is! List) {
      throw Exception('${provider.label} veri biçimi beklenmedik.');
    }

    final rawList = payload['result'] as List<dynamic>;
    final earthquakes = <Earthquake>[];
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        final parsed = Earthquake.tryFromJson(
          item,
          fallbackProvider: provider.apiKey,
        );
        if (parsed != null) {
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
