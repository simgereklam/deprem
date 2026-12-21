import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';

/// Yerel Android 7/24 deprem izleme servisi durumu.
class NativeMonitorStatus {
  final bool serviceRunning;
  final bool hasNotificationPermission;
  final bool batteryOptimizationIgnored;
  final bool hasLocationPermission;
  final bool sosFlashlightActive;
  final int batteryLevel;

  const NativeMonitorStatus({
    this.serviceRunning = false,
    this.hasNotificationPermission = true,
    this.batteryOptimizationIgnored = false,
    this.hasLocationPermission = false,
    this.sosFlashlightActive = false,
    this.batteryLevel = -1,
  });
}

/// Cihazdan alınan canlı GPS konumu.
class NativeGpsFix {
  final double latitude;
  final double longitude;
  final double accuracyMeters;

  const NativeGpsFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
  });
}

/// Android Kotlin EarthquakeMonitorService, canlı GPS, TTS, SOS Flaş ve SMS köprüsü.
class NativeMonitorService {
  static const MethodChannel _channel = MethodChannel('com.simgereklam.deprem/monitor');
  static const EventChannel _seismographChannel = EventChannel('com.simgereklam.deprem/seismograph');

  Future<bool> syncConfig(AppSettings settings) async {
    final familyCitiesJson = json.encode(
      settings.familyCities
          .map((c) => {'name': c.name, 'lat': c.latitude, 'lon': c.longitude})
          .toList(),
    );
    try {
      final ok = await _channel.invokeMethod<bool>('syncConfig', {
        'backgroundEnabled': settings.backgroundMonitorEnabled,
        'provider': settings.provider.apiKey,
        'alarmThreshold': settings.alarmThreshold,
        'refreshSeconds': settings.refreshSeconds,
        'cityName': settings.effectiveLocationLabel,
        'cityLat': settings.effectiveLatitude,
        'cityLon': settings.effectiveLongitude,
        'soundEnabled': settings.soundEnabled,
        'vibrationEnabled': settings.vibrationEnabled,
        'voiceAlertEnabled': settings.voiceAlertEnabled,
        'onlyNearCity': settings.onlyNearCityAlarm,
        'alarmRadiusKm': settings.alarmRadiusKm,
        'nightGuardEnabled': settings.nightGuardEnabled,
        'nightGuardThresholdG': settings.nightGuardThresholdG,
        'familyCitiesJson': familyCitiesJson,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<NativeMonitorStatus> getStatus() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getStatus');
      if (map == null) return const NativeMonitorStatus();
      return NativeMonitorStatus(
        serviceRunning: map['serviceRunning'] == true,
        hasNotificationPermission: map['hasNotificationPermission'] != false,
        batteryOptimizationIgnored: map['batteryOptimizationIgnored'] == true,
        hasLocationPermission: map['hasLocationPermission'] == true,
        sosFlashlightActive: map['sosFlashlightActive'] == true,
        batteryLevel: (map['batteryLevel'] as num?)?.toInt() ?? -1,
      );
    } catch (_) {
      return const NativeMonitorStatus();
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestNotificationPermission');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestLocationPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestLocationPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<NativeGpsFix?> getCurrentLocation() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getCurrentLocation');
      if (map == null) return null;
      final lat = (map['lat'] as num?)?.toDouble();
      final lon = (map['lon'] as num?)?.toDouble();
      final acc = (map['accuracy'] as num?)?.toDouble() ?? 0.0;
      if (lat == null || lon == null) return null;
      return NativeGpsFix(latitude: lat, longitude: lon, accuracyMeters: acc);
    } catch (_) {
      return null;
    }
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    try {
      await _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');
    } catch (_) {}
  }

  Future<bool> triggerNativeTestAlarm() async {
    try {
      final ok = await _channel.invokeMethod<bool>('triggerNativeTestAlarm');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopNativeAlarm() async {
    try {
      await _channel.invokeMethod<void>('stopNativeAlarm');
    } catch (_) {}
  }

  Future<void> speakTurkish(String text) async {
    try {
      await _channel.invokeMethod<void>('speakTurkish', {'text': text});
    } catch (_) {}
  }

  Future<void> stopSpeaking() async {
    try {
      await _channel.invokeMethod<void>('stopSpeaking');
    } catch (_) {}
  }

  Future<bool> setSosFlashlight(bool enabled) async {
    try {
      final ok = await _channel.invokeMethod<bool>('setSosFlashlight', {'enabled': enabled});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<int> getBatteryLevel() async {
    try {
      final level = await _channel.invokeMethod<int>('getBatteryLevel');
      return level ?? -1;
    } catch (_) {
      return -1;
    }
  }

  Future<bool> openSmsComposer(List<String> phones, String message) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openSmsComposer', {
        'phones': phones,
        'message': message,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openWhatsApp(String phone, String message) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openWhatsApp', {
        'phone': phone,
        'message': message,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shareText(String message) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', {'message': message});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> open3DMap(String payloadJson) async {
    try {
      final ok = await _channel.invokeMethod<bool>('open3DMap', {
        'payloadJson': payloadJson,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Stream<double> seismographStream() {
    try {
      return _seismographChannel.receiveBroadcastStream().map((event) {
        if (event is num) return event.toDouble();
        return double.tryParse(event.toString()) ?? 0.0;
      });
    } catch (_) {
      return const Stream<double>.empty();
    }
  }
}
