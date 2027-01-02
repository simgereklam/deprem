import 'dart:math' as math;

/// Deprem veri kaynağı sağlayıcısı (4'lü Süper Çekirdek).
enum EarthquakeProvider {
  allFast('all', "4'lü Süper"),
  kandilli('kandilli', 'Kandilli'),
  afad('afad', 'AFAD'),
  emsc('emsc', 'EMSC'),
  usgs('usgs', 'USGS');

  final String apiKey;
  final String label;

  const EarthquakeProvider(this.apiKey, this.label);

  static EarthquakeProvider fromKey(String? key) {
    switch (key) {
      case 'kandilli':
        return EarthquakeProvider.kandilli;
      case 'afad':
        return EarthquakeProvider.afad;
      case 'emsc':
        return EarthquakeProvider.emsc;
      case 'usgs':
        return EarthquakeProvider.usgs;
      case 'all':
      default:
        return EarthquakeProvider.allFast;
    }
  }
}

/// Deprem şiddet kategorisi.
enum EarthquakeSeverity {
  low,
  moderate,
  high,
  critical,
}

/// Deprem merkezine en yakın yerleşim bilgisi.
class NearbyCity {
  final String name;
  final double distanceKm;

  const NearbyCity({
    required this.name,
    required this.distanceKm,
  });

  factory NearbyCity.fromJson(Map<String, dynamic> json) {
    final rawDist = double.tryParse(json['distance']?.toString() ?? '') ?? 0.0;
    return NearbyCity(
      name: (json['name'] ?? 'Bilinmiyor').toString(),
      distanceKm: rawDist / 1000.0,
    );
  }
}

/// Deprem kaydı veri modeli.
class Earthquake {
  final String id;
  final String title;
  final double magnitude;
  final double depthKm;
  final double latitude;
  final double longitude;
  final DateTime dateTime;
  final String provider;
  final String? epiCenterCity;
  final List<NearbyCity> closestCities;
  final List<String> confirmedSources;

  const Earthquake({
    required this.id,
    required this.title,
    required this.magnitude,
    required this.depthKm,
    required this.latitude,
    required this.longitude,
    required this.dateTime,
    required this.provider,
    this.epiCenterCity,
    this.closestCities = const [],
    this.confirmedSources = const [],
  });

  Earthquake withConfirmedSource(String sourceLabel) {
    final current = confirmedSources.isEmpty ? [providerLabel] : [...confirmedSources];
    if (!current.contains(sourceLabel)) {
      current.add(sourceLabel);
    }
    return Earthquake(
      id: id,
      title: title,
      magnitude: magnitude,
      depthKm: depthKm,
      latitude: latitude,
      longitude: longitude,
      dateTime: dateTime,
      provider: provider,
      epiCenterCity: epiCenterCity,
      closestCities: closestCities,
      confirmedSources: current,
    );
  }

  /// Kandilli / AFAD v2 ve eski API şemalarını güvenli biçimde ayrıştırır.
  static Earthquake? tryFromJson(Map<String, dynamic> json, {String fallbackProvider = 'kandilli'}) {
    final rawMag = double.tryParse(json['mag']?.toString() ?? '');
    if (rawMag == null) return null;

    double? lon;
    double? lat;
    final geojson = json['geojson'];
    if (geojson is Map<String, dynamic>) {
      final coords = geojson['coordinates'];
      if (coords is List && coords.length >= 2) {
        lon = double.tryParse(coords[0].toString());
        lat = double.tryParse(coords[1].toString());
      }
    }
    lat ??= double.tryParse(json['lat']?.toString() ?? '');
    lon ??= double.tryParse(json['lng']?.toString() ?? '');
    if (lat == null || lon == null) return null;

    final rawDateStr = (json['date_time'] ?? json['date'] ?? '').toString().trim();
    final createdAt = int.tryParse(json['created_at']?.toString() ?? '');
    final parsedDate = _parseDateTime(rawDateStr, createdAt);

    final idCandidate = (json['earthquake_id'] ?? json['_id'] ?? '').toString().trim();
    final id = idCandidate.isNotEmpty
        ? idCandidate
        : '${parsedDate.millisecondsSinceEpoch}_${lat.toStringAsFixed(3)}_${lon.toStringAsFixed(3)}';

    final title = (json['title'] ?? 'Bilinmeyen Konum').toString().trim();
    final depth = double.tryParse(json['depth']?.toString() ?? '') ?? 0.0;
    final provider = (json['provider'] ?? fallbackProvider).toString().toLowerCase();

    String? epiCenterCity;
    final nearby = <NearbyCity>[];
    final locProps = json['location_properties'];
    if (locProps is Map<String, dynamic>) {
      final epi = locProps['epiCenter'];
      if (epi is Map<String, dynamic> && epi['name'] != null) {
        epiCenterCity = epi['name'].toString();
      }
      final cities = locProps['closestCities'];
      if (cities is List) {
        for (final item in cities) {
          if (item is Map<String, dynamic>) {
            nearby.add(NearbyCity.fromJson(item));
          }
        }
      }
    }

    final provLabel = provider == 'afad' ? 'AFAD' : 'Kandilli';
    return Earthquake(
      id: id,
      title: title,
      magnitude: rawMag,
      depthKm: depth,
      latitude: lat,
      longitude: lon,
      dateTime: parsedDate,
      provider: provider,
      epiCenterCity: epiCenterCity,
      closestCities: nearby,
      confirmedSources: [provLabel],
    );
  }

  /// EMSC (Avrupa-Akdeniz Sismoloji Merkezi) GeoJSON özelliğini ayrıştırır.
  static Earthquake? tryFromEmscFeature(Map<String, dynamic> feature) {
    final props = feature['properties'];
    if (props is! Map<String, dynamic>) return null;

    final rawMag = double.tryParse(props['mag']?.toString() ?? '');
    final lat = double.tryParse(props['lat']?.toString() ?? '');
    final lon = double.tryParse(props['lon']?.toString() ?? '');
    if (rawMag == null || lat == null || lon == null) return null;

    final depth = double.tryParse(props['depth']?.toString() ?? '') ?? 7.0;
    final rawTime = (props['time'] ?? '').toString().trim();
    final parsedDate = DateTime.tryParse(rawTime)?.toUtc() ?? DateTime.now().toUtc();
    final rawId = (feature['id'] ?? props['unid'] ?? '').toString().trim();
    final id = rawId.isNotEmpty
        ? 'emsc_$rawId'
        : 'emsc_${parsedDate.millisecondsSinceEpoch}_${lat.toStringAsFixed(2)}';

    final rawRegion = (props['flynn_region'] ?? 'Türkiye').toString().trim();
    final title = _translateEmscRegion(rawRegion);

    return Earthquake(
      id: id,
      title: title,
      magnitude: rawMag,
      depthKm: depth,
      latitude: lat,
      longitude: lon,
      dateTime: parsedDate,
      provider: 'emsc',
      confirmedSources: const ['EMSC'],
    );
  }

  /// USGS (ABD Jeoloji Araştırmaları Kurumu) GeoJSON özelliğini ayrıştırır.
  static Earthquake? tryFromUsgsFeature(Map<String, dynamic> feature) {
    final props = feature['properties'];
    final geom = feature['geometry'];
    if (props is! Map<String, dynamic> || geom is! Map<String, dynamic>) return null;

    final rawMag = double.tryParse(props['mag']?.toString() ?? '');
    final coords = geom['coordinates'];
    if (rawMag == null || coords is! List || coords.length < 2) return null;

    final lon = double.tryParse(coords[0].toString());
    final lat = double.tryParse(coords[1].toString());
    final depth = coords.length >= 3 ? (double.tryParse(coords[2].toString()) ?? 10.0) : 10.0;
    if (lat == null || lon == null) return null;

    final epochMs = int.tryParse(props['time']?.toString() ?? '');
    final parsedDate = epochMs != null
        ? DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true)
        : DateTime.now().toUtc();
    final rawId = (feature['id'] ?? '').toString().trim();
    final id = rawId.isNotEmpty
        ? 'usgs_$rawId'
        : 'usgs_${parsedDate.millisecondsSinceEpoch}_${lat.toStringAsFixed(2)}';

    final rawPlace = (props['place'] ?? 'Türkiye').toString().trim();
    final cleanPlace = rawPlace
        .replaceAll(', Turkey', ' (USGS)')
        .replaceAll('Turkey', 'Türkiye (USGS)');

    return Earthquake(
      id: id,
      title: cleanPlace,
      magnitude: rawMag,
      depthKm: depth.abs(),
      latitude: lat,
      longitude: lon,
      dateTime: parsedDate,
      provider: 'usgs',
      confirmedSources: const ['USGS'],
    );
  }

  /// Doğrudan Resmi AFAD API (servisnet.afad.gov.tr) kaydını mahalle/köy detayıyla ayrıştırır.
  static Earthquake? tryFromAfadDirect(Map<String, dynamic> item) {
    final rawMag = double.tryParse(item['magnitude']?.toString() ?? '');
    final lat = double.tryParse(item['latitude']?.toString() ?? '');
    final lon = double.tryParse(item['longitude']?.toString() ?? '');
    if (rawMag == null || lat == null || lon == null) return null;

    final depth = double.tryParse(item['depth']?.toString() ?? '') ?? 7.0;
    final rawId = (item['eventID'] ?? '').toString().trim();
    final rawDate = (item['date'] ?? '').toString().trim();
    final parsedDate = DateTime.tryParse(rawDate.endsWith('Z') ? rawDate : '${rawDate}Z')?.toUtc() ??
        DateTime.now().toUtc();

    final loc = (item['location'] ?? 'Türkiye').toString().trim();
    final neighborhood = (item['neighborhood'] ?? '').toString().trim();
    final province = (item['province'] ?? '').toString().trim();
    final title = (neighborhood.isNotEmpty && !loc.toLowerCase().contains(neighborhood.toLowerCase()))
        ? '$neighborhood - $loc'
        : loc;

    final id = rawId.isNotEmpty
        ? 'afad_$rawId'
        : 'afad_${parsedDate.millisecondsSinceEpoch}_${lat.toStringAsFixed(2)}';

    return Earthquake(
      id: id,
      title: title,
      magnitude: rawMag,
      depthKm: depth.abs(),
      latitude: lat,
      longitude: lon,
      dateTime: parsedDate,
      provider: 'afad',
      epiCenterCity: province.isNotEmpty ? province : null,
      confirmedSources: const ['AFAD'],
    );
  }

  static String _translateEmscRegion(String raw) {
    final upper = raw.toUpperCase();
    const map = {
      'WESTERN TURKEY': 'BATI ANADOLU (EMSC)',
      'CENTRAL TURKEY': 'İÇ ANADOLU (EMSC)',
      'EASTERN TURKEY': 'DOĞU ANADOLU (EMSC)',
      'NORTHERN TURKEY': 'KUZEY ANADOLU (EMSC)',
      'SOUTHERN TURKEY': 'GÜNEY ANADOLU (EMSC)',
      'AEGEAN SEA': 'EGE DENİZİ (EMSC)',
      'MEDITERRANEAN SEA': 'AKDENİZ (EMSC)',
      'BLACK SEA': 'KARADENİZ (EMSC)',
      'MARMARA SEA': 'MARMARA DENİZİ (EMSC)',
      'DODECANESE ISLANDS, GREECE': 'ONİKİ ADALAR / EGE (EMSC)',
      'CYPRUS REGION': 'KIBRIS AÇIKLARI (EMSC)',
      'TURKEY-SYRIA BORDER REGION': 'TÜRKİYE-SURİYE SINIRI (EMSC)',
      'TURKEY-IRAN BORDER REGION': 'TÜRKİYE-İRAN SINIRI (EMSC)',
    };
    return map[upper] ?? raw;
  }

  static DateTime _parseDateTime(String dateStr, int? createdAtEpochSeconds) {
    if (dateStr.isNotEmpty) {
      final normalized = dateStr.replaceAll('.', '-').replaceFirst(' ', 'T');
      final hasZone = normalized.endsWith('Z') ||
          RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(normalized);
      final parsed = DateTime.tryParse(hasZone ? normalized : '$normalized+03:00');
      if (parsed != null) {
        return parsed.toUtc();
      }
    }
    if (createdAtEpochSeconds != null && createdAtEpochSeconds > 0) {
      return DateTime.fromMillisecondsSinceEpoch(createdAtEpochSeconds * 1000, isUtc: true);
    }
    return DateTime.now().toUtc();
  }

  DateTime get turkeyTime => dateTime.toUtc().add(const Duration(hours: 3));

  String get formattedTime {
    final t = turkeyTime;
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    final ss = t.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  String get formattedDateTime {
    final t = turkeyTime;
    final dd = t.day.toString().padLeft(2, '0');
    final mo = t.month.toString().padLeft(2, '0');
    final yyyy = t.year.toString();
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$dd.$mo.$yyyy $hh:$mm';
  }

  String relativeTimeFrom(DateTime nowUtc) {
    final diff = nowUtc.toUtc().difference(dateTime.toUtc());
    if (diff.isNegative || diff.inSeconds < 60) return 'Az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} sa önce';
    return '${diff.inDays} gün önce';
  }

  EarthquakeSeverity get severity {
    if (magnitude >= 5.0) return EarthquakeSeverity.critical;
    if (magnitude >= 4.0) return EarthquakeSeverity.high;
    if (magnitude >= 3.0) return EarthquakeSeverity.moderate;
    return EarthquakeSeverity.low;
  }

  String get severityLabel {
    switch (severity) {
      case EarthquakeSeverity.critical:
        return 'KRİTİK';
      case EarthquakeSeverity.high:
        return 'YÜKSEK';
      case EarthquakeSeverity.moderate:
        return 'ORTA';
      case EarthquakeSeverity.low:
        return 'DÜŞÜK';
    }
  }

  String get providerLabel {
    if (provider == 'afad') return 'AFAD';
    if (provider == 'emsc') return 'EMSC';
    if (provider == 'usgs') return 'USGS';
    return 'Kandilli';
  }

  int get confirmedCount => confirmedSources.isEmpty ? 1 : confirmedSources.length;

  /// Sığ (< 40 km) ve M ≥ 6.0 deniz/kıyı depremlerinde Tsunami & Kıyı riski tespiti.
  bool get isTsunamiRisk {
    if (magnitude < 6.0 || depthKm > 40.0) return false;
    final upper = title.toUpperCase();
    final hasSeaKeyword = upper.contains('DENİZ') ||
        upper.contains('DENIZ') ||
        upper.contains('AÇIK') ||
        upper.contains('KÖRFEZ') ||
        upper.contains('AEGEAN') ||
        upper.contains('MEDITERRANEAN') ||
        upper.contains('MARMARA') ||
        upper.contains('KIBRIS') ||
        upper.contains('CYPRUS') ||
        upper.contains('ADALAR');
    final nearCoast = latitude <= 37.2 ||
        longitude <= 27.6 ||
        (latitude >= 40.2 && latitude <= 41.1 && longitude >= 26.8 && longitude <= 29.6);
    return hasSeaKeyword || nearCoast;
  }

  double distanceKmTo(double targetLat, double targetLon) {
    const double earthRadiusKm = 6371.0;
    final dLat = _degToRad(targetLat - latitude);
    final dLon = _degToRad(targetLon - longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(latitude)) *
            math.cos(_degToRad(targetLat)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double estimatedPWaveSeconds(double surfaceDistanceKm) {
    final hypo = math.sqrt(surfaceDistanceKm * surfaceDistanceKm + depthKm * depthKm);
    return hypo / 6.0;
  }

  double estimatedSWaveSeconds(double surfaceDistanceKm) {
    final hypo = math.sqrt(surfaceDistanceKm * surfaceDistanceKm + depthKm * depthKm);
    return hypo / 3.5;
  }

  double estimatedMmiAt(double surfaceDistanceKm, {double soilBoostMmi = 0.0}) {
    final hypo = math.sqrt(surfaceDistanceKm * surfaceDistanceKm + depthKm * depthKm + 25.0);
    final raw = 1.5 * magnitude - 3.2 * (math.log(hypo) / math.ln10) + 3.1 + soilBoostMmi;
    return raw.clamp(1.0, 10.0);
  }

  /// Depremin hedef şehri etkileyip etkilemediğini belirler:
  /// 1) Belirtilen yarıçap (varsayılan 150 km) içindeyse etkiler,
  /// 2) Daha uzaktaysa yalnızca M ≥ 5.5 ve hedef şehirde hissedilir şiddet (MMI ≥ 3.2) üretiyorsa etkiler.
  bool affectsLocation(
    double targetLat,
    double targetLon, {
    required double radiusKm,
    double soilBoostMmi = 0.0,
  }) {
    final distKm = distanceKmTo(targetLat, targetLon);
    if (distKm <= radiusKm) return true;
    return magnitude >= 5.5 && estimatedMmiAt(distKm, soilBoostMmi: soilBoostMmi) >= 3.2;
  }

  String estimatedFeltLabelAt(double surfaceDistanceKm, {double soilBoostMmi = 0.0}) {
    final mmi = estimatedMmiAt(surfaceDistanceKm, soilBoostMmi: soilBoostMmi);
    if (mmi >= 6.5) return 'Çok Şiddetli (MMI VII+)';
    if (mmi >= 5.5) return 'Şiddetli (MMI VI)';
    if (mmi >= 4.5) return 'Orta-Güçlü (MMI V)';
    if (mmi >= 3.5) return 'Hafif Hissedilir (MMI IV)';
    if (mmi >= 2.5) return 'Zayıf (MMI III)';
    return 'Hissedilmez';
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
