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

/// Acil durum tıbbi kimlik bilgisi (cihazda çevrimdışı saklanır).
class EmergencyMedicalProfile {
  final String fullName;
  final String bloodType;
  final String allergies;
  final String medications;

  const EmergencyMedicalProfile({
    this.fullName = '',
    this.bloodType = '',
    this.allergies = '',
    this.medications = '',
  });

  bool get isEmpty =>
      fullName.trim().isEmpty &&
      bloodType.trim().isEmpty &&
      allergies.trim().isEmpty &&
      medications.trim().isEmpty;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'bloodType': bloodType,
        'allergies': allergies,
        'medications': medications,
      };

  factory EmergencyMedicalProfile.fromJson(Map<String, dynamic> json) {
    return EmergencyMedicalProfile(
      fullName: (json['fullName'] ?? '').toString(),
      bloodType: (json['bloodType'] ?? '').toString(),
      allergies: (json['allergies'] ?? '').toString(),
      medications: (json['medications'] ?? '').toString(),
    );
  }
}

/// Kullanıcı tercihleri, 7/24 arka plan izleme, canlı GPS, STA/LTA, tıbbi kimlik ve deprem çantası.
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
  final bool nightGuardChargingOnly;
  final bool nightProfileEnabled;
  final int nightStartHour;
  final int nightEndHour;
  final double nightAlarmThreshold;
  final List<String> familyCityNames;
  final List<EmergencyContact> emergencyContacts;
  final EmergencyMedicalProfile medicalProfile;
  final List<String> checkedKitItems;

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
    this.nightGuardChargingOnly = false,
    this.nightProfileEnabled = true,
    this.nightStartHour = 23,
    this.nightEndHour = 7,
    this.nightAlarmThreshold = 3.8,
    this.familyCityNames = const [],
    this.emergencyContacts = const [],
    this.medicalProfile = const EmergencyMedicalProfile(),
    this.checkedKitItems = const [],
  });

  TurkishCity get selectedCity => TurkishCities.findByName(selectedCityName);

  List<TurkishCity> get familyCities =>
      familyCityNames.map(TurkishCities.findByName).toList();

  bool get hasLiveGps => useGpsLocation && gpsLat != null && gpsLon != null;

  double get effectiveLatitude => hasLiveGps ? gpsLat! : selectedCity.latitude;

  double get effectiveLongitude => hasLiveGps ? gpsLon! : selectedCity.longitude;

  String get effectiveLocationLabel =>
      hasLiveGps ? '${selectedCity.name} (GPS)' : selectedCity.name;

  bool get isNightWindowNow {
    if (!nightProfileEnabled) return false;
    final trHour = DateTime.now().toUtc().add(const Duration(hours: 3)).hour;
    return nightStartHour > nightEndHour
        ? (trHour >= nightStartHour || trHour < nightEndHour)
        : (trHour >= nightStartHour && trHour < nightEndHour);
  }

  double get effectiveAlarmThreshold => isNightWindowNow
      ? (nightAlarmThreshold < alarmThreshold ? nightAlarmThreshold : alarmThreshold)
      : alarmThreshold;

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
    bool? nightGuardChargingOnly,
    bool? nightProfileEnabled,
    int? nightStartHour,
    int? nightEndHour,
    double? nightAlarmThreshold,
    List<String>? familyCityNames,
    List<EmergencyContact>? emergencyContacts,
    EmergencyMedicalProfile? medicalProfile,
    List<String>? checkedKitItems,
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
      nightGuardChargingOnly: nightGuardChargingOnly ?? this.nightGuardChargingOnly,
      nightProfileEnabled: nightProfileEnabled ?? this.nightProfileEnabled,
      nightStartHour: nightStartHour ?? this.nightStartHour,
      nightEndHour: nightEndHour ?? this.nightEndHour,
      nightAlarmThreshold: nightAlarmThreshold ?? this.nightAlarmThreshold,
      familyCityNames: familyCityNames ?? this.familyCityNames,
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
      medicalProfile: medicalProfile ?? this.medicalProfile,
      checkedKitItems: checkedKitItems ?? this.checkedKitItems,
    );
  }
}
