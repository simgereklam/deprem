import 'dart:convert';
import 'dart:math' as math;
import '../models/turkish_cities.dart';

/// Bağımsız, reklamsız ve giriş gerektirmeyen doğrudan resmi belediye canlı kamera akışı.
class CityLiveCamera {
  final String id;
  final String cityName;
  final String label;
  final String url;
  final String referer;
  final double latitude;
  final double longitude;
  final bool isDirectPlayer;

  const CityLiveCamera({
    required this.id,
    required this.cityName,
    required this.label,
    required this.url,
    this.referer = '',
    required this.latitude,
    required this.longitude,
    this.isDirectPlayer = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'city': cityName,
        'label': label,
        'url': url,
        'referer': referer,
        'official': isDirectPlayer,
      };
}

/// 100% bağımsız, reklamsız ve giriş gerektirmeyen Türkiye resmi belediye canlı kameraları eşleştiricisi.
/// Üçüncü parti reklam/doğrulama portalları (canlimobese vb.) kullanılmaz; yalnızca doğrudan çalışan
/// resmi belediye oynatıcıları (yayin.tr/oynatici, Trabzon EmbedPlayer, Kocaeli, Tekirdağ, Denizli, Ordu)
/// en yakın mesafeye göre otomatik sıralanır.
class TurkeyCameraService {
  /// Canlı doğrulanmış (HTTP 200), reklamsız ve giriş gerektirmeyen doğrudan resmi belediye kameraları.
  static const List<CityLiveCamera> verifiedOfficialCameras = [
    CityLiveCamera(
      id: 'erzurum_cifte',
      cityName: 'Erzurum',
      label: 'Erzurum Çifte Minareler (Canlı)',
      url: 'https://yayin.tr/oynatici/erzurumbuyuksehirbelcifteminareler',
      referer: 'https://www.erzurum.bel.tr/',
      latitude: 39.9056,
      longitude: 41.2778,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'erzurum_yakutiye',
      cityName: 'Erzurum',
      label: 'Erzurum Yakutiye Meydan (Canlı)',
      url: 'https://yayin.tr/oynatici/erzurumbuyuksehirbelyakutiyemedrese',
      referer: 'https://www.erzurum.bel.tr/',
      latitude: 39.9065,
      longitude: 41.2719,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'trabzon_meydan',
      cityName: 'Trabzon',
      label: 'Trabzon Meydan Canlı Video',
      url: 'https://sehirkamerasi.trabzon.bel.tr/stream/EmbedPlayer/3041?autoplay=true',
      referer: 'https://www.trabzon.bel.tr/',
      latitude: 41.0056,
      longitude: 39.7296,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'trabzon_ayasofya',
      cityName: 'Trabzon',
      label: 'Trabzon Ayasofya Kavşağı',
      url: 'https://sehirkamerasi.trabzon.bel.tr/stream/EmbedPlayer/3050?autoplay=true',
      referer: 'https://www.trabzon.bel.tr/',
      latitude: 41.0033,
      longitude: 39.6961,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'rize_meydan',
      cityName: 'Rize',
      label: 'Rize Meydan (Canlı)',
      url: 'https://yayin.tr/oynatici/rizebelediyesimeydan',
      referer: 'https://www.rize.bel.tr/',
      latitude: 41.0247,
      longitude: 40.5177,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'alanya_damlatas',
      cityName: 'Antalya',
      label: 'Antalya / Alanya Damlataş (Canlı)',
      url: 'https://yayin.tr/oynatici/alanyabelediyesidamlatas',
      referer: 'https://www.alanya.bel.tr/',
      latitude: 36.5444,
      longitude: 31.9954,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'karaman_meydan',
      cityName: 'Karaman',
      label: 'Karaman Demokrasi Meydanı (Canlı)',
      url: 'https://yayin.tr/oynatici/karamanbelediyesidemokrasimeydani',
      referer: 'https://www.karaman.bel.tr/',
      latitude: 37.1811,
      longitude: 33.2150,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'kocaeli_seyret',
      cityName: 'Kocaeli',
      label: 'Kocaeli / Marmara Canlı',
      url: 'https://kocaeliseyret.com/',
      referer: 'https://kocaeliseyret.com/',
      latitude: 40.7654,
      longitude: 29.9408,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'tekirdag_bb',
      cityName: 'Tekirdağ',
      label: 'Tekirdağ / Marmara Resmi',
      url: 'https://www.tekirdag.bel.tr/sehir_kameralari',
      referer: 'https://www.tekirdag.bel.tr/',
      latitude: 40.9781,
      longitude: 27.5117,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'denizli_bb',
      cityName: 'Denizli',
      label: 'Denizli / Ege Resmi',
      url: 'https://www.denizli.bel.tr/hizli-erisim/sehir-kameralari',
      referer: 'https://www.denizli.bel.tr/',
      latitude: 37.7765,
      longitude: 29.0864,
      isDirectPlayer: true,
    ),
    CityLiveCamera(
      id: 'ordu_bb',
      cityName: 'Ordu',
      label: 'Ordu Karadeniz Resmi',
      url: 'https://www.ordu.bel.tr/sehirkameralari.html',
      referer: 'https://www.ordu.bel.tr/',
      latitude: 40.9839,
      longitude: 37.8764,
      isDirectPlayer: true,
    ),
  ];

  /// Deprem başlığından veya GPS koordinatından hedef Türkiye ilini bulur.
  static TurkishCity resolveProvince(double lat, double lon, {String? titleHint}) {
    if (titleHint != null && titleHint.trim().isNotEmpty) {
      final normTitle = _normalizeTr(titleHint);
      for (final city in TurkishCities.all) {
        final normCity = _normalizeTr(city.name);
        if (normCity.length >= 3 && normTitle.contains(normCity)) {
          return city;
        }
      }
    }
    return TurkishCities.findNearest(lat, lon);
  }

  /// Hedef bölge (örn. Van) için en yakın 6 doğrudan resmi belediye canlı kamerasını mesafeye göre sıralar.
  /// Üçüncü parti reklam/doğrulama siteleri olmadan doğrudan temiz canlı video oynatır.
  static List<CityLiveCamera> findCamerasForLocation(
    double lat,
    double lon, {
    String? titleHint,
  }) {
    final sorted = [...verifiedOfficialCameras]..sort((a, b) {
        final da = _haversineKm(lat, lon, a.latitude, a.longitude);
        final db = _haversineKm(lat, lon, b.latitude, b.longitude);
        return da.compareTo(db);
      });
    return sorted.take(6).toList();
  }

  /// Native LiveCameraActivity için JSON payload üretir.
  static String buildNativePayloadJson({
    required double lat,
    required double lon,
    required String title,
    double? magnitude,
    bool autoTriggered = false,
  }) {
    final province = resolveProvince(lat, lon, titleHint: title);
    final cameras = findCamerasForLocation(lat, lon, titleHint: title);
    return json.encode({
      'province': province.name,
      'headline': title,
      'magnitude': magnitude ?? 0.0,
      'autoTriggered': autoTriggered,
      'cameras': cameras.map((c) => c.toJson()).toList(),
    });
  }

  static String _normalizeTr(String raw) {
    return raw
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ı', 'i')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .trim();
  }

  static double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
