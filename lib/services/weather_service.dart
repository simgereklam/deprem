import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Harita üzerindeki canlı meteoroloji uydu / yağış radarı katman modu.
enum WeatherSatelliteOverlay {
  off('Kapalı'),
  radar('Yağış Radarı'),
  meteosat('Meteosat Uydu'),
  both('Uydu + Radar');

  final String label;
  const WeatherSatelliteOverlay(this.label);

  String get key => name;

  static WeatherSatelliteOverlay fromKey(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return WeatherSatelliteOverlay.both;
  }
}

/// Deprem sonrası dış ortam canlı hava durumu, atmosfer basıncı ve NOAA uzay hava durumu (100% ücretsiz).
class OutdoorWeather {
  final double currentTempC;
  final double tonightMinTempC;
  final double windKmh;
  final double windGustKmh;
  final double surfacePressureHpa;
  final int cloudCoverPct;
  final int precipitationProbPct;
  final int weatherCode;
  final double? noaaKpIndex;
  final String? liveRadarTileTemplate;
  final DateTime updatedAtUtc;

  const OutdoorWeather({
    required this.currentTempC,
    required this.tonightMinTempC,
    required this.windKmh,
    this.windGustKmh = 0.0,
    this.surfacePressureHpa = 1013.2,
    this.cloudCoverPct = 0,
    this.precipitationProbPct = 0,
    required this.weatherCode,
    this.noaaKpIndex,
    this.liveRadarTileTemplate,
    required this.updatedAtUtc,
  });

  bool get isRainOrSnow => weatherCode >= 51;
  bool get isColdNight => tonightMinTempC <= 8.0;
  bool get isSevereWind => windGustKmh >= 50.0 || windKmh >= 38.0;
  bool get isLowPressureStorm => surfacePressureHpa > 800 && surfacePressureHpa <= 1002.0;

  String get conditionTr {
    if (weatherCode == 0) return 'Açık';
    if (weatherCode <= 3) return 'Parçalı Bulutlu';
    if (weatherCode <= 48) return 'Sisli / Puslu';
    if (weatherCode <= 67) return 'Yağmurlu';
    if (weatherCode <= 77) return 'Karlı';
    if (weatherCode <= 82) return 'Sağanak Yağışlı';
    return 'Fırtınalı / Gökgürültülü';
  }

  String get geomagneticStatusTr {
    final kp = noaaKpIndex;
    if (kp == null) return 'Veri bekleniyor';
    if (kp >= 6.0) return 'Kp ${kp.toStringAsFixed(1)} • Şiddetli Jeomanyetik Fırtına (GPS sapması olası)';
    if (kp >= 5.0) return 'Kp ${kp.toStringAsFixed(1)} • G1 Jeomanyetik Fırtına';
    if (kp >= 4.0) return 'Kp ${kp.toStringAsFixed(1)} • Hareketli İyonosfer';
    return 'Kp ${kp.toStringAsFixed(1)} • Sakin (GPS & Uydu Normal)';
  }

  String get survivalAdviceTr {
    if (tonightMinTempC <= 2.0) {
      return 'Don / hipotermi tehlikesi (${tonightMinTempC.round()}°C)! Termal battaniye, bere ve katmanlı kalın giysi şart.';
    }
    if (isSevereWind) {
      return 'Kuvvetli rüzgâr hamlesi (${windGustKmh.round()} km/s)! Çadır, tabela ve hasarlı bina cephelerinden uzak durun.';
    }
    if (isRainOrSnow && isColdNight) {
      return 'Soğuk & yağışlı gece (${tonightMinTempC.round()}°C)! Su geçirmez mont, yağmurluk ve termal battaniye alın.';
    }
    if (isRainOrSnow) {
      return 'Yağış bekleniyor (%$precipitationProbPct)! Dışarı çıkarken yağmurluk ve kuru yedek kıyafet alın.';
    }
    if (isColdNight) {
      return 'Gece serin/soğuk (${tonightMinTempC.round()}°C). Toplanma alanı için sıcak tutan giysi ve battaniye alın.';
    }
    return 'Hava dışarıda beklemek için elverişli; yine de su, güç bankası ve fenerinizi yanınıza alın.';
  }

  Map<String, dynamic> toJson() => {
        'currentTempC': currentTempC,
        'tonightMinTempC': tonightMinTempC,
        'windKmh': windKmh,
        'windGustKmh': windGustKmh,
        'surfacePressureHpa': surfacePressureHpa,
        'cloudCoverPct': cloudCoverPct,
        'precipitationProbPct': precipitationProbPct,
        'weatherCode': weatherCode,
        'noaaKpIndex': noaaKpIndex,
        'liveRadarTileTemplate': liveRadarTileTemplate,
        'updatedAtMs': updatedAtUtc.millisecondsSinceEpoch,
      };

  static OutdoorWeather? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final cur = (raw['currentTempC'] as num?)?.toDouble();
    final minT = (raw['tonightMinTempC'] as num?)?.toDouble();
    final wind = (raw['windKmh'] as num?)?.toDouble();
    final gust = (raw['windGustKmh'] as num?)?.toDouble();
    final press = (raw['surfacePressureHpa'] as num?)?.toDouble();
    final cloud = (raw['cloudCoverPct'] as num?)?.toInt();
    final precip = (raw['precipitationProbPct'] as num?)?.toInt();
    final code = (raw['weatherCode'] as num?)?.toInt();
    final kp = (raw['noaaKpIndex'] as num?)?.toDouble();
    final radarUrl = raw['liveRadarTileTemplate']?.toString();
    final ms = (raw['updatedAtMs'] as num?)?.toInt();
    if (cur == null || minT == null) return null;
    return OutdoorWeather(
      currentTempC: cur,
      tonightMinTempC: minT,
      windKmh: wind ?? 0.0,
      windGustKmh: gust ?? (wind ?? 0.0),
      surfacePressureHpa: press ?? 1013.2,
      cloudCoverPct: cloud ?? 0,
      precipitationProbPct: precip ?? 0,
      weatherCode: code ?? 0,
      noaaKpIndex: kp,
      liveRadarTileTemplate: (radarUrl != null && radarUrl.isNotEmpty) ? radarUrl : null,
      updatedAtUtc: ms != null
          ? DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)
          : DateTime.now().toUtc(),
    );
  }
}

/// API anahtarsız %100 ücretsiz Open-Meteo, RainViewer Canlı Yağış Radarı, EUMETSAT Meteosat ve NOAA SWPC istemcisi.
class WeatherService {
  static const _kCacheKey = 'radar_cached_weather_v2';
  static const String eumetsatWmsBaseUrl = 'https://view.eumetsat.int/geoserver/wms?';
  static const String eumetsatIrLayer = 'msg_fes:ir108';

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

  /// RainViewer canlı Doppler yağış radarı son kare şablon URL'ini çeker.
  Future<String?> fetchLiveRadarTileTemplate() async {
    try {
      final resp = await _http
          .get(
            Uri.parse('https://api.rainviewer.com/public/weather-maps.json'),
            headers: const {'User-Agent': 'AnadoluDepremRadari/10.0'},
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final data = json.decode(utf8.decode(resp.bodyBytes, allowMalformed: true));
      if (data is! Map<String, dynamic>) return null;
      final host = (data['host'] ?? 'https://tilecache.rainviewer.com').toString();
      final radar = data['radar'] as Map<String, dynamic>?;
      final past = radar?['past'] as List<dynamic>?;
      if (past == null || past.isEmpty) return null;
      final latest = past.last;
      if (latest is! Map) return null;
      final path = latest['path']?.toString() ?? '';
      if (path.isEmpty) return null;
      return '$host$path/256/{z}/{x}/{y}/2/1_1.png';
    } catch (_) {
      return null;
    }
  }

  /// NOAA SWPC canlı güneş/jeomanyetik fırtına Kp endeksini (0–9) çeker.
  Future<double?> fetchNoaaKpIndex() async {
    try {
      final resp = await _http
          .get(
            Uri.parse('https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json'),
            headers: const {'User-Agent': 'AnadoluDepremRadari/10.0'},
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final data = json.decode(utf8.decode(resp.bodyBytes, allowMalformed: true));
      if (data is! List || data.length < 2) return null;
      final lastRow = data.last;
      if (lastRow is List && lastRow.length >= 2) {
        return double.tryParse(lastRow[1].toString());
      }
      return null;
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
        '&current=temperature_2m,weather_code,wind_speed_10m,wind_gusts_10m,surface_pressure,cloud_cover'
        '&hourly=precipitation_probability'
        '&daily=temperature_2m_min'
        '&timezone=Europe%2FIstanbul&forecast_days=1',
      );

      final results = await Future.wait<dynamic>([
        _http.get(uri).timeout(const Duration(seconds: 7)),
        fetchLiveRadarTileTemplate(),
        fetchNoaaKpIndex(),
      ]);

      final resp = results[0] as http.Response;
      final radarTileTemplate = results[1] as String?;
      final noaaKp = results[2] as double?;

      if (resp.statusCode != 200) return await loadCached();

      final data = json.decode(utf8.decode(resp.bodyBytes, allowMalformed: true));
      if (data is! Map<String, dynamic>) return await loadCached();

      final cur = data['current'] as Map<String, dynamic>?;
      final daily = data['daily'] as Map<String, dynamic>?;
      final hourly = data['hourly'] as Map<String, dynamic>?;
      if (cur == null) return await loadCached();

      final temp = (cur['temperature_2m'] as num?)?.toDouble();
      if (temp == null) return await loadCached();
      final wind = (cur['wind_speed_10m'] as num?)?.toDouble() ?? 0.0;
      final gust = (cur['wind_gusts_10m'] as num?)?.toDouble() ?? wind;
      final pressure = (cur['surface_pressure'] as num?)?.toDouble() ?? 1013.2;
      final cloudCover = (cur['cloud_cover'] as num?)?.round() ?? 0;
      final code = (cur['weather_code'] as num?)?.toInt() ?? 0;

      double minTemp = temp;
      final minList = daily?['temperature_2m_min'];
      if (minList is List && minList.isNotEmpty && minList.first is num) {
        minTemp = (minList.first as num).toDouble();
      }

      int precipProb = 0;
      final probList = hourly?['precipitation_probability'];
      if (probList is List && probList.isNotEmpty) {
        final trHour = DateTime.now().toUtc().add(const Duration(hours: 3)).hour;
        final idx = trHour.clamp(0, probList.length - 1);
        final v = probList[idx];
        if (v is num) precipProb = v.round();
      }

      final weather = OutdoorWeather(
        currentTempC: temp,
        tonightMinTempC: minTemp,
        windKmh: wind,
        windGustKmh: gust,
        surfacePressureHpa: pressure,
        cloudCoverPct: cloudCover,
        precipitationProbPct: precipProb,
        weatherCode: code,
        noaaKpIndex: noaaKp,
        liveRadarTileTemplate: radarTileTemplate,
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
