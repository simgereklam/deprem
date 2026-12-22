import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Deprem sonrası dış ortam hayatta kalma hava durumu verisi (100% ücretsiz Open-Meteo).
class OutdoorWeather {
  final double currentTempC;
  final double tonightMinTempC;
  final double windKmh;
  final int weatherCode;
  final DateTime updatedAtUtc;

  const OutdoorWeather({
    required this.currentTempC,
    required this.tonightMinTempC,
    required this.windKmh,
    required this.weatherCode,
    required this.updatedAtUtc,
  });

  bool get isRainOrSnow => weatherCode >= 51;
  bool get isColdNight => tonightMinTempC <= 8.0;

  String get conditionTr {
    if (weatherCode == 0) return 'Açık';
    if (weatherCode <= 3) return 'Parçalı Bulutlu';
    if (weatherCode <= 48) return 'Sisli / Puslu';
    if (weatherCode <= 67) return 'Yağmurlu';
    if (weatherCode <= 77) return 'Karlı';
    if (weatherCode <= 82) return 'Sağanak Yağışlı';
    return 'Fırtınalı / Gökgürültülü';
  }

  String get survivalAdviceTr {
    if (tonightMinTempC <= 2.0) {
      return 'Don tehlikesi (${tonightMinTempC.round()}°C)! Termal battaniye, bere ve katmanlı kalın giysi alın.';
    }
    if (isRainOrSnow && isColdNight) {
      return 'Soğuk & yağışlı gece (${tonightMinTempC.round()}°C)! Su geçirmez mont, yağmurluk ve termal battaniye şart.';
    }
    if (isRainOrSnow) {
      return 'Yağış bekleniyor! Dışarı çıkarken yağmurluk ve kuru yedek kıyafet alın.';
    }
    if (isColdNight) {
      return 'Gece serin/soğuk (${tonightMinTempC.round()}°C). Toplanma alanı için sıcak tutan giysi ve battaniye alın.';
    }
    return 'Hava dışarıda beklemek için elverişli; yine de su ve fenerinizi yanınıza alın.';
  }

  Map<String, dynamic> toJson() => {
        'currentTempC': currentTempC,
        'tonightMinTempC': tonightMinTempC,
        'windKmh': windKmh,
        'weatherCode': weatherCode,
        'updatedAtMs': updatedAtUtc.millisecondsSinceEpoch,
      };

  static OutdoorWeather? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final cur = (raw['currentTempC'] as num?)?.toDouble();
    final minT = (raw['tonightMinTempC'] as num?)?.toDouble();
    final wind = (raw['windKmh'] as num?)?.toDouble();
    final code = (raw['weatherCode'] as num?)?.toInt();
    final ms = (raw['updatedAtMs'] as num?)?.toInt();
    if (cur == null || minT == null) return null;
    return OutdoorWeather(
      currentTempC: cur,
      tonightMinTempC: minT,
      windKmh: wind ?? 0.0,
      weatherCode: code ?? 0,
      updatedAtUtc: ms != null
          ? DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)
          : DateTime.now().toUtc(),
    );
  }
}

/// API anahtarsız ücretsiz Open-Meteo hava durumu istemcisi (çevrimdışı önbellekli).
class WeatherService {
  static const _kCacheKey = 'radar_cached_weather_v1';
  http.Client? _client;

  WeatherService({http.Client? client}) : _client = client;

  http.Client get _http => _client ??= http.Client();

  Future<OutdoorWeather?> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCacheKey);
      if (raw == null || raw.isEmpty) return null;
      return OutdoorWeather.tryFromJson(json.decode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<OutdoorWeather?> fetchLive(double lat, double lon) async {
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${lat.toStringAsFixed(4)}'
        '&longitude=${lon.toStringAsFixed(4)}'
        '&current=temperature_2m,weather_code,wind_speed_10m'
        '&daily=temperature_2m_min'
        '&timezone=Europe%2FIstanbul&forecast_days=1',
      );
      final resp = await _http.get(uri).timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return await loadCached();

      final data = json.decode(utf8.decode(resp.bodyBytes, allowMalformed: true));
      if (data is! Map<String, dynamic>) return await loadCached();

      final cur = data['current'] as Map<String, dynamic>?;
      final daily = data['daily'] as Map<String, dynamic>?;
      if (cur == null) return await loadCached();

      final temp = (cur['temperature_2m'] as num?)?.toDouble();
      if (temp == null) return await loadCached();
      final wind = (cur['wind_speed_10m'] as num?)?.toDouble() ?? 0.0;
      final code = (cur['weather_code'] as num?)?.toInt() ?? 0;

      double minTemp = temp;
      final minList = daily?['temperature_2m_min'];
      if (minList is List && minList.isNotEmpty && minList.first is num) {
        minTemp = (minList.first as num).toDouble();
      }

      final weather = OutdoorWeather(
        currentTempC: temp,
        tonightMinTempC: minTemp,
        windKmh: wind,
        weatherCode: code,
        updatedAtUtc: DateTime.now().toUtc(),
      );

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kCacheKey, json.encode(weather.toJson()));
      } catch (_) {}

      return weather;
    } catch (_) {
      return await loadCached();
    }
  }

  void dispose() {
    _client?.close();
  }
}
