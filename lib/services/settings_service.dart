import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../models/earthquake.dart';
import 'weather_service.dart';

/// Kullanıcı ayarlarını, buluşma planını, SKT tarihlerini, Aile Ağı kodunu ve Hissettim günlüğünü cihazda saklar.
class SettingsService {
  static const _kProvider = 'radar_provider';
  static const _kMinMag = 'radar_min_mag_v2';
  static const _kAlarmThreshold = 'radar_alarm_threshold';
  static const _kRefreshSeconds = 'radar_refresh_seconds';
  static const _kSelectedCity = 'radar_selected_city';
  static const _kUseGpsLocation = 'radar_use_gps_location';
  static const _kGpsLat = 'radar_gps_lat';
  static const _kGpsLon = 'radar_gps_lon';
  static const _kSoundEnabled = 'radar_sound_enabled';
  static const _kVibrationEnabled = 'radar_vibration_enabled';
  static const _kVoiceAlertEnabled = 'radar_voice_alert_enabled';
  static const _kShowFaultLines = 'radar_show_fault_lines';
  static const _kOnlyNearCity = 'radar_only_near_city_v2';
  static const _kAlarmRadiusKm = 'radar_alarm_radius_km_v2';
  static const _kBackgroundEnabled = 'radar_background_enabled';
  static const _kNightGuardEnabled = 'radar_night_guard_enabled';
  static const _kNightGuardThresholdG = 'radar_night_guard_threshold_g_v2';
  static const _kNightGuardChargingOnly = 'radar_night_guard_charging_only_v2';
  static const _kNightProfileEnabled = 'radar_night_profile_enabled';
  static const _kNightStartHour = 'radar_night_start_hour';
  static const _kNightEndHour = 'radar_night_end_hour';
  static const _kNightAlarmThreshold = 'radar_night_alarm_threshold';
  static const _kAutoEscapeFlashlight = 'radar_auto_escape_flashlight';
  static const _kLockscreenMedical = 'radar_lockscreen_medical';
  static const _kDisasterBattery = 'radar_disaster_battery';
  static const _kAutoPilotMap = 'radar_auto_pilot_map';
  static const _kAutoOpenFullscreen = 'radar_auto_open_fullscreen';
  static const _kAutoRubbleShake = 'radar_auto_rubble_shake_v2';
  static const _kResidenceFloorNote = 'radar_residence_floor_note';
  static const _kLastGpsMs = 'radar_last_gps_ms';
  static const _kWeatherOverlay = 'radar_weather_overlay';
  static const _kFamilyRoomCode = 'radar_family_room_code';
  static const _kAutoBgSms = 'radar_auto_bg_sms';
  static const _kAutoRegionCamera = 'radar_auto_region_camera';
  static const _kBuildingProfile = 'radar_building_profile';
  static const _kFamilyCities = 'radar_family_cities';
  static const _kEmergencyContacts = 'radar_emergency_contacts';
  static const _kMedicalProfile = 'radar_medical_profile';
  static const _kCheckedKitItems = 'radar_checked_kit_items';
  static const _kKitExpiryDates = 'radar_kit_expiry_dates';
  static const _kMeetingPoints = 'radar_meeting_points';
  static const _kFeltJournal = 'radar_felt_journal';

  Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final familyCities = prefs.getStringList(_kFamilyCities) ?? const [];
      final checkedKit = prefs.getStringList(_kCheckedKitItems) ?? const [];

      final contacts = <EmergencyContact>[];
      final rawContacts = prefs.getString(_kEmergencyContacts);
      if (rawContacts != null && rawContacts.isNotEmpty) {
        final decoded = json.decode(rawContacts);
        if (decoded is List) {
          for (final item in decoded) {
            final parsed = EmergencyContact.tryFromJson(item);
            if (parsed != null) contacts.add(parsed);
          }
        }
      }

      var medical = const EmergencyMedicalProfile();
      final rawMedical = prefs.getString(_kMedicalProfile);
      if (rawMedical != null && rawMedical.isNotEmpty) {
        final decoded = json.decode(rawMedical);
        if (decoded is Map<String, dynamic>) {
          medical = EmergencyMedicalProfile.fromJson(decoded);
        }
      }

      var building = const BuildingSoilProfile();
      final rawBuilding = prefs.getString(_kBuildingProfile);
      if (rawBuilding != null && rawBuilding.isNotEmpty) {
        final decoded = json.decode(rawBuilding);
        if (decoded is Map<String, dynamic>) {
          building = BuildingSoilProfile.fromJson(decoded);
        }
      }

      final expiryDates = <String, String>{};
      final rawExpiry = prefs.getString(_kKitExpiryDates);
      if (rawExpiry != null && rawExpiry.isNotEmpty) {
        final decoded = json.decode(rawExpiry);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (k != null && v != null) expiryDates[k.toString()] = v.toString();
          });
        }
      }

      final meetings = <FamilyMeetingPoint>[];
      final rawMeetings = prefs.getString(_kMeetingPoints);
      if (rawMeetings != null && rawMeetings.isNotEmpty) {
        final decoded = json.decode(rawMeetings);
        if (decoded is List) {
          for (final item in decoded) {
            final parsed = FamilyMeetingPoint.tryFromJson(item);
            if (parsed != null) meetings.add(parsed);
          }
        }
      }

      final journal = <FeltQuakeEntry>[];
      final rawJournal = prefs.getString(_kFeltJournal);
      if (rawJournal != null && rawJournal.isNotEmpty) {
        final decoded = json.decode(rawJournal);
        if (decoded is List) {
          for (final item in decoded) {
            final parsed = FeltQuakeEntry.tryFromJson(item);
            if (parsed != null) journal.add(parsed);
          }
        }
      }

      final lastGpsMs = prefs.getInt(_kLastGpsMs);

      return AppSettings(
        provider: EarthquakeProvider.fromKey(prefs.getString(_kProvider)),
        minDisplayMagnitude: prefs.getDouble(_kMinMag) ?? 0.0,
        alarmThreshold: prefs.getDouble(_kAlarmThreshold) ?? 4.5,
        refreshSeconds: prefs.getInt(_kRefreshSeconds) ?? 15,
        selectedCityName: prefs.getString(_kSelectedCity) ?? 'İstanbul',
        useGpsLocation: prefs.getBool(_kUseGpsLocation) ?? true,
        gpsLat: prefs.getDouble(_kGpsLat),
        gpsLon: prefs.getDouble(_kGpsLon),
        soundEnabled: prefs.getBool(_kSoundEnabled) ?? true,
        vibrationEnabled: prefs.getBool(_kVibrationEnabled) ?? true,
        voiceAlertEnabled: prefs.getBool(_kVoiceAlertEnabled) ?? true,
        showFaultLines: prefs.getBool(_kShowFaultLines) ?? true,
        onlyNearCityAlarm: prefs.getBool(_kOnlyNearCity) ?? true,
        alarmRadiusKm: prefs.getDouble(_kAlarmRadiusKm) ?? 150.0,
        backgroundMonitorEnabled: prefs.getBool(_kBackgroundEnabled) ?? true,
        nightGuardEnabled: prefs.getBool(_kNightGuardEnabled) ?? true,
        nightGuardThresholdG: prefs.getDouble(_kNightGuardThresholdG) ?? 0.35,
        nightGuardChargingOnly: prefs.getBool(_kNightGuardChargingOnly) ?? true,
        nightProfileEnabled: prefs.getBool(_kNightProfileEnabled) ?? true,
        nightStartHour: prefs.getInt(_kNightStartHour) ?? 23,
        nightEndHour: prefs.getInt(_kNightEndHour) ?? 7,
        nightAlarmThreshold: prefs.getDouble(_kNightAlarmThreshold) ?? 3.8,
        autoEscapeFlashlight: prefs.getBool(_kAutoEscapeFlashlight) ?? true,
        lockscreenMedicalCardEnabled: prefs.getBool(_kLockscreenMedical) ?? false,
        disasterBatteryMode: prefs.getBool(_kDisasterBattery) ?? false,
        autoPilotMapEnabled: prefs.getBool(_kAutoPilotMap) ?? true,
        autoOpenFullscreenMap: prefs.getBool(_kAutoOpenFullscreen) ?? true,
        autoRubbleOnHeavyShake: prefs.getBool(_kAutoRubbleShake) ?? false,
        residenceFloorNote: prefs.getString(_kResidenceFloorNote) ?? '',
        lastGpsTimestampUtc: lastGpsMs != null
            ? DateTime.fromMillisecondsSinceEpoch(lastGpsMs, isUtc: true)
            : null,
        weatherSatelliteOverlay:
            WeatherSatelliteOverlay.fromKey(prefs.getString(_kWeatherOverlay)),
        familyRoomCode: prefs.getString(_kFamilyRoomCode) ?? '',
        autoBackgroundSmsEnabled: prefs.getBool(_kAutoBgSms) ?? false,
        autoConnectRegionCamera: prefs.getBool(_kAutoRegionCamera) ?? true,
        buildingProfile: building,
        familyCityNames: familyCities,
        emergencyContacts: contacts,
        medicalProfile: medical,
        checkedKitItems: checkedKit,
        kitExpiryDates: expiryDates,
        meetingPoints: meetings,
        feltJournal: journal,
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final contactsJson = json.encode(
        settings.emergencyContacts.map((c) => c.toJson()).toList(),
      );
      final medicalJson = json.encode(settings.medicalProfile.toJson());
      final buildingJson = json.encode(settings.buildingProfile.toJson());
      final expiryJson = json.encode(settings.kitExpiryDates);
      final meetingsJson = json.encode(
        settings.meetingPoints.map((m) => m.toJson()).toList(),
      );
      final journalJson = json.encode(
        settings.feltJournal.take(30).map((j) => j.toJson()).toList(),
      );

      await Future.wait([
        prefs.setString(_kProvider, settings.provider.apiKey),
        prefs.setDouble(_kMinMag, settings.minDisplayMagnitude),
        prefs.setDouble(_kAlarmThreshold, settings.alarmThreshold),
        prefs.setInt(_kRefreshSeconds, settings.refreshSeconds),
        prefs.setString(_kSelectedCity, settings.selectedCityName),
        prefs.setBool(_kUseGpsLocation, settings.useGpsLocation),
        if (settings.gpsLat != null)
          prefs.setDouble(_kGpsLat, settings.gpsLat!)
        else
          prefs.remove(_kGpsLat),
        if (settings.gpsLon != null)
          prefs.setDouble(_kGpsLon, settings.gpsLon!)
        else
          prefs.remove(_kGpsLon),
        prefs.setBool(_kSoundEnabled, settings.soundEnabled),
        prefs.setBool(_kVibrationEnabled, settings.vibrationEnabled),
        prefs.setBool(_kVoiceAlertEnabled, settings.voiceAlertEnabled),
        prefs.setBool(_kShowFaultLines, settings.showFaultLines),
        prefs.setBool(_kOnlyNearCity, settings.onlyNearCityAlarm),
        prefs.setDouble(_kAlarmRadiusKm, settings.alarmRadiusKm),
        prefs.setBool(_kBackgroundEnabled, settings.backgroundMonitorEnabled),
        prefs.setBool(_kNightGuardEnabled, settings.nightGuardEnabled),
        prefs.setDouble(_kNightGuardThresholdG, settings.nightGuardThresholdG),
        prefs.setBool(_kNightGuardChargingOnly, settings.nightGuardChargingOnly),
        prefs.setBool(_kNightProfileEnabled, settings.nightProfileEnabled),
        prefs.setInt(_kNightStartHour, settings.nightStartHour),
        prefs.setInt(_kNightEndHour, settings.nightEndHour),
        prefs.setDouble(_kNightAlarmThreshold, settings.nightAlarmThreshold),
        prefs.setBool(_kAutoEscapeFlashlight, settings.autoEscapeFlashlight),
        prefs.setBool(_kLockscreenMedical, settings.lockscreenMedicalCardEnabled),
        prefs.setBool(_kDisasterBattery, settings.disasterBatteryMode),
        prefs.setBool(_kAutoPilotMap, settings.autoPilotMapEnabled),
        prefs.setBool(_kAutoOpenFullscreen, settings.autoOpenFullscreenMap),
        prefs.setBool(_kAutoRubbleShake, settings.autoRubbleOnHeavyShake),
        prefs.setString(_kResidenceFloorNote, settings.residenceFloorNote),
        if (settings.lastGpsTimestampUtc != null)
          prefs.setInt(_kLastGpsMs, settings.lastGpsTimestampUtc!.millisecondsSinceEpoch)
        else
          prefs.remove(_kLastGpsMs),
        prefs.setString(_kWeatherOverlay, settings.weatherSatelliteOverlay.key),
        prefs.setString(_kFamilyRoomCode, settings.familyRoomCode),
        prefs.setBool(_kAutoBgSms, settings.autoBackgroundSmsEnabled),
        prefs.setBool(_kAutoRegionCamera, settings.autoConnectRegionCamera),
        prefs.setString(_kBuildingProfile, buildingJson),
        prefs.setStringList(_kFamilyCities, settings.familyCityNames),
        prefs.setString(_kEmergencyContacts, contactsJson),
        prefs.setString(_kMedicalProfile, medicalJson),
        prefs.setStringList(_kCheckedKitItems, settings.checkedKitItems),
        prefs.setString(_kKitExpiryDates, expiryJson),
        prefs.setString(_kMeetingPoints, meetingsJson),
        prefs.setString(_kFeltJournal, journalJson),
      ]);
    } catch (_) {}
  }
}
