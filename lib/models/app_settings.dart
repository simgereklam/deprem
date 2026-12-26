import 'earthquake.dart';
import 'turkish_cities.dart';
import '../services/weather_service.dart';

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

/// Kişisel Bina & Zemin Risk Profili (zemin büyütmeli yerel şiddet tahmini).
class BuildingSoilProfile {
  /// 'pre1999', '1999_2018', 'post2018'
  final String constructionEra;

  /// 'rock' (Kaya), 'stiff' (Sert Zemin), 'alluvium' (Alüvyon / Dolgu)
  final String soilType;

  final int floorCount;

  const BuildingSoilProfile({
    this.constructionEra = '1999_2018',
    this.soilType = 'stiff',
    this.floorCount = 5,
  });

  /// Zemin tipine göre tahmini yerel MMI büyütme katsayısı.
  double get soilAmplificationMmi {
    switch (soilType) {
      case 'alluvium':
        return 1.0;
      case 'rock':
        return -0.3;
      case 'stiff':
      default:
        return 0.3;
    }
  }

  /// Yapı yaşı + zemin + kat sayısına göre sade risk puanı (1..100).
  int get structuralRiskScore {
    var score = 25;
    if (constructionEra == 'pre1999') {
      score += 40;
    } else if (constructionEra == '1999_2018') {
      score += 18;
    } else {
      score += 5;
    }
    if (soilType == 'alluvium') {
      score += 25;
    } else if (soilType == 'stiff') {
      score += 10;
    }
    if (floorCount >= 8) score += 8;
    return score.clamp(10, 98);
  }

  String get eraLabel {
    switch (constructionEra) {
      case 'pre1999':
        return '1999 Öncesi';
      case 'post2018':
        return '2018 TBDY Sonrası';
      case '1999_2018':
      default:
        return '1999 – 2018 Arası';
    }
  }

  String get soilLabel {
    switch (soilType) {
      case 'rock':
        return 'Kaya Zemin (Düşük Büyütme)';
      case 'alluvium':
        return 'Alüvyon / Dolgu (+1.0 MMI Büyütme)';
      case 'stiff':
      default:
        return 'Sert Zemin (+0.3 MMI)';
    }
  }

  Map<String, dynamic> toJson() => {
        'constructionEra': constructionEra,
        'soilType': soilType,
        'floorCount': floorCount,
      };

  factory BuildingSoilProfile.fromJson(Map<String, dynamic> json) {
    return BuildingSoilProfile(
      constructionEra: (json['constructionEra'] ?? '1999_2018').toString(),
      soilType: (json['soilType'] ?? 'stiff').toString(),
      floorCount: (json['floorCount'] as num?)?.toInt() ?? 5,
    );
  }
}

/// Aile Buluşma Noktası Planı (1. ve 2. Buluşma Parkı / Alanı, çevrimdışı saklanır).
class FamilyMeetingPoint {
  final String name;
  final String note;
  final double latitude;
  final double longitude;

  const FamilyMeetingPoint({
    required this.name,
    this.note = '',
    required this.latitude,
    required this.longitude,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'note': note,
        'lat': latitude,
        'lon': longitude,
      };

  static FamilyMeetingPoint? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final name = (raw['name'] ?? '').toString().trim();
    final lat = (raw['lat'] as num?)?.toDouble();
    final lon = (raw['lon'] as num?)?.toDouble();
    if (name.isEmpty || lat == null || lon == null) return null;
    return FamilyMeetingPoint(
      name: name,
      note: (raw['note'] ?? '').toString().trim(),
      latitude: lat,
      longitude: lon,
    );
  }
}

/// "Ben de Hissettim" kişisel çevrimdışı deprem günlüğü kaydı.
class FeltQuakeEntry {
  final String quakeId;
  final String title;
  final double magnitude;
  final String feltLevel; // 'Hafif', 'Orta', 'Şiddetli'
  final String note;
  final DateTime savedAtUtc;

  const FeltQuakeEntry({
    required this.quakeId,
    required this.title,
    required this.magnitude,
    required this.feltLevel,
    this.note = '',
    required this.savedAtUtc,
  });

  Map<String, dynamic> toJson() => {
        'quakeId': quakeId,
        'title': title,
        'magnitude': magnitude,
        'feltLevel': feltLevel,
        'note': note,
        'savedAtMs': savedAtUtc.millisecondsSinceEpoch,
      };

  static FeltQuakeEntry? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final title = (raw['title'] ?? '').toString().trim();
    final level = (raw['feltLevel'] ?? '').toString().trim();
    if (title.isEmpty || level.isEmpty) return null;
    final ms = (raw['savedAtMs'] as num?)?.toInt();
    return FeltQuakeEntry(
      quakeId: (raw['quakeId'] ?? '').toString(),
      title: title,
      magnitude: (raw['magnitude'] as num?)?.toDouble() ?? 0.0,
      feltLevel: level,
      note: (raw['note'] ?? '').toString().trim(),
      savedAtUtc: ms != null
          ? DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)
          : DateTime.now().toUtc(),
    );
  }
}

/// Kullanıcı tercihleri, 7/24 koruma, canlı GPS, STA/LTA, Afet Pil Modu, Buluşma Planı, SKT ve Hissettim Günlüğü.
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
  final bool autoEscapeFlashlight;
  final bool lockscreenMedicalCardEnabled;
  final bool disasterBatteryMode;
  final bool autoPilotMapEnabled;
  final bool autoOpenFullscreenMap;
  final bool autoRubbleOnHeavyShake;
  final String residenceFloorNote;
  final DateTime? lastGpsTimestampUtc;
  final WeatherSatelliteOverlay weatherSatelliteOverlay;
  final String familyRoomCode;
  final bool autoBackgroundSmsEnabled;
  final bool autoConnectRegionCamera;
  final BuildingSoilProfile buildingProfile;
  final List<String> familyCityNames;
  final List<EmergencyContact> emergencyContacts;
  final EmergencyMedicalProfile medicalProfile;
  final List<String> checkedKitItems;
  final Map<String, String> kitExpiryDates;
  final List<FamilyMeetingPoint> meetingPoints;
  final List<FeltQuakeEntry> feltJournal;

  const AppSettings({
    this.provider = EarthquakeProvider.allFast,
    this.minDisplayMagnitude = 0.0,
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
    this.nightGuardEnabled = true,
    this.nightGuardThresholdG = 0.30,
    this.nightGuardChargingOnly = false,
    this.nightProfileEnabled = true,
    this.nightStartHour = 23,
    this.nightEndHour = 7,
    this.nightAlarmThreshold = 3.8,
    this.autoEscapeFlashlight = true,
    this.lockscreenMedicalCardEnabled = false,
    this.disasterBatteryMode = false,
    this.autoPilotMapEnabled = true,
    this.autoOpenFullscreenMap = true,
    this.autoRubbleOnHeavyShake = true,
    this.residenceFloorNote = '',
    this.lastGpsTimestampUtc,
    this.weatherSatelliteOverlay = WeatherSatelliteOverlay.both,
    this.familyRoomCode = '',
    this.autoBackgroundSmsEnabled = false,
    this.autoConnectRegionCamera = true,
    this.buildingProfile = const BuildingSoilProfile(),
    this.familyCityNames = const [],
    this.emergencyContacts = const [],
    this.medicalProfile = const EmergencyMedicalProfile(),
    this.checkedKitItems = const [],
    this.kitExpiryDates = const {},
    this.meetingPoints = const [],
    this.feltJournal = const [],
  });

  TurkishCity get selectedCity => TurkishCities.findByName(selectedCityName);

  List<TurkishCity> get familyCities =>
      familyCityNames.map(TurkishCities.findByName).toList();

  bool get hasLiveGps => useGpsLocation && gpsLat != null && gpsLon != null;

  double get effectiveLatitude => hasLiveGps ? gpsLat! : selectedCity.latitude;

  double get effectiveLongitude => hasLiveGps ? gpsLon! : selectedCity.longitude;

  String get effectiveLocationLabel =>
      hasLiveGps ? '${selectedCity.name} (GPS)' : selectedCity.name;

  String get lastGpsTimeLabelTr {
    final ts = lastGpsTimestampUtc;
    if (ts == null) return 'Kayıtlı şehir merkezi';
    final tr = ts.toUtc().add(const Duration(hours: 3));
    return '${tr.day.toString().padLeft(2, '0')}.${tr.month.toString().padLeft(2, '0')} '
        '${tr.hour.toString().padLeft(2, '0')}:${tr.minute.toString().padLeft(2, '0')}';
  }

  int get effectiveRefreshSeconds => disasterBatteryMode ? 60 : refreshSeconds;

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
    bool? autoEscapeFlashlight,
    bool? lockscreenMedicalCardEnabled,
    bool? disasterBatteryMode,
    bool? autoPilotMapEnabled,
    bool? autoOpenFullscreenMap,
    bool? autoRubbleOnHeavyShake,
    String? residenceFloorNote,
    DateTime? lastGpsTimestampUtc,
    WeatherSatelliteOverlay? weatherSatelliteOverlay,
    String? familyRoomCode,
    bool? autoBackgroundSmsEnabled,
    bool? autoConnectRegionCamera,
    BuildingSoilProfile? buildingProfile,
    List<String>? familyCityNames,
    List<EmergencyContact>? emergencyContacts,
    EmergencyMedicalProfile? medicalProfile,
    List<String>? checkedKitItems,
    Map<String, String>? kitExpiryDates,
    List<FamilyMeetingPoint>? meetingPoints,
    List<FeltQuakeEntry>? feltJournal,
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
      autoEscapeFlashlight: autoEscapeFlashlight ?? this.autoEscapeFlashlight,
      lockscreenMedicalCardEnabled:
          lockscreenMedicalCardEnabled ?? this.lockscreenMedicalCardEnabled,
      disasterBatteryMode: disasterBatteryMode ?? this.disasterBatteryMode,
      autoPilotMapEnabled: autoPilotMapEnabled ?? this.autoPilotMapEnabled,
      autoOpenFullscreenMap: autoOpenFullscreenMap ?? this.autoOpenFullscreenMap,
      autoRubbleOnHeavyShake: autoRubbleOnHeavyShake ?? this.autoRubbleOnHeavyShake,
      residenceFloorNote: residenceFloorNote ?? this.residenceFloorNote,
      lastGpsTimestampUtc: lastGpsTimestampUtc ?? this.lastGpsTimestampUtc,
      weatherSatelliteOverlay: weatherSatelliteOverlay ?? this.weatherSatelliteOverlay,
      familyRoomCode: familyRoomCode ?? this.familyRoomCode,
      autoBackgroundSmsEnabled: autoBackgroundSmsEnabled ?? this.autoBackgroundSmsEnabled,
      autoConnectRegionCamera: autoConnectRegionCamera ?? this.autoConnectRegionCamera,
      buildingProfile: buildingProfile ?? this.buildingProfile,
      familyCityNames: familyCityNames ?? this.familyCityNames,
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
      medicalProfile: medicalProfile ?? this.medicalProfile,
      checkedKitItems: checkedKitItems ?? this.checkedKitItems,
      kitExpiryDates: kitExpiryDates ?? this.kitExpiryDates,
      meetingPoints: meetingPoints ?? this.meetingPoints,
      feltJournal: feltJournal ?? this.feltJournal,
    );
  }
}
