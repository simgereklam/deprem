import 'earthquake.dart';
import 'turkish_cities.dart';

/// Kullanıcı tercihleri, 7/24 arka plan izleme, canlı GPS ve alarm yapılandırması.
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
  final bool showFaultLines;
  final bool onlyNearCityAlarm;
  final double alarmRadiusKm;
  final bool backgroundMonitorEnabled;
  final bool nightGuardEnabled;
  final double nightGuardThresholdG;

  const AppSettings({
    this.provider = EarthquakeProvider.kandilli,
    this.minDisplayMagnitude = 3.0,
    this.alarmThreshold = 4.5,
    this.refreshSeconds = 15,
    this.selectedCityName = 'İstanbul',
    this.useGpsLocation = true,
    this.gpsLat,
    this.gpsLon,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.showFaultLines = true,
    this.onlyNearCityAlarm = false,
    this.alarmRadiusKm = 300.0,
    this.backgroundMonitorEnabled = true,
    this.nightGuardEnabled = false,
    this.nightGuardThresholdG = 0.30,
  });

  TurkishCity get selectedCity => TurkishCities.findByName(selectedCityName);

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
    bool? showFaultLines,
    bool? onlyNearCityAlarm,
    double? alarmRadiusKm,
    bool? backgroundMonitorEnabled,
    bool? nightGuardEnabled,
    double? nightGuardThresholdG,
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
      showFaultLines: showFaultLines ?? this.showFaultLines,
      onlyNearCityAlarm: onlyNearCityAlarm ?? this.onlyNearCityAlarm,
      alarmRadiusKm: alarmRadiusKm ?? this.alarmRadiusKm,
      backgroundMonitorEnabled: backgroundMonitorEnabled ?? this.backgroundMonitorEnabled,
      nightGuardEnabled: nightGuardEnabled ?? this.nightGuardEnabled,
      nightGuardThresholdG: nightGuardThresholdG ?? this.nightGuardThresholdG,
    );
  }
}
