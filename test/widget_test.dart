import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:deprem_uyari_sistemi/main.dart';
import 'package:deprem_uyari_sistemi/models/app_settings.dart';
import 'package:deprem_uyari_sistemi/models/earthquake.dart';
import 'package:deprem_uyari_sistemi/models/turkish_cities.dart';
import 'package:deprem_uyari_sistemi/services/alarm_service.dart';
import 'package:deprem_uyari_sistemi/services/earthquake_service.dart';
import 'package:deprem_uyari_sistemi/services/family_mesh_service.dart';
import 'package:deprem_uyari_sistemi/services/native_monitor_service.dart';
import 'package:deprem_uyari_sistemi/services/settings_service.dart';
import 'package:deprem_uyari_sistemi/services/turkey_camera_service.dart';
import 'package:deprem_uyari_sistemi/services/weather_service.dart';
import 'package:deprem_uyari_sistemi/widgets/seismic_map_view.dart';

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
        steadyFlashlightActive: false,
        batteryLevel: 85,
      );

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> requestLocationPermission() async => true;

  @override
  Future<bool> requestBluetoothPermissions() async => true;

  @override
  Future<bool> startBleSosBroadcast({
    required String bloodType,
    required String label,
    String statusCode = 'SOS',
  }) async =>
      true;

  @override
  Future<void> broadcastBleLocalShake() async {}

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
  Future<bool> setSteadyFlashlight(bool enabled) async => true;

  @override
  Future<bool> updateLockscreenMedicalCard({
    required String title,
    required String body,
  }) async =>
      true;

  @override
  Future<void> clearLockscreenMedicalCard() async {}

  @override
  Future<int> getBatteryLevel() async => 85;

  @override
  Future<bool> openSmsComposer(List<String> phones, String message) async => true;

  @override
  Future<bool> openWhatsApp(String phone, String message) async => true;

  @override
  Future<bool> shareText(String message) async => true;

  @override
  Future<bool> openDialer(String phone) async => true;

  @override
  Future<bool> requestAudioPermission() async => true;

  @override
  Future<bool> startAcousticRescueListener() async => true;

  @override
  Future<void> stopAcousticRescueListener() async {}

  @override
  Stream<double> acousticTriggerStream() => const Stream<double>.empty();

  @override
  Stream<SeismographSample> seismographStream() => const Stream<SeismographSample>.empty();

  @override
  Stream<double> compassStream() => const Stream<double>.empty();

  @override
  Stream<String> panicStream() => const Stream<String>.empty();

  @override
  Future<void> playGeigerBeep() async {}

  @override
  Future<List<BlackboxEvent>> getBlackboxEvents() async => const [];

  @override
  Future<void> clearBlackboxEvents() async {}
}

void main() {
  testWidgets(
      'Anadolu Deprem Radarı v9.0 Otonom Kurtarma Butonsuz Harita, Göçük SOS Kokpiti, Akustik Dinleyici ve Türkçe verileri doğru gösterir',
      (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('servisnet.afad.gov.tr')) {
        final afadDirectBody = json.encode([
          {
            'eventID': '738524',
            'location': 'Muradiye (Van)',
            'neighborhood': 'Alkasnak',
            'province': 'Van',
            'latitude': '38.976',
            'longitude': '43.689',
            'depth': '12.7',
            'magnitude': '3.9',
            'date': '2026-12-22T07:06:14',
          },
        ]);
        return http.Response.bytes(
          utf8.encode(afadDirectBody),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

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
            {
              'id': '20261221_greece',
              'properties': {
                'mag': 5.4,
                'depth': 10.0,
                'lat': 35.20,
                'lon': 25.10,
                'flynn_region': 'CRETE, GREECE',
                'time': '2026-12-22T09:50:00Z',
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
            'date_time': '2026-12-22 10:01:26',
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
    expect(find.text('Alkasnak - Muradiye (Van)'), findsAtLeastNWidgets(2));
    // Yurt dışı (Yunanistan / Girit) depremi kesinlikle filtrelenir
    expect(find.text('CRETE, GREECE'), findsNothing);
    // Ana harita ekranında fazlalık buton/filtre çubuğu bulunmaz; yalnızca tek GÖÇÜK SOS düğmesi vardır
    expect(find.text('3D Canlı Yatay'), findsNothing);
    expect(find.text('Yakınım <150km'), findsNothing);
    expect(find.text('GÖÇÜK SOS'), findsOneWidget);

    // Tek tıkla Göçük Altı Otonom Kurtarma Kokpiti açılır ve 72s sinyal + Akustik Dinleyici + 112/122/168 görünür
    await tester.tap(find.text('GÖÇÜK SOS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('🆘 GÖÇÜK ALTI KURTARMA KOKPİTİ'), findsOneWidget);
    expect(find.text('"Sesimi Duyan Var mı?" Akustik Dinleyici'), findsOneWidget);
    expect(find.text('112'), findsOneWidget);
    expect(find.text('122'), findsOneWidget);
    expect(find.text('168'), findsOneWidget);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Acil & SOS sekmesinde v10.0 Aile Ağı, Türkiye Canlı Bölge Kameraları, Sesli İlk Yardım, BLE SOS ve Meteoroloji Uydusu görünür
    await tester.tap(find.text('Acil & SOS'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('GÜVENDEYİM (SMS)'), findsOneWidget);
    expect(find.text('🆘 GÖÇÜK ALTINDAYIM — OTONOM KURTARMA KOKPİTİ'), findsOneWidget);
    expect(find.text('30 sn İyi misin?'), findsOneWidget);

    await tester.drag(find.text('30 sn İyi misin?'), const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('KAÇIŞ FENERİ'), findsOneWidget);
    expect(find.text('Otomatik Aile & Tanıdık Bildirim Ağı'), findsOneWidget);

    await tester.drag(find.text('Otomatik Aile & Tanıdık Bildirim Ağı'), const Offset(0, -480));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Türkiye Canlı Deprem Bölgesi Kameraları'), findsOneWidget);
    expect(find.text('Van Canlı'), findsOneWidget);

    await tester.drag(find.text('Türkiye Canlı Deprem Bölgesi Kameraları'), const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('İnternetsiz Sesli İlk Yardım & Hayatta Kalma Koçu'), findsOneWidget);
    expect(find.text('SOS YAYINI AÇ'), findsOneWidget);

    await tester.drag(find.text('SOS YAYINI AÇ'), const Offset(0, -560));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Canlı Meteoroloji Uydusu & Uzay Hava Durumu'), findsOneWidget);
    expect(find.text('Aile Buluşma Noktası Planı'), findsOneWidget);

    // Ayarlar sekmesinde Otonom Harita, Otomatik Enkaz Kontrolü, Bölge Kamerası ve 72s Afet Pil Modu görünür
    await tester.tap(find.text('Ayarlar'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Akıllı Gece / Gündüz Nöbet Profili'), findsOneWidget);
    await tester.drag(find.text('Akıllı Gece / Gündüz Nöbet Profili'), const Offset(0, -460));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('72 Saatlik Afet Pil Tasarrufu Modu'), findsOneWidget);
    expect(find.text('Otonom Butonsuz Canlı Harita Modu'), findsOneWidget);
    expect(find.text('İlk Açılışta Tam Ekran Canlı Harita'), findsOneWidget);
    expect(find.text('Şiddetli Sarsıntıda Otomatik Enkaz Kontrolü'), findsOneWidget);
    expect(find.text('Deprem Sinyalinde Bölge Canlı Kamerasına Otomatik Bağlan'), findsOneWidget);
  });

  test('TurkeyCameraService Van depremi için reklamsız en yakın doğrudan resmi kameraları seçer', () {
    final cams = TurkeyCameraService.findCamerasForLocation(
      38.9850,
      43.7600,
      titleHint: 'MURADİYE (VAN)',
    );
    expect(cams.length, greaterThanOrEqualTo(5));
    expect(cams.first.cityName, 'Erzurum');
    expect(cams.first.isDirectPlayer, isTrue);
    expect(cams.first.url.contains('yayin.tr/oynatici/'), isTrue);
    expect(cams.any((c) => c.url.contains('canlimobese.com')), isFalse);
  });

  test('FamilyMeshService Türkçe aile kodunu temiz ve güvenli ntfy kanal adına çevirir', () {
    expect(
      FamilyMeshService.buildTopicName('Şahin-İzmir 2026'),
      'anadolu-deprem-v10-sahinizmir2026',
    );
    expect(FamilyMeshService.buildTopicName('ab'), isEmpty);
  });

  testWidgets('SeismicMapView enableNetworkTiles=true ile TileLayer/WMS/Radar katmanlarını hatasız kurar', (tester) async {
    for (final style in SeismicMapStyle.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 400,
              child: SeismicMapView(
                mapController: MapController(),
                earthquakes: [
                  Earthquake(
                    id: 'van_1',
                    title: 'MURADİYE (VAN)',
                    magnitude: 3.4,
                    depthKm: 7.2,
                    latitude: 38.985,
                    longitude: 43.760,
                    dateTime: DateTime.now().toUtc(),
                    provider: 'kandilli',
                  ),
                ],
                selectedCity: TurkishCities.findByName('Van'),
                animationValue: 0.4,
                mapStyle: style,
                showFaultLines: true,
                alarmThreshold: 4.5,
                enableNetworkTiles: true,
                weatherOverlay: WeatherSatelliteOverlay.both,
                liveRadarTileTemplate: 'https://tilecache.rainviewer.com/v2/radar/1/256/{z}/{x}/{y}/2/1_1.png',
                onStyleChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  test('Ele alma yanlış alarm koruması varsayılan ayarları güvenlidir', () {
    const defaults = AppSettings();
    expect(defaults.nightGuardChargingOnly, isTrue);
    expect(defaults.nightGuardThresholdG, greaterThanOrEqualTo(0.35));
    expect(defaults.autoRubbleOnHeavyShake, isFalse);

    const pickupSample = SeismographSample(
      gForce: 0.72,
      verticalG: 0.65,
      staLtaRatio: 5.0,
      isStationary: false,
      isRotating: true,
      oscillationCount: 1,
    );
    expect(pickupSample.isRotating, isTrue);
    expect(pickupSample.oscillationCount, lessThan(4));
  });

  test('Varsayılan bildirim filtresi yalnızca İstanbul ve hissedilir büyük depremleri geçirir', () {
    const defaults = AppSettings();
    expect(defaults.selectedCityName, 'İstanbul');
    expect(defaults.onlyNearCityAlarm, isTrue);
    expect(defaults.alarmRadiusKm, 150.0);

    final istanbul = TurkishCities.findByName('İstanbul');
    final marmaraQuake = Earthquake(
      id: 'marmara_1',
      title: 'MARMARA DENİZİ (SİLİVRİ)',
      magnitude: 4.5,
      depthKm: 10.0,
      latitude: 40.82,
      longitude: 28.25,
      dateTime: DateTime.now().toUtc(),
      provider: 'afad',
    );
    final boluMajorQuake = Earthquake(
      id: 'bolu_major',
      title: 'DÜZCE - BOLU',
      magnitude: 6.0,
      depthKm: 10.0,
      latitude: 40.84,
      longitude: 31.15,
      dateTime: DateTime.now().toUtc(),
      provider: 'afad',
    );
    final vanQuake = Earthquake(
      id: 'van_far',
      title: 'MURADİYE (VAN)',
      magnitude: 4.8,
      depthKm: 10.0,
      latitude: 38.98,
      longitude: 43.76,
      dateTime: DateTime.now().toUtc(),
      provider: 'afad',
    );
    final izmirModerate = Earthquake(
      id: 'izmir_mod',
      title: 'SEFERİHİSAR (İZMİR)',
      magnitude: 4.6,
      depthKm: 10.0,
      latitude: 38.19,
      longitude: 26.83,
      dateTime: DateTime.now().toUtc(),
      provider: 'afad',
    );

    expect(
      marmaraQuake.affectsLocation(istanbul.latitude, istanbul.longitude, radiusKm: 150.0),
      isTrue,
    );
    expect(
      boluMajorQuake.affectsLocation(istanbul.latitude, istanbul.longitude, radiusKm: 150.0),
      isTrue,
    );
    expect(
      vanQuake.affectsLocation(istanbul.latitude, istanbul.longitude, radiusKm: 150.0),
      isFalse,
    );
    expect(
      izmirModerate.affectsLocation(istanbul.latitude, istanbul.longitude, radiusKm: 150.0),
      isFalse,
    );
  });
}
