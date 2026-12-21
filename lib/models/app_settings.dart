import 'earthquake.dart';
import 'turkish_cities.dart';

/// Acil durum aile / yakın kişi kaydı.
class EmergencyContact {
  final String name;
  final String phone;

  const EmergencyContact({
    required this.name,
    required this.phone,
  });

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};

  static EmergencyContact? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final name = (raw['name'] ?? '').toString().trim();
    final phone = (raw['phone'] ?? '').toString().trim();
    if (name.isEmpty || phone.isEmpty) return null;
    return EmergencyContact(name: name, phone: phone);
  }
}

/// Kullanıcı tercihleri, 7/24 arka plan izleme, canlı GPS, aile şehirleri ve acil kişiler.
class AppSettings {
  final EarthquakeProvider provider;
  final double minDisplayMagnitude;
  final double alarmThreshold;
  final int refreshSeconds;
  final String selectedCityName;
  final bool useGpsLocation;
  final double? gpsLat;
  final double? gpsLon;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool voiceAlertEnabled;
  final bool showFaultLines;
  final bool onlyNearCityAlarm;
  final double alarmRadiusKm;
  final bool backgroundMonitorEnabled;
  final bool nightGuardEnabled;
  final double nightGuardThresholdG;
  final List<String> familyCityNames;
  final List<EmergencyContact> emergencyContacts;

  const AppSettings({
    this.provider = EarthquakeProvider.allFast,
    this.minDisplayMagnitude = 3.0,
    this.alarmThreshold = 4.5,
    this.refreshSeconds = 15,
    this.selectedCityName = 'İstanbul',
    this.useGpsLocation = true,
    this.gpsLat,
    this.gpsLon,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.voiceAlertEnabled = true,
    this.showFaultLines = true,
    this.onlyNearCityAlarm = false,
    this.alarmRadiusKm = 300.0,
    this.backgroundMonitorEnabled = true,
    this.nightGuardEnabled = false,
    this.nightGuardThresholdG = 0.30,
    this.familyCityNames = const [],
    this.emergencyContacts = const [],
  });

  TurkishCity get selectedCity => TurkishCities.findByName(selectedCityName);

  List<TurkishCity> get familyCities =>
      familyCityNames.map(TurkishCities.findByName).toList();

  bool get hasLiveGps => useGpsLocation && gpsLat != null && gpsLon != null;

  double get effectiveLatitude => hasLiveGps ? gpsLat! : selectedCity.latitude;

  double get effectiveLongitude => hasLiveGps ? gpsLon! : selectedCity.longitude;

  String get effectiveLocationLabel =>
      hasLiveGps ? '${selectedCity.name} (GPS)' : selectedCity.name;

  AppSettings copyWith({
    EarthquakeProvider? provider,
    double? minDisplayMagnitude,
    double? alarmThreshold,
    int? refreshSeconds,
    String? selectedCityName,
    bool? useGpsLocation,
    double? gpsLat,
    double? gpsLon,
    bool clearGps = false,
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? voiceAlertEnabled,
    bool? showFaultLines,
    bool? onlyNearCityAlarm,
    double? alarmRadiusKm,
    bool? backgroundMonitorEnabled,
    bool? nightGuardEnabled,
    double? nightGuardThresholdG,
    List<String>? familyCityNames,
    List<EmergencyContact>? emergencyContacts,
  }) {
    return AppSettings(
      provider: provider ?? this.provider,
      minDisplayMagnitude: minDisplayMagnitude ?? this.minDisplayMagnitude,
      alarmThreshold: alarmThreshold ?? this.alarmThreshold,
      refreshSeconds: refreshSeconds ?? this.refreshSeconds,
      selectedCityName: selectedCityName ?? this.selectedCityName,
      useGpsLocation: useGpsLocation ?? this.useGpsLocation,
      gpsLat: clearGps ? null : (gpsLat ?? this.gpsLat),
      gpsLon: clearGps ? null : (gpsLon ?? this.gpsLon),
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      voiceAlertEnabled: voiceAlertEnabled ?? this.voiceAlertEnabled,
      showFaultLines: showFaultLines ?? this.showFaultLines,
      onlyNearCityAlarm: onlyNearCityAlarm ?? this.onlyNearCityAlarm,
      alarmRadiusKm: alarmRadiusKm ?? this.alarmRadiusKm,
      backgroundMonitorEnabled: backgroundMonitorEnabled ?? this.backgroundMonitorEnabled,
      nightGuardEnabled: nightGuardEnabled ?? this.nightGuardEnabled,
      nightGuardThresholdG: nightGuardThresholdG ?? this.nightGuardThresholdG,
      familyCityNames: familyCityNames ?? this.familyCityNames,
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
    );
  }
}
