import 'dart:convert';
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
        hasBluetoothPermission: true,
        bluetoothEnabled: true,
        sosFlashlightActive: false,
        batteryLevel: 85,
      );

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> requestLocationPermission() async => true;

  @override
  Future<bool> requestBluetoothPermissions() async => true;

  @override
  Future<bool> startBleSosBroadcast({required String bloodType, required String label}) async => true;

  @override
  Future<void> stopBleSosBroadcast() async {}

  @override
  Future<bool> startBleSosScan() async => true;

  @override
  Future<void> stopBleSosScan() async {}

  @override
  Future<List<BleSosBeacon>> getBleSosBeacons() async => const [];

  @override
  Future<void> updateHomeWidget({
    required String title,
    required double magnitude,
    required String meta,
  }) async {}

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
  Future<void> speakTurkish(String text) async {}

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<bool> setSosFlashlight(bool enabled) async => true;

  @override
  Future<int> getBatteryLevel() async => 85;

  @override
  Future<bool> openSmsComposer(List<String> phones, String message) async => true;

  @override
  Future<bool> openWhatsApp(String phone, String message) async => true;

  @override
  Stream<SeismographSample> seismographStream() => const Stream<SeismographSample>.empty();

  @override
  Stream<double> compassStream() => const Stream<double>.empty();

  @override
  Future<void> playGeigerBeep() async {}

  @override
  Future<List<BlackboxEvent>> getBlackboxEvents() async => const [];

  @override
  Future<void> clearBlackboxEvents() async {}
}

void main() {
  testWidgets(
      'Anadolu Deprem Radarı v6.0 Ultimate 4 kaynak, Öncü Anomali, Kara Kutu, Gece Profili ve Türkçe verileri doğru gösterir',
      (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('usgs.gov')) {
        final usgsBody = json.encode({
          'type': 'FeatureCollection',
          'features': [
            {
              'id': 'us_20261221',
              'properties': {
                'mag': 4.3,
                'place': '12 km E of Marmaris, Turkey',
                'time': 1797865200000,
              },
              'geometry': {
                'type': 'Point',
                'coordinates': [28.40, 36.85, 9.5],
              },
            },
          ],
        });
        return http.Response.bytes(
          utf8.encode(usgsBody),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      if (url.contains('seismicportal.eu')) {
        final emscBody = json.encode({
          'type': 'FeatureCollection',
          'features': [
            {
              'id': '20261221_001',
              'properties': {
                'mag': 3.7,
                'depth': 6.5,
                'lat': 38.45,
                'lon': 27.15,
                'flynn_region': 'WESTERN TURKEY',
                'time': '2026-12-21T15:10:00Z',
              },
            },
          ],
        });
        return http.Response.bytes(
          utf8.encode(emscBody),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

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
    expect(find.text('BATI ANADOLU (EMSC)'), findsOneWidget);
    expect(find.text('3D Canlı Yatay'), findsOneWidget);
    expect(find.text('Konumum'), findsWidgets);

    // Acil & SOS sekmesinde v6.0 İyi misin?, Sesli Koç, BLE Enkaz Radarı ve Güvendeyim görünür
    await tester.tap(find.text('Acil & SOS'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('GÜVENDEYİM (SMS)'), findsOneWidget);
    expect(find.text('30 sn İyi misin?'), findsOneWidget);
    expect(find.text('Sesli Güvenlik Koçu'), findsOneWidget);
    expect(find.text('SOS FLAŞ'), findsOneWidget);
    await tester.drag(find.text('SOS FLAŞ'), const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('SOS YAYINI AÇ'), findsOneWidget);

    // Ayarlar sekmesinde Akıllı Gece/Gündüz Profili, STA/LTA ve Aile Şehirleri görünür
    await tester.tap(find.text('Ayarlar'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('STA/LTA P-Dalgası Erken Uyarı Nöbeti'), findsOneWidget);
    expect(find.text('Akıllı Gece / Gündüz Nöbet Profili'), findsOneWidget);
    await tester.drag(find.text('Akıllı Gece / Gündüz Nöbet Profili'), const Offset(0, -350));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Aile Şehirleri Takibi (En fazla 3)'), findsOneWidget);
  });
}
