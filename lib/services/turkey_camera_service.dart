import 'dart:convert';
import 'dart:math' as math;
import '../models/turkish_cities.dart';

/// Türkiye canlı halka açık şehir / belediye kamera kaydı.
class CityLiveCamera {
  final String id;
  final String cityName;
  final String label;
  final String url;
  final double latitude;
  final double longitude;
  final bool isOfficialMunicipality;

  const CityLiveCamera({
    required this.id,
    required this.cityName,
    required this.label,
    required this.url,
    required this.latitude,
    required this.longitude,
    this.isOfficialMunicipality = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'city': cityName,
        'label': label,
        'url': url,
        'official': isOfficialMunicipality,
      };
}

/// Türkiye'nin 81 ili ve doğrulanmış resmi belediye canlı şehir kameraları akıllı eşleştirici.
/// Deprem/erken uyarı sinyali geldiğinde (örn. Van) merkez üssüne en yakın il ve komşu resmi
/// belediye kameralarını otomatik seçer ve dahili canlı WebView oynatıcıya aktarır.
class TurkeyCameraService {
  /// Doğrulanmış resmi belediye canlı şehir kamera portalları (HTTP 200 halka açık yayınlar).
  static const List<CityLiveCamera> verifiedOfficialCameras = [
    CityLiveCamera(
      id: 'erzurum_bb',
      cityName: 'Erzurum',
      label: 'Erzurum BB Canlı',
      url: 'https://www.erzurum.bel.tr/canli-yayin',
      latitude: 39.9043,
      longitude: 41.2679,
      isOfficialMunicipality: true,
    ),
    CityLiveCamera(
      id: 'trabzon_bb',
      cityName: 'Trabzon',
      label: 'Trabzon BB Kameralar',
      url: 'https://www.trabzon.bel.tr/Web/SehirKameralari',
      latitude: 41.0027,
      longitude: 39.7168,
      isOfficialMunicipality: true,
    ),
    CityLiveCamera(
      id: 'rize_bel',
      cityName: 'Rize',
      label: 'Rize Belediyesi Canlı',
      url: 'https://www.rize.bel.tr/canli-kameralar',
      latitude: 41.0201,
      longitude: 40.5234,
      isOfficialMunicipality: true,
    ),
    CityLiveCamera(
      id: 'ordu_bb',
      cityName: 'Ordu',
      label: 'Ordu BB Kameralar',
      url: 'https://www.ordu.bel.tr/sehirkameralari.html',
      latitude: 40.9839,
      longitude: 37.8764,
      isOfficialMunicipality: true,
    ),
    CityLiveCamera(
      id: 'tekirdag_bb',
      cityName: 'Tekirdağ',
      label: 'Tekirdağ BB (Marmara)',
      url: 'https://www.tekirdag.bel.tr/sehir_kameralari',
      latitude: 40.9781,
      longitude: 27.5117,
      isOfficialMunicipality: true,
    ),
    CityLiveCamera(
      id: 'kocaeli_seyret',
      cityName: 'Kocaeli',
      label: 'Kocaeli Canlı Kameralar',
      url: 'https://kocaeliseyret.com/',
      latitude: 40.8533,
      longitude: 29.8815,
      isOfficialMunicipality: true,
    ),
    CityLiveCamera(
      id: 'denizli_bb',
      cityName: 'Denizli',
      label: 'Denizli BB (Ege)',
      url: 'https://www.denizli.bel.tr/hizli-erisim/sehir-kameralari',
      latitude: 37.7765,
      longitude: 29.0864,
      isOfficialMunicipality: true,
    ),
    CityLiveCamera(
      id: 'alanya_bel',
      cityName: 'Antalya',
      label: 'Alanya / Antalya Canlı',
      url: 'https://www.alanya.bel.tr/kameralar',
      latitude: 36.5444,
      longitude: 31.9954,
      isOfficialMunicipality: true,
    ),
  ];

  static String toProvinceSlug(String turkishCityName) {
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
    for (final rune in turkishCityName.trim().runes) {
      final ch = String.fromCharCode(rune);
      buf.write(map[ch] ?? ch.toLowerCase());
    }
    var slug = buf.toString().replaceAll(RegExp(r'[^a-z0-9]+'), '');
    if (slug == 'afyonkarahisar') slug = 'afyon';
    return slug;
  }

  static CityLiveCamera provincePortalFor(TurkishCity city) {
    final slug = toProvinceSlug(city.name);
    return CityLiveCamera(
      id: 'tr_$slug',
      cityName: city.name,
      label: '${city.name} Canlı Kameralar',
      url: 'https://www.canlimobese.com/mobese/turkiye/$slug/',
      latitude: city.latitude,
      longitude: city.longitude,
      isOfficialMunicipality: false,
    );
  }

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

  /// Hedef bölge (örn. Van) için birincil il kamerası + en yakın 3 resmi belediye kamerasını döner.
  static List<CityLiveCamera> findCamerasForLocation(
    double lat,
    double lon, {
    String? titleHint,
  }) {
    final targetCity = resolveProvince(lat, lon, titleHint: titleHint);
    final result = <CityLiveCamera>[];

    // Aynı ilde doğrulanmış resmi belediye kamerası varsa onu en başa koy, hemen yanına il portalını ekle
    final sameCityOfficial = verifiedOfficialCameras
        .where((c) => _normalizeTr(c.cityName) == _normalizeTr(targetCity.name))
        .toList();
    if (sameCityOfficial.isNotEmpty) {
      result.addAll(sameCityOfficial);
      result.add(provincePortalFor(targetCity));
    } else {
      result.add(provincePortalFor(targetCity));
    }

    // En yakın resmi belediye canlı kameralarını mesafeye göre sıralayıp ekle
    final sortedOfficial = [...verifiedOfficialCameras]..sort((a, b) {
        final da = _haversineKm(lat, lon, a.latitude, a.longitude);
        final db = _haversineKm(lat, lon, b.latitude, b.longitude);
        return da.compareTo(db);
      });

    for (final cam in sortedOfficial) {
      if (result.length >= 5) break;
      if (!result.any((existing) => existing.id == cam.id)) {
        result.add(cam);
      }
    }

    return result;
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
