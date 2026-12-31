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
  final bool hasBluetoothPermission;
  final bool bluetoothEnabled;
  final bool bleBroadcasting;
  final bool bleScanning;
  final bool sosFlashlightActive;
  final bool steadyFlashlightActive;
  final bool hasAudioPermission;
  final bool hasSmsPermission;
  final bool acousticListenerActive;
  final int batteryLevel;

  const NativeMonitorStatus({
    this.serviceRunning = false,
    this.hasNotificationPermission = true,
    this.batteryOptimizationIgnored = false,
    this.hasLocationPermission = false,
    this.hasBluetoothPermission = false,
    this.bluetoothEnabled = false,
    this.bleBroadcasting = false,
    this.bleScanning = false,
    this.sosFlashlightActive = false,
    this.steadyFlashlightActive = false,
    this.hasAudioPermission = false,
    this.hasSmsPermission = false,
    this.acousticListenerActive = false,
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

/// Donanım ivmeölçer STA/LTA canlı örneği.
class SeismographSample {
  final double gForce;
  final double verticalG;
  final double staLtaRatio;
  final bool isStationary;
  final bool isRotating;
  final int oscillationCount;

  const SeismographSample({
    required this.gForce,
    this.verticalG = 0.0,
    this.staLtaRatio = 1.0,
    this.isStationary = false,
    this.isRotating = false,
    this.oscillationCount = 0,
  });
}

/// Çevrede tespit edilen çevrimdışı Bluetooth BLE SOS / Mini Mesh Durum sinyali.
class BleSosBeacon {
  final String id;
  final String label;
  final int battery;
  final String bloodType;
  final String statusCode;
  final int rssi;
  final double distanceMeters;

  const BleSosBeacon({
    required this.id,
    required this.label,
    required this.battery,
    required this.bloodType,
    this.statusCode = 'SOS',
    required this.rssi,
    required this.distanceMeters,
  });

  String get statusLabelTr {
    switch (statusCode.toUpperCase()) {
      case 'OK':
        return 'İYİYİM';
      case 'INJ':
        return 'YARALIYIM';
      case 'GRP':
        return '2+ KİŞİ VARIZ';
      case 'MED':
        return 'SU / İLAÇ LAZIM';
      case 'QK':
        return '⚡ YEREL SARSINTI!';
      case 'SOS':
      default:
        return 'ACİL SOS';
    }
  }
}

/// Sismik Kara Kutu tarafından kaydedilen gerçek yerel sarsıntı (PGA) olayı.
class BlackboxEvent {
  final DateTime timestamp;
  final double peakG;
  final double pgaCmS2;
  final double durationSec;
  final String mmi;

  const BlackboxEvent({
    required this.timestamp,
    required this.peakG,
    required this.pgaCmS2,
    required this.durationSec,
    required this.mmi,
  });

  static BlackboxEvent? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final ms = (raw['timestampMs'] as num?)?.toInt();
    final peakG = (raw['peakG'] as num?)?.toDouble();
    final pga = (raw['pgaCmS2'] as num?)?.toDouble();
    final dur = (raw['durationSec'] as num?)?.toDouble();
    if (ms == null || peakG == null || dur == null) return null;
    return BlackboxEvent(
      timestamp: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      peakG: peakG,
      pgaCmS2: pga ?? (peakG * 980.665),
      durationSec: dur,
      mmi: (raw['mmi'] ?? 'MMI V').toString(),
    );
  }
}

/// Android Kotlin EarthquakeMonitorService, 7/24 WebSocket, STA/LTA, BLE Mesh, Pusula, Panik Tuşu ve Kara Kutu köprüsü.
class NativeMonitorService {
  static const MethodChannel _channel = MethodChannel('com.simgereklam.deprem/monitor');
  static const EventChannel _seismographChannel = EventChannel('com.simgereklam.deprem/seismograph');
  static const EventChannel _compassChannel = EventChannel('com.simgereklam.deprem/compass');
  static const EventChannel _panicChannel = EventChannel('com.simgereklam.deprem/panic');
  static const EventChannel _acousticChannel = EventChannel('com.simgereklam.deprem/acoustic');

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
        'refreshSeconds': settings.effectiveRefreshSeconds,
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
        'nightGuardChargingOnly': settings.nightGuardChargingOnly,
        'nightProfileEnabled': settings.nightProfileEnabled,
        'nightStartHour': settings.nightStartHour,
        'nightEndHour': settings.nightEndHour,
        'nightAlarmThreshold': settings.nightAlarmThreshold,
        'autoEscapeFlashlight': settings.autoEscapeFlashlight,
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
        hasBluetoothPermission: map['hasBluetoothPermission'] == true,
        bluetoothEnabled: map['bluetoothEnabled'] == true,
        bleBroadcasting: map['bleBroadcasting'] == true,
        bleScanning: map['bleScanning'] == true,
        sosFlashlightActive: map['sosFlashlightActive'] == true,
        steadyFlashlightActive: map['steadyFlashlightActive'] == true,
        hasAudioPermission: map['hasAudioPermission'] == true,
        hasSmsPermission: map['hasSmsPermission'] == true,
        acousticListenerActive: map['acousticListenerActive'] == true,
        batteryLevel: (map['batteryLevel'] as num?)?.toInt() ?? -1,
      );
    } catch (_) {
      return const NativeMonitorStatus();
    }
  }

  Future<bool> setSteadyFlashlight(bool enabled) async {
    try {
      final ok = await _channel.invokeMethod<bool>('setSteadyFlashlight', {'enabled': enabled});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateLockscreenMedicalCard({
    required String title,
    required String body,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('updateLockscreenMedicalCard', {
        'title': title,
        'body': body,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearLockscreenMedicalCard() async {
    try {
      await _channel.invokeMethod<void>('clearLockscreenMedicalCard');
    } catch (_) {}
  }

  Future<void> broadcastBleLocalShake() async {
    try {
      await _channel.invokeMethod<void>('broadcastBleLocalShake');
    } catch (_) {}
  }

  Future<void> playGeigerBeep() async {
    try {
      await _channel.invokeMethod<void>('playGeigerBeep');
    } catch (_) {}
  }

  Future<List<BlackboxEvent>> getBlackboxEvents() async {
    try {
      final raw = await _channel.invokeMethod<String>('getBlackboxEvents');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = json.decode(raw);
      if (decoded is! List) return const [];
      final out = <BlackboxEvent>[];
      for (final item in decoded) {
        final ev = BlackboxEvent.tryFromJson(item);
        if (ev != null) out.add(ev);
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<void> clearBlackboxEvents() async {
    try {
      await _channel.invokeMethod<void>('clearBlackboxEvents');
    } catch (_) {}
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

  Future<bool> requestBluetoothPermissions() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestBluetoothPermissions');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startBleSosBroadcast({
    required String bloodType,
    required String label,
    String statusCode = 'SOS',
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('startBleSosBroadcast', {
        'bloodType': bloodType,
        'label': label,
        'statusCode': statusCode,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopBleSosBroadcast() async {
    try {
      await _channel.invokeMethod<void>('stopBleSosBroadcast');
    } catch (_) {}
  }

  Future<bool> startBleSosScan() async {
    try {
      final ok = await _channel.invokeMethod<bool>('startBleSosScan');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopBleSosScan() async {
    try {
      await _channel.invokeMethod<void>('stopBleSosScan');
    } catch (_) {}
  }

  Future<List<BleSosBeacon>> getBleSosBeacons() async {
    try {
      final rawList = await _channel.invokeListMethod<dynamic>('getBleSosBeacons');
      if (rawList == null) return const [];
      final out = <BleSosBeacon>[];
      for (final item in rawList) {
        if (item is Map) {
          out.add(
            BleSosBeacon(
              id: (item['id'] ?? '').toString(),
              label: (item['label'] ?? 'Enkaz SOS').toString(),
              battery: (item['battery'] as num?)?.toInt() ?? -1,
              bloodType: (item['bloodType'] ?? '-').toString(),
              statusCode: (item['statusCode'] ?? 'SOS').toString(),
              rssi: (item['rssi'] as num?)?.toInt() ?? -90,
              distanceMeters: (item['distanceMeters'] as num?)?.toDouble() ?? 10.0,
            ),
          );
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<void> updateHomeWidget({
    required String title,
    required double magnitude,
    required String meta,
  }) async {
    try {
      await _channel.invokeMethod<void>('updateHomeWidget', {
        'title': title,
        'mag': magnitude,
        'meta': meta,
      });
    } catch (_) {}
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

  Future<bool> openDialer(String phone) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openDialer', {'phone': phone});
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

  Future<bool> openLiveCamera(String payloadJson) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openLiveCamera', {
        'payloadJson': payloadJson,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestSmsPermission() async {
    try {
      final ok = await _channel.invokeMethod<bool>('requestSmsPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendDirectEmergencySms(List<String> phones, String message) async {
    try {
      final ok = await _channel.invokeMethod<bool>('sendDirectEmergencySms', {
        'phones': phones,
        'message': message,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<double?> getBarometerHpa() async {
    try {
      final v = await _channel.invokeMethod<num>('getBarometerHpa');
      return v?.toDouble();
    } catch (_) {
      return null;
    }
  }

  Stream<SeismographSample> seismographStream() {
    try {
      return _seismographChannel.receiveBroadcastStream().map((event) {
        if (event is Map) {
          return SeismographSample(
            gForce: (event['g'] as num?)?.toDouble() ?? 0.0,
            verticalG: (event['verticalG'] as num?)?.toDouble() ?? 0.0,
            staLtaRatio: (event['staLta'] as num?)?.toDouble() ?? 1.0,
            isStationary: event['stationary'] == true,
            isRotating: event['rotating'] == true,
            oscillationCount: (event['oscillations'] as num?)?.toInt() ?? 0,
          );
        }
        if (event is num) return SeismographSample(gForce: event.toDouble());
        return SeismographSample(gForce: double.tryParse(event.toString()) ?? 0.0);
      });
    } catch (_) {
      return const Stream<SeismographSample>.empty();
    }
  }

  Stream<double> compassStream() {
    try {
      return _compassChannel.receiveBroadcastStream().map((event) {
        if (event is num) return event.toDouble();
        return double.tryParse(event.toString()) ?? 0.0;
      });
    } catch (_) {
      return const Stream<double>.empty();
    }
  }

  Stream<String> panicStream() {
    try {
      return _panicChannel.receiveBroadcastStream().map((event) => event.toString());
    } catch (_) {
      return const Stream<String>.empty();
    }
  }

  Future<bool> requestAudioPermission() async {
    try {
      final ok = await _channel.invokeMethod<bool>('requestAudioPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startAcousticRescueListener() async {
    try {
      final ok = await _channel.invokeMethod<bool>('startAcousticRescueListener');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopAcousticRescueListener() async {
    try {
      await _channel.invokeMethod<void>('stopAcousticRescueListener');
    } catch (_) {}
  }

  Stream<double> acousticTriggerStream() {
    try {
      return _acousticChannel.receiveBroadcastStream().map((event) {
        if (event is num) return event.toDouble();
        return double.tryParse(event.toString()) ?? 75.0;
      });
    } catch (_) {
      return const Stream<double>.empty();
    }
  }
}
