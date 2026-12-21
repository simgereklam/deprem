import 'dart:math' as math;

/// Türkiye'nin 81 iline ait koordinat ve plaka bilgileri.
class TurkishCity {
  final int plateCode;
  final String name;
  final double latitude;
  final double longitude;

  const TurkishCity({
    required this.plateCode,
    required this.name,
    required this.latitude,
    required this.longitude,
  });
}

class TurkishCities {
  TurkishCities._();

  static const List<TurkishCity> all = [
    TurkishCity(plateCode: 1, name: 'Adana', latitude: 37.0000, longitude: 35.3213),
    TurkishCity(plateCode: 2, name: 'Adıyaman', latitude: 37.7648, longitude: 38.2786),
    TurkishCity(plateCode: 3, name: 'Afyonkarahisar', latitude: 38.7507, longitude: 30.5567),
    TurkishCity(plateCode: 4, name: 'Ağrı', latitude: 39.7191, longitude: 43.0503),
    TurkishCity(plateCode: 5, name: 'Amasya', latitude: 40.6499, longitude: 35.8353),
    TurkishCity(plateCode: 6, name: 'Ankara', latitude: 39.9334, longitude: 32.8597),
    TurkishCity(plateCode: 7, name: 'Antalya', latitude: 36.8969, longitude: 30.7133),
    TurkishCity(plateCode: 8, name: 'Artvin', latitude: 41.1828, longitude: 41.8183),
    TurkishCity(plateCode: 9, name: 'Aydın', latitude: 37.8560, longitude: 27.8416),
    TurkishCity(plateCode: 10, name: 'Balıkesir', latitude: 39.6484, longitude: 27.8826),
    TurkishCity(plateCode: 11, name: 'Bilecik', latitude: 40.1451, longitude: 29.9799),
    TurkishCity(plateCode: 12, name: 'Bingöl', latitude: 38.8855, longitude: 40.4966),
    TurkishCity(plateCode: 13, name: 'Bitlis', latitude: 38.4006, longitude: 42.1095),
    TurkishCity(plateCode: 14, name: 'Bolu', latitude: 40.7392, longitude: 31.6089),
    TurkishCity(plateCode: 15, name: 'Burdur', latitude: 37.7203, longitude: 30.2908),
    TurkishCity(plateCode: 16, name: 'Bursa', latitude: 40.1885, longitude: 29.0610),
    TurkishCity(plateCode: 17, name: 'Çanakkale', latitude: 40.1553, longitude: 26.4142),
    TurkishCity(plateCode: 18, name: 'Çankırı', latitude: 40.6013, longitude: 33.6134),
    TurkishCity(plateCode: 19, name: 'Çorum', latitude: 40.5506, longitude: 34.9556),
    TurkishCity(plateCode: 20, name: 'Denizli', latitude: 37.7765, longitude: 29.0864),
    TurkishCity(plateCode: 21, name: 'Diyarbakır', latitude: 37.9144, longitude: 40.2306),
    TurkishCity(plateCode: 22, name: 'Edirne', latitude: 41.6771, longitude: 26.5557),
    TurkishCity(plateCode: 23, name: 'Elazığ', latitude: 38.6810, longitude: 39.2264),
    TurkishCity(plateCode: 24, name: 'Erzincan', latitude: 39.7500, longitude: 39.5000),
    TurkishCity(plateCode: 25, name: 'Erzurum', latitude: 39.9043, longitude: 41.2679),
    TurkishCity(plateCode: 26, name: 'Eskişehir', latitude: 39.7767, longitude: 30.5206),
    TurkishCity(plateCode: 27, name: 'Gaziantep', latitude: 37.0662, longitude: 37.3833),
    TurkishCity(plateCode: 28, name: 'Giresun', latitude: 40.9128, longitude: 38.3895),
    TurkishCity(plateCode: 29, name: 'Gümüşhane', latitude: 40.4603, longitude: 39.4814),
    TurkishCity(plateCode: 30, name: 'Hakkâri', latitude: 37.5744, longitude: 43.7408),
    TurkishCity(plateCode: 31, name: 'Hatay', latitude: 36.2023, longitude: 36.1613),
    TurkishCity(plateCode: 32, name: 'Isparta', latitude: 37.7648, longitude: 30.5566),
    TurkishCity(plateCode: 33, name: 'Mersin', latitude: 36.8121, longitude: 34.6415),
    TurkishCity(plateCode: 34, name: 'İstanbul', latitude: 41.0082, longitude: 28.9784),
    TurkishCity(plateCode: 35, name: 'İzmir', latitude: 38.4237, longitude: 27.1428),
    TurkishCity(plateCode: 36, name: 'Kars', latitude: 40.6013, longitude: 43.0975),
    TurkishCity(plateCode: 37, name: 'Kastamonu', latitude: 41.3887, longitude: 33.7827),
    TurkishCity(plateCode: 38, name: 'Kayseri', latitude: 38.7312, longitude: 35.4787),
    TurkishCity(plateCode: 39, name: 'Kırklareli', latitude: 41.7333, longitude: 27.2167),
    TurkishCity(plateCode: 40, name: 'Kırşehir', latitude: 39.1425, longitude: 34.1709),
    TurkishCity(plateCode: 41, name: 'Kocaeli', latitude: 40.8533, longitude: 29.8815),
    TurkishCity(plateCode: 42, name: 'Konya', latitude: 37.8746, longitude: 32.4932),
    TurkishCity(plateCode: 43, name: 'Kütahya', latitude: 39.4167, longitude: 29.9833),
    TurkishCity(plateCode: 44, name: 'Malatya', latitude: 38.3552, longitude: 38.3095),
    TurkishCity(plateCode: 45, name: 'Manisa', latitude: 38.6191, longitude: 27.4289),
    TurkishCity(plateCode: 46, name: 'Kahramanmaraş', latitude: 37.5858, longitude: 36.9371),
    TurkishCity(plateCode: 47, name: 'Mardin', latitude: 37.3212, longitude: 40.7245),
    TurkishCity(plateCode: 48, name: 'Muğla', latitude: 37.2153, longitude: 28.3636),
    TurkishCity(plateCode: 49, name: 'Muş', latitude: 38.7432, longitude: 41.5064),
    TurkishCity(plateCode: 50, name: 'Nevşehir', latitude: 38.6244, longitude: 34.7239),
    TurkishCity(plateCode: 51, name: 'Niğde', latitude: 37.9667, longitude: 34.6833),
    TurkishCity(plateCode: 52, name: 'Ordu', latitude: 40.9839, longitude: 37.8764),
    TurkishCity(plateCode: 53, name: 'Rize', latitude: 41.0201, longitude: 40.5234),
    TurkishCity(plateCode: 54, name: 'Sakarya', latitude: 40.7569, longitude: 30.3781),
    TurkishCity(plateCode: 55, name: 'Samsun', latitude: 41.2867, longitude: 36.3300),
    TurkishCity(plateCode: 56, name: 'Siirt', latitude: 37.9333, longitude: 41.9500),
    TurkishCity(plateCode: 57, name: 'Sinop', latitude: 42.0231, longitude: 35.1531),
    TurkishCity(plateCode: 58, name: 'Sivas', latitude: 39.7477, longitude: 37.0179),
    TurkishCity(plateCode: 59, name: 'Tekirdağ', latitude: 40.9833, longitude: 27.5167),
    TurkishCity(plateCode: 60, name: 'Tokat', latitude: 40.3167, longitude: 36.5500),
    TurkishCity(plateCode: 61, name: 'Trabzon', latitude: 41.0015, longitude: 39.7178),
    TurkishCity(plateCode: 62, name: 'Tunceli', latitude: 39.1079, longitude: 39.5401),
    TurkishCity(plateCode: 63, name: 'Şanlıurfa', latitude: 37.1674, longitude: 38.7955),
    TurkishCity(plateCode: 64, name: 'Uşak', latitude: 38.6823, longitude: 29.4082),
    TurkishCity(plateCode: 65, name: 'Van', latitude: 38.4891, longitude: 43.4089),
    TurkishCity(plateCode: 66, name: 'Yozgat', latitude: 39.8181, longitude: 34.8147),
    TurkishCity(plateCode: 67, name: 'Zonguldak', latitude: 41.4564, longitude: 31.7987),
    TurkishCity(plateCode: 68, name: 'Aksaray', latitude: 38.3687, longitude: 34.0370),
    TurkishCity(plateCode: 69, name: 'Bayburt', latitude: 40.2552, longitude: 40.2249),
    TurkishCity(plateCode: 70, name: 'Karaman', latitude: 37.1759, longitude: 33.2287),
    TurkishCity(plateCode: 71, name: 'Kırıkkale', latitude: 39.8468, longitude: 33.5153),
    TurkishCity(plateCode: 72, name: 'Batman', latitude: 37.8812, longitude: 41.1351),
    TurkishCity(plateCode: 73, name: 'Şırnak', latitude: 37.5164, longitude: 42.4611),
    TurkishCity(plateCode: 74, name: 'Bartın', latitude: 41.6344, longitude: 32.3375),
    TurkishCity(plateCode: 75, name: 'Ardahan', latitude: 41.1105, longitude: 42.7022),
    TurkishCity(plateCode: 76, name: 'Iğdır', latitude: 39.9167, longitude: 44.0333),
    TurkishCity(plateCode: 77, name: 'Yalova', latitude: 40.6500, longitude: 29.2667),
    TurkishCity(plateCode: 78, name: 'Karabük', latitude: 41.2061, longitude: 32.6204),
    TurkishCity(plateCode: 79, name: 'Kilis', latitude: 36.7184, longitude: 37.1212),
    TurkishCity(plateCode: 80, name: 'Osmaniye', latitude: 37.0742, longitude: 36.2478),
    TurkishCity(plateCode: 81, name: 'Düzce', latitude: 40.8438, longitude: 31.1565),
  ];

  static TurkishCity get defaultCity => all[33]; // İstanbul (Plaka 34)

  static TurkishCity findByName(String name) {
    final normalized = _normalizeTr(name);
    for (final city in all) {
      if (_normalizeTr(city.name) == normalized) {
        return city;
      }
    }
    return defaultCity;
  }

  static TurkishCity findNearest(double lat, double lon) {
    var nearest = defaultCity;
    var bestKm = double.infinity;
    for (final city in all) {
      final km = _haversineKm(lat, lon, city.latitude, city.longitude);
      if (km < bestKm) {
        bestKm = km;
        nearest = city;
      }
    }
    return nearest;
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

  static String _normalizeTr(String value) {
    return value
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .trim();
  }
}
