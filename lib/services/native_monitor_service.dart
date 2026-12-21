import 'dart:async';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';

/// Yerel Android 7/24 deprem izleme servisi durumu.
class NativeMonitorStatus {
  final bool serviceRunning;
  final bool hasNotificationPermission;
  final bool batteryOptimizationIgnored;

  const NativeMonitorStatus({
    this.serviceRunning = false,
    this.hasNotificationPermission = true,
    this.batteryOptimizationIgnored = false,
  });
}

/// Android Kotlin EarthquakeMonitorService ve donanım sismografı ile haberleşir.
class NativeMonitorService {
  static const MethodChannel _channel = MethodChannel('com.simgereklam.deprem/monitor');
  static const EventChannel _seismographChannel = EventChannel('com.simgereklam.deprem/seismograph');

  Future<bool> syncConfig(AppSettings settings) async {
    final city = settings.selectedCity;
    try {
      final ok = await _channel.invokeMethod<bool>('syncConfig', {
        'backgroundEnabled': settings.backgroundMonitorEnabled,
        'provider': settings.provider.apiKey,
        'alarmThreshold': settings.alarmThreshold,
        'refreshSeconds': settings.refreshSeconds,
        'cityName': city.name,
        'cityLat': city.latitude,
        'cityLon': city.longitude,
        'soundEnabled': settings.soundEnabled,
        'vibrationEnabled': settings.vibrationEnabled,
        'onlyNearCity': settings.onlyNearCityAlarm,
        'alarmRadiusKm': settings.alarmRadiusKm,
        'nightGuardEnabled': settings.nightGuardEnabled,
        'nightGuardThresholdG': settings.nightGuardThresholdG,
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
