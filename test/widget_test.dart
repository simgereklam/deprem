import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:deprem_uyari_sistemi/main.dart';
import 'package:deprem_uyari_sistemi/models/app_settings.dart';
import 'package:deprem_uyari_sistemi/services/alarm_service.dart';
import 'package:deprem_uyari_sistemi/services/earthquake_service.dart';
import 'package:deprem_uyari_sistemi/services/native_monitor_service.dart';
import 'package:deprem_uyari_sistemi/services/settings_service.dart';

class _FakeSettingsService extends SettingsService {
  AppSettings _stored = const AppSettings();

  @override
  Future<AppSettings> load() async => _stored;

  @override
  Future<void> save(AppSettings settings) async {
    _stored = settings;
  }
}

class _NoopAlarmService extends AlarmService {
  @override
  Future<void> startSiren({bool playSound = true, bool vibrate = true}) async {}

  @override
  Future<void> stopSiren() async {}

  @override
  Future<void> startWhistle() async {}

  @override
  Future<void> stopWhistle() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeNativeMonitorService extends NativeMonitorService {
  @override
  Future<bool> syncConfig(AppSettings settings) async => true;

  @override
  Future<NativeMonitorStatus> getStatus() async => const NativeMonitorStatus(
        serviceRunning: true,
        hasNotificationPermission: true,
        batteryOptimizationIgnored: true,
        hasLocationPermission: true,
      );

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> requestLocationPermission() async => true;

  @override
  Future<NativeGpsFix?> getCurrentLocation() async => const NativeGpsFix(
        latitude: 41.0082,
        longitude: 28.9784,
        accuracyMeters: 12.0,
      );

  @override
  Future<void> requestIgnoreBatteryOptimizations() async {}

  @override
  Future<bool> triggerNativeTestAlarm() async => true;

  @override
  Future<void> stopNativeAlarm() async {}

  @override
  Stream<double> seismographStream() => const Stream<double>.empty();
}

void main() {
  testWidgets('Anadolu Deprem Radarı 7/24 koruma, canlı GPS ve Türkçe verileri doğru gösterir',
      (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      final body = json.encode({
        'status': true,
        'result': [
          {
            'earthquake_id': 'eq-1',
            'provider': 'kandilli',
            'title': 'Sındırgı (Balıkesir)',
            'mag': 4.1,
            'depth': 8.2,
            'geojson': {
              'coordinates': [28.18, 39.24],
            },
            'date_time': '2026-12-21 14:01:26',
          },
        ],
      });
      return http.Response.bytes(
        utf8.encode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final service = EarthquakeService(client: mockClient);

    await tester.pumpWidget(
      DepremAnadoluPro(
        earthquakeService: service,
        settingsService: _FakeSettingsService(),
        alarmService: _NoopAlarmService(),
        nativeMonitorService: _FakeNativeMonitorService(),
        enableNetworkTiles: false,
      ),
    );

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('ANADOLU RADAR'), findsOneWidget);
    expect(find.text('Sındırgı (Balıkesir)'), findsOneWidget);
    expect(find.text('4.1'), findsAtLeastNWidgets(1));
    expect(find.text('3D Canlı Yatay'), findsOneWidget);
    expect(find.text('Konumum'), findsWidgets);

    // Deprem kartına dokununca detay sayfası ve 3D canlı harita butonu açılır
    await tester.tap(find.text('Sındırgı (Balıkesir)'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tahmini P / S Dalgası'), findsOneWidget);
    expect(find.text('3D CANLI HARİTADA GÖSTER (BİNA + UYDU)'), findsOneWidget);
    Navigator.of(tester.element(find.text('Tahmini P / S Dalgası'))).pop();
    await tester.pump(const Duration(milliseconds: 300));

    // Acil Durum sekmesinde 7/24 koruma ve donanım sismografı görünür
    await tester.tap(find.text('Acil Durum'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('7/24 Arka Plan Koruması Aktif'), findsOneWidget);
    expect(find.text('Canlı Donanım Sismografı'), findsOneWidget);

    // Ayarlar sekmesine geçiş
    await tester.tap(find.text('Ayarlar'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('7/24 Arka Plan Deprem İzleme'), findsOneWidget);
  });
}
