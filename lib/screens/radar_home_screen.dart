import 'dart:async';
import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/app_settings.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../services/alarm_service.dart';
import '../services/earthquake_service.dart';
import '../services/emsc_websocket_service.dart';
import '../services/family_mesh_service.dart';
import '../services/native_monitor_service.dart';
import '../services/settings_service.dart';
import '../services/shelter_service.dart';
import '../services/turkey_camera_service.dart';
import '../services/weather_service.dart';
import '../theme/radar_theme.dart';
import '../widgets/earthquake_detail_sheet.dart';
import '../widgets/seismic_map_view.dart';
import '../widgets/source_telemetry_bar.dart';
import 'earthquake_drill_screen.dart';
import 'emergency_alert_screen.dart';
import 'emergency_tools_tab.dart';
import 'fullscreen_map_screen.dart';
import 'rubble_sos_screen.dart';
import 'safety_checkin_screen.dart';
import 'settings_tab.dart';

/// Anadolu Deprem Radarı v10.0 — Erken Uyarı, Canlı Meteoroloji Uyduları, Türkiye Otomatik Bölge Kameraları ve Otonom Aile Ağı.
class RadarHomeScreen extends StatefulWidget {
  final EarthquakeService? earthquakeService;
  final SettingsService? settingsService;
  final AlarmService? alarmService;
  final NativeMonitorService? nativeMonitorService;
  final ShelterService? shelterService;
  final WeatherService? weatherService;
  final FamilyMeshService? familyMeshService;
  final bool enableNetworkTiles;

  const RadarHomeScreen({
    super.key,
    this.earthquakeService,
    this.settingsService,
    this.alarmService,
    this.nativeMonitorService,
    this.shelterService,
    this.weatherService,
    this.familyMeshService,
    this.enableNetworkTiles = true,
  });

  @override
  State<RadarHomeScreen> createState() => _RadarHomeScreenState();
}

class _RadarHomeScreenState extends State<RadarHomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final EarthquakeService _earthquakeService;
  late final SettingsService _settingsService;
  late final AlarmService _alarmService;
  late final NativeMonitorService _nativeMonitor;
  late final ShelterService _shelterService;
  late final WeatherService _weatherService;
  late final FamilyMeshService _familyMeshService;
  EmscWebSocketService? _emscWs;
  late final bool _ownsEarthquakeService;
  late final bool _ownsAlarmService;
  late final bool _ownsShelterService;
  late final bool _ownsWeatherService;
  late final bool _ownsFamilyMeshService;

  late final AnimationController _radarController;
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  AppSettings _settings = const AppSettings();
  NativeMonitorStatus _monitorStatus = const NativeMonitorStatus();
  List<Earthquake> _allEarthquakes = [];
  List<ShelterPoint> _nearbyShelters = [];
  OutdoorWeather? _outdoorWeather;
  double? _hardwareBarometerHpa;
  bool _isLoadingWeather = false;
  List<FamilyMeshAlert> _familyAlerts = const [];
  bool _isLoadingFamily = false;
  final Set<String> _seenFamilyAlertIds = <String>{};
  bool _seededFamilyAlerts = false;
  Timer? _familyPollTimer;
  List<BlackboxEvent> _blackboxEvents = const [];
  List<SourceLatency> _sourceTelemetry = const [];
  bool _isLoadingShelters = false;
  EarthquakeProvider _activeProvider = EarthquakeProvider.allFast;
  bool _wsConnected = false;
  DateTime? _lastUpdatedUtc;
  String? _errorMessage;
  bool _isInitialLoading = true;
  bool _isRefreshing = false;

  SeismicMapStyle _mapStyle = SeismicMapStyle.satellite;
  Earthquake? _focusedEarthquake;

  int _selectedTab = 0;
  String _searchQuery = '';
  String _regionFilter = 'Tümü';
  bool _isWhistlePlaying = false;
  bool _isSosFlashActive = false;
  bool _isSteadyFlashlightActive = false;
  bool _isBleBroadcasting = false;
  bool _isBleScanning = false;
  bool _geigerBeepEnabled = true;
  String _bleStatusCode = 'SOS';
  List<BleSosBeacon> _bleBeacons = const [];
  Timer? _blePollTimer;
  Timer? _geigerTimer;
  bool _alertDialogOpen = false;
  bool _rubbleCockpitOpen = false;
  bool _safetyCheckinOpen = false;
  bool _hasAutoOpenedFullscreen = false;
  int _heavyShakeStreak = 0;
  DateTime? _lastHeavyShakeTriggerUtc;

  // Canlı STA/LTA donanım sismografı, manyetik pusula & 5× ses tuşu panik akışı
  final List<double> _seismographSamples = List<double>.filled(60, 0.0, growable: true);
  double _currentG = 0.0;
  double _staLtaRatio = 1.0;
  bool _isStationary = false;
  double _compassHeading = 0.0;
  StreamSubscription<SeismographSample>? _seismographSub;
  StreamSubscription<double>? _compassSub;
  StreamSubscription<String>? _panicSub;
  StreamSubscription<Earthquake>? _wsQuakeSub;
  StreamSubscription<bool>? _wsStatusSub;

  bool _hasSeededHistory = false;
  final Set<String> _seenIds = <String>{};
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsEarthquakeService = widget.earthquakeService == null;
    _ownsAlarmService = widget.alarmService == null;
    _ownsShelterService = widget.shelterService == null;
    _ownsWeatherService = widget.weatherService == null;
    _ownsFamilyMeshService = widget.familyMeshService == null;
    _earthquakeService = widget.earthquakeService ?? EarthquakeService();
    _settingsService = widget.settingsService ?? SettingsService();
    _alarmService = widget.alarmService ?? AlarmService();
    _nativeMonitor = widget.nativeMonitorService ?? NativeMonitorService();
    _shelterService = widget.shelterService ?? ShelterService();
    _weatherService = widget.weatherService ?? WeatherService();
    _familyMeshService = widget.familyMeshService ?? FamilyMeshService();

    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat();

    _bootstrap();
    _startSeismographListener();
    _startCompassListener();
    _startPanicListener();
    if (widget.enableNetworkTiles) {
      _startEmscWebSocket();
    }
  }

  void _startPanicListener() {
    _panicSub = _nativeMonitor.panicStream().listen(
      (event) {
        if (!mounted) return;
        if (event == 'map_sos_trigger') {
          _openRubbleSosCockpit(autoStart: false);
          return;
        }
        _openRubbleSosCockpit(autoStart: true);
      },
      onError: (_) {},
    );
  }

  Future<void> _syncLockscreenMedicalCard(AppSettings settings) async {
    if (!settings.lockscreenMedicalCardEnabled) {
      await _nativeMonitor.clearLockscreenMedicalCard();
      return;
    }
    final med = settings.medicalProfile;
    final parts = <String>[
      if (med.fullName.trim().isNotEmpty) med.fullName.trim(),
      if (med.bloodType.trim().isNotEmpty) 'Kan: ${med.bloodType.trim()}',
      if (med.allergies.trim().isNotEmpty) 'Alerji: ${med.allergies.trim()}',
      if (med.medications.trim().isNotEmpty) 'İlaç: ${med.medications.trim()}',
      if (settings.emergencyContacts.isNotEmpty)
        'Acil: ${settings.emergencyContacts.first.name} (${settings.emergencyContacts.first.phone})',
    ];
    final body = parts.isNotEmpty
        ? parts.join(' • ')
        : 'Acil & SOS sekmesinden tıbbi kimliğinizi doldurun.';
    await _nativeMonitor.updateLockscreenMedicalCard(
      title: '🏥 ACİL TIBBİ KİMLİK (ANADOLU RADAR)',
      body: body,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNativeStatus();
      unawaited(_loadBlackboxEvents());
      if (_settings.useGpsLocation && !_settings.hasLiveGps) {
        _refreshGpsLocation(centerMap: false);
      }
    }
  }

  void _startCompassListener() {
    _compassSub = _nativeMonitor.compassStream().listen(
      (deg) {
        if (!mounted) return;
        if ((deg - _compassHeading).abs() >= 1.5) {
          setState(() => _compassHeading = deg);
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _loadBlackboxEvents() async {
    final events = await _nativeMonitor.getBlackboxEvents();
    if (!mounted) return;
    setState(() => _blackboxEvents = events);
  }

  Future<void> _clearBlackboxEvents() async {
    await _nativeMonitor.clearBlackboxEvents();
    if (!mounted) return;
    setState(() => _blackboxEvents = const []);
  }

  void _startEmscWebSocket() {
    final ws = EmscWebSocketService();
    _emscWs = ws;
    _wsStatusSub = ws.connectionStatus.listen((connected) {
      if (mounted) setState(() => _wsConnected = connected);
    });
    _wsQuakeSub = ws.earthquakes.listen(_handleLiveWebSocketQuake);
    ws.start();
  }

  void _handleLiveWebSocketQuake(Earthquake eq) {
    if (!mounted) return;
    final duplicate = _allEarthquakes.any((existing) {
      final dtSec = existing.dateTime.difference(eq.dateTime).inSeconds.abs();
      return dtSec <= 90 &&
          existing.distanceKmTo(eq.latitude, eq.longitude) <= 35.0 &&
          (existing.magnitude - eq.magnitude).abs() <= 0.6;
    });
    if (duplicate) return;

    final isNew = _seenIds.add(eq.id);
    setState(() {
      _allEarthquakes = [eq, ..._allEarthquakes]
        ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
      _lastUpdatedUtc = DateTime.now().toUtc();
    });
    _syncLatestToHomeWidget(eq);
    if (_settings.autoPilotMapEnabled) {
      _focusEarthquakeOnMap(eq);
    }

    final ageMin = DateTime.now().toUtc().difference(eq.dateTime.toUtc()).inMinutes;
    if (isNew && _hasSeededHistory && ageMin <= 15 && _shouldTriggerAlarm(eq)) {
      _triggerEmergencyAlert(
        eq,
        isTest: false,
        familyAlertNote: _matchFamilyAlertNote(eq),
      );
    }
  }

  void _startSeismographListener() {
    _seismographSub = _nativeMonitor.seismographStream().listen(
      (sample) {
        if (!mounted) return;
        setState(() {
          _currentG = sample.gForce;
          _staLtaRatio = sample.staLtaRatio;
          _isStationary = sample.isStationary;
          if (_seismographSamples.length >= 60) {
            _seismographSamples.removeAt(0);
          }
          _seismographSamples.add(sample.gForce);
        });

        // v11.1 Şiddetli sarsıntıda (yalnızca el/döndürme hareketi YOKKEN, ≥0.55g, ≥2 sn sürekli salınım) "İyi misin?"
        if (_settings.autoRubbleOnHeavyShake && !_safetyCheckinOpen && !_rubbleCockpitOpen) {
          if (!sample.isRotating && sample.gForce >= 0.55 && sample.oscillationCount >= 4) {
            _heavyShakeStreak++;
            final nowUtc = DateTime.now().toUtc();
            final cooledDown = _lastHeavyShakeTriggerUtc == null ||
                nowUtc.difference(_lastHeavyShakeTriggerUtc!).inSeconds >= 120;
            if (_heavyShakeStreak >= 32 && cooledDown) {
              _heavyShakeStreak = 0;
              _lastHeavyShakeTriggerUtc = nowUtc;
              _openSafetyCheckin();
            }
          } else if (sample.isRotating || sample.gForce < 0.25) {
            _heavyShakeStreak = 0;
          }
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _bootstrap() async {
    final loaded = await _settingsService.load();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _activeProvider = loaded.provider;
    });
    if (loaded.disasterBatteryMode) {
      _radarController.stop();
    }

    await _nativeMonitor.requestNotificationPermission();
    await _nativeMonitor.syncConfig(loaded);
    await _syncLockscreenMedicalCard(loaded);
    await _refreshNativeStatus();
    if (loaded.useGpsLocation) {
      await _refreshGpsLocation(centerMap: true);
    }
    await _refreshData();
    _restartPollingTimer();
    unawaited(_loadShelters(fetchRemote: widget.enableNetworkTiles));
    unawaited(_loadWeather(fetchRemote: widget.enableNetworkTiles));
    unawaited(_loadBarometer());
    unawaited(_loadBlackboxEvents());
    if (widget.enableNetworkTiles) {
      _restartFamilyPollTimer();
    }
  }

  Future<void> _loadBarometer() async {
    final hpa = await _nativeMonitor.getBarometerHpa();
    if (!mounted || hpa == null) return;
    setState(() => _hardwareBarometerHpa = hpa);
  }

  void _restartFamilyPollTimer() {
    _familyPollTimer?.cancel();
    if (!widget.enableNetworkTiles) return;
    if (FamilyMeshService.buildTopicName(_settings.familyRoomCode).isEmpty) return;
    unawaited(_refreshFamilyAlerts());
    _familyPollTimer = Timer.periodic(
      const Duration(seconds: 35),
      (_) => _refreshFamilyAlerts(),
    );
  }

  Future<void> _refreshFamilyAlerts() async {
    final code = _settings.familyRoomCode.trim();
    if (FamilyMeshService.buildTopicName(code).isEmpty) return;
    if (mounted) setState(() => _isLoadingFamily = true);
    try {
      final alerts = await _familyMeshService.fetchRecentAlerts(code);
      if (!mounted) return;
      FamilyMeshAlert? newUrgent;
      if (!_seededFamilyAlerts) {
        for (final a in alerts) {
          _seenFamilyAlertIds.add(a.id);
        }
        _seededFamilyAlerts = true;
      } else {
        for (final a in alerts) {
          if (_seenFamilyAlertIds.add(a.id) && a.isEmergency) {
            newUrgent ??= a;
          }
        }
      }
      setState(() {
        _familyAlerts = alerts;
        _isLoadingFamily = false;
      });
      if (newUrgent != null) {
        if (_settings.voiceAlertEnabled) {
          await _nativeMonitor.speakTurkish(
            'Acil durum! Aile ağından ${newUrgent.sender} yardım çağrısı gönderdi! ${newUrgent.message}',
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: RadarColors.criticalRed,
              duration: const Duration(seconds: 7),
              content: Text(
                '🆘 AİLE AĞI ACİL UYARI: ${newUrgent.sender} — ${newUrgent.message}',
                style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingFamily = false);
    }
  }

  Future<bool> _broadcastToFamilyMesh({required String status, required bool isHelp}) async {
    final code = _settings.familyRoomCode.trim();
    if (FamilyMeshService.buildTopicName(code).isEmpty) return false;
    final msg = await _buildEmergencyStatusMessage(isHelp: isHelp);
    final battery = await _nativeMonitor.getBatteryLevel();
    final sender = _settings.medicalProfile.fullName.trim().isNotEmpty
        ? _settings.medicalProfile.fullName.trim()
        : _settings.selectedCity.name;
    final ok = await _familyMeshService.publishStatus(
      roomCode: code,
      senderName: sender,
      status: status,
      message: msg,
      latitude: _settings.effectiveLatitude,
      longitude: _settings.effectiveLongitude,
      battery: battery,
    );
    if (ok) {
      unawaited(_refreshFamilyAlerts());
    }
    return ok;
  }

  /// Göçük SOS veya 30 sn yanıt verilememe durumunda el değmeden Aile Ağı + Otomatik Arka Plan SMS yayını.
  Future<void> _triggerAutoEmergencyDispatch() async {
    unawaited(_broadcastToFamilyMesh(status: 'SOS_GOCUK', isHelp: true));
    if (_settings.autoBackgroundSmsEnabled && _settings.emergencyContacts.isNotEmpty) {
      final msg = await _buildEmergencyStatusMessage(isHelp: true);
      final phones = _settings.emergencyContacts.map((c) => c.phone).toList();
      final sentDirect = await _nativeMonitor.sendDirectEmergencySms(phones, msg);
      if (!sentDirect && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Otomatik SMS için izin gerekli; SMS izni vererek etkinleştirebilirsiniz.'),
          ),
        );
      }
    }
  }

  Future<void> _openRegionCameraForEarthquake(
    Earthquake eq, {
    bool autoTriggered = false,
  }) async {
    final payload = TurkeyCameraService.buildNativePayloadJson(
      lat: eq.latitude,
      lon: eq.longitude,
      title: eq.title,
      magnitude: eq.magnitude,
      autoTriggered: autoTriggered,
    );
    await _nativeMonitor.openLiveCamera(payload);
  }

  Future<void> _openCityCamera(TurkishCity city) async {
    final payload = TurkeyCameraService.buildNativePayloadJson(
      lat: city.latitude,
      lon: city.longitude,
      title: '${city.name} Canlı Şehir Kameraları',
      autoTriggered: false,
    );
    await _nativeMonitor.openLiveCamera(payload);
  }

  Future<void> _refreshNativeStatus() async {
    final status = await _nativeMonitor.getStatus();
    if (!mounted) return;
    setState(() {
      _monitorStatus = status;
      _isSosFlashActive = status.sosFlashlightActive;
      _isSteadyFlashlightActive = status.steadyFlashlightActive;
      _isBleBroadcasting = status.bleBroadcasting;
      _isBleScanning = status.bleScanning;
    });
  }

  Future<void> _loadWeather({required bool fetchRemote}) async {
    final cached = await _weatherService.loadCached();
    if (mounted && cached != null) {
      setState(() => _outdoorWeather = cached);
    }
    if (!fetchRemote) return;
    if (mounted) setState(() => _isLoadingWeather = true);
    try {
      final fresh = await _weatherService.fetchLive(
        _settings.effectiveLatitude,
        _settings.effectiveLongitude,
      );
      if (!mounted) return;
      setState(() {
        if (fresh != null) _outdoorWeather = fresh;
        _isLoadingWeather = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingWeather = false);
    }
  }

  Future<void> _loadShelters({required bool fetchRemote}) async {
    final lat = _settings.effectiveLatitude;
    final lon = _settings.effectiveLongitude;
    final cached = await _shelterService.loadCached(lat, lon);
    if (mounted && cached.isNotEmpty) {
      setState(() => _nearbyShelters = cached);
    }
    if (!fetchRemote) return;
    if (mounted) setState(() => _isLoadingShelters = true);
    try {
      final fresh = await _shelterService.fetchNearby(lat, lon);
      if (!mounted) return;
      setState(() {
        _nearbyShelters = fresh;
        _isLoadingShelters = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingShelters = false);
    }
  }

  Future<void> _refreshGpsLocation({
    bool centerMap = false,
    bool askPermission = false,
  }) async {
    if (askPermission) {
      await _nativeMonitor.requestLocationPermission();
      await _refreshNativeStatus();
    }
    final fix = await _nativeMonitor.getCurrentLocation();
    if (!mounted) return;

    if (fix != null) {
      final nearest = TurkishCities.findNearest(fix.latitude, fix.longitude);
      final updated = _settings.copyWith(
        useGpsLocation: true,
        selectedCityName: nearest.name,
        gpsLat: fix.latitude,
        gpsLon: fix.longitude,
        lastGpsTimestampUtc: DateTime.now().toUtc(),
      );
      setState(() {
        _settings = updated;
        if (centerMap) _focusedEarthquake = null;
      });
      await _settingsService.save(updated);
      await _nativeMonitor.syncConfig(updated);
      await _refreshNativeStatus();
      if (centerMap) {
        try {
          _mapController.move(LatLng(fix.latitude, fix.longitude), 16.0);
        } catch (_) {}
      }
      if (widget.enableNetworkTiles) {
        _loadShelters(fetchRemote: true);
        _loadWeather(fetchRemote: true);
      }
    } else if (centerMap) {
      final lat = _settings.effectiveLatitude;
      final lon = _settings.effectiveLongitude;
      try {
        _mapController.move(LatLng(lat, lon), _settings.hasLiveGps ? 16.0 : 12.0);
      } catch (_) {}
    }
  }

  Future<void> _focusMyLocationOnMap() async {
    await _refreshGpsLocation(centerMap: true, askPermission: true);
  }

  void _restartPollingTimer() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      Duration(seconds: _settings.effectiveRefreshSeconds),
      (_) => _refreshData(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _familyPollTimer?.cancel();
    _blePollTimer?.cancel();
    _geigerTimer?.cancel();
    _seismographSub?.cancel();
    _compassSub?.cancel();
    _panicSub?.cancel();
    _wsQuakeSub?.cancel();
    _wsStatusSub?.cancel();
    _emscWs?.dispose();
    _radarController.dispose();
    _searchController.dispose();
    if (_isSosFlashActive) _nativeMonitor.setSosFlashlight(false);
    if (_isSteadyFlashlightActive) _nativeMonitor.setSteadyFlashlight(false);
    if (_isBleBroadcasting) _nativeMonitor.stopBleSosBroadcast();
    if (_isBleScanning) _nativeMonitor.stopBleSosScan();
    if (_ownsEarthquakeService) _earthquakeService.dispose();
    if (_ownsAlarmService) _alarmService.dispose();
    if (_ownsShelterService) _shelterService.dispose();
    if (_ownsWeatherService) _weatherService.dispose();
    if (_ownsFamilyMeshService) _familyMeshService.dispose();
    super.dispose();
  }

  void _syncLatestToHomeWidget(Earthquake eq) {
    final dist = eq
        .distanceKmTo(_settings.effectiveLatitude, _settings.effectiveLongitude)
        .round();
    final locLabel = _settings.hasLiveGps ? 'Konumunuz' : _settings.selectedCity.name;
    final meta =
        'Derinlik: ${eq.depthKm.toStringAsFixed(1)} km • $locLabel: $dist km • ${eq.formattedTime} • ${eq.providerLabel}';
    _nativeMonitor.updateHomeWidget(
      title: eq.title,
      magnitude: eq.magnitude,
      meta: meta,
    );
  }

  Future<void> _refreshData() async {
    if (_isRefreshing) return;
    _isRefreshing = true;

    try {
      final result = await _earthquakeService.fetchLive(
        preferredProvider: _settings.provider,
        limit: 100,
      );
      if (!mounted) return;

      Earthquake? alarmCandidate;
      String? familyNote;
      if (!_hasSeededHistory) {
        for (final eq in result.earthquakes) {
          _seenIds.add(eq.id);
        }
        _hasSeededHistory = true;
      } else {
        final nowUtc = DateTime.now().toUtc();
        for (final eq in result.earthquakes) {
          if (_seenIds.add(eq.id)) {
            final age = nowUtc.difference(eq.dateTime.toUtc());
            final isRecent = age.inMinutes <= 15;
            if (isRecent && _shouldTriggerAlarm(eq)) {
              alarmCandidate ??= eq;
              familyNote ??= _matchFamilyAlertNote(eq);
            }
          }
        }
      }

      final prevTopId = _allEarthquakes.isNotEmpty ? _allEarthquakes.first.id : null;
      setState(() {
        _allEarthquakes = result.earthquakes;
        _activeProvider = result.activeProvider;
        _sourceTelemetry = result.sourceTelemetry;
        _lastUpdatedUtc = result.fetchedAtUtc;
        _errorMessage = null;
        _isInitialLoading = false;
      });

      if (result.earthquakes.isNotEmpty) {
        final topEq = result.earthquakes.first;
        _syncLatestToHomeWidget(topEq);
        if (_settings.autoPilotMapEnabled &&
            (_focusedEarthquake == null || topEq.id != prevTopId)) {
          _focusEarthquakeOnMap(topEq);
        }
      }

      if (!_hasAutoOpenedFullscreen &&
          _settings.autoOpenFullscreenMap &&
          widget.enableNetworkTiles) {
        _hasAutoOpenedFullscreen = true;
        final focusTarget = result.earthquakes.isNotEmpty ? result.earthquakes.first : null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_openFullScreenLandscapeMap(focus: focusTarget));
          }
        });
      }

      if (alarmCandidate != null) {
        _triggerEmergencyAlert(
          alarmCandidate,
          isTest: false,
          familyAlertNote: familyNote,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Deprem verisi alınamadı. İnternet bağlantınızı kontrol edin.';
        _isInitialLoading = false;
      });
    } finally {
      _isRefreshing = false;
    }
  }

  String? _matchFamilyAlertNote(Earthquake eq) {
    for (final city in _settings.familyCities) {
      if (eq.affectsLocation(city.latitude, city.longitude, radiusKm: _settings.alarmRadiusKm)) {
        final km = eq.distanceKmTo(city.latitude, city.longitude);
        return 'Ailenizin bulunduğu ${city.name} iline ${km.round()} km mesafede!';
      }
    }
    return null;
  }

  bool _shouldTriggerAlarm(Earthquake eq) {
    if (eq.magnitude < _settings.effectiveAlarmThreshold) return false;
    if (_settings.onlyNearCityAlarm) {
      final affectsCity = eq.affectsLocation(
        _settings.effectiveLatitude,
        _settings.effectiveLongitude,
        radiusKm: _settings.alarmRadiusKm,
        soilBoostMmi: _settings.buildingProfile.soilAmplificationMmi,
      );
      final nearFamily = _matchFamilyAlertNote(eq) != null;
      return affectsCity || nearFamily;
    }
    return true;
  }

  void _focusEarthquakeOnMap(Earthquake eq) {
    setState(() => _focusedEarthquake = eq);
    try {
      _mapController.move(
        LatLng(eq.latitude, eq.longitude),
        SeismicMapView.pinpointZoom,
      );
    } catch (_) {}
  }

  void _resetTurkeyMapView() {
    setState(() => _focusedEarthquake = null);
    try {
      _mapController.move(
        SeismicMapView.turkeyCenter,
        SeismicMapView.turkeyDefaultZoom,
      );
    } catch (_) {}
  }

  Future<void> _openFullScreenLandscapeMap({
    Earthquake? focus,
    ShelterPoint? routeToShelter,
  }) async {
    final filtered = _filteredEarthquakes;
    final list = filtered.isNotEmpty ? filtered : _allEarthquakes;
    final city = _settings.selectedCity;

    final payloadJson = json.encode({
      'earthquakes': list
          .take(40)
          .map((e) => {
                'id': e.id,
                'title': e.title,
                'mag': e.magnitude,
                'depth': e.depthKm,
                'lat': e.latitude,
                'lon': e.longitude,
                'time': e.formattedTime,
                'provider': e.providerLabel,
              })
          .toList(),
      'city': {
        'name': city.name,
        'lat': _settings.effectiveLatitude,
        'lon': _settings.effectiveLongitude,
        'isGps': _settings.hasLiveGps,
      },
      'familyCities': _settings.familyCities
          .map((c) => {'name': c.name, 'lat': c.latitude, 'lon': c.longitude})
          .toList(),
      'meetingPoints': _settings.meetingPoints.map((m) => m.toJson()).toList(),
      'shelters': _nearbyShelters.map((s) => s.toJson()).toList(),
      'routeToShelter': routeToShelter?.toJson(),
      'focusedId': focus?.id,
      'focusMode': focus != null ? 'earthquake' : (_settings.autoPilotMapEnabled ? 'auto' : 'gps'),
      'autoPilot': _settings.autoPilotMapEnabled,
      'showFaultLines': _settings.showFaultLines,
      'alarmThreshold': _settings.effectiveAlarmThreshold,
      'weatherOverlay': _settings.weatherSatelliteOverlay.key,
      'liveRadarTileTemplate': _outdoorWeather?.liveRadarTileTemplate,
    });

    final openedNative3D = await _nativeMonitor.open3DMap(payloadJson);
    if (openedNative3D || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullScreenMapScreen(
          earthquakes: list,
          selectedCity: city,
          initialFocus: focus ?? _focusedEarthquake,
          initialStyle: _mapStyle,
          showFaultLines: _settings.showFaultLines,
          alarmThreshold: _settings.effectiveAlarmThreshold,
          onRefresh: _refreshData,
        ),
      ),
    );
  }

  Future<void> _routeToMeetingPoint(FamilyMeetingPoint pt) async {
    final target = ShelterPoint(
      name: '🏕️ ${pt.name}',
      type: 'park',
      latitude: pt.latitude,
      longitude: pt.longitude,
      distanceMeters: 0,
      address: pt.note.isNotEmpty ? pt.note : 'Aile Buluşma Noktası',
    );
    await _openFullScreenLandscapeMap(routeToShelter: target);
  }

  Future<void> _shareFamilyMeetingPlan() async {
    if (_settings.meetingPoints.isEmpty) return;
    final buf = StringBuffer()
      ..writeln('🏕️ AİLE DEPREM BULUŞMA PLANIMIZ (Anadolu Deprem Radarı)')
      ..writeln('Telefonlar çekmezse buluşacağımız noktalar:');
    for (var i = 0; i < _settings.meetingPoints.length; i++) {
      final p = _settings.meetingPoints[i];
      final url =
          'https://maps.google.com/?q=${p.latitude.toStringAsFixed(5)},${p.longitude.toStringAsFixed(5)}';
      buf.writeln('${i + 1}. ${p.name}${p.note.isNotEmpty ? " (${p.note})" : ""}');
      buf.writeln('   Konum: $url');
    }
    final phone = _settings.emergencyContacts.isNotEmpty
        ? _settings.emergencyContacts.first.phone
        : '';
    await _nativeMonitor.openWhatsApp(phone, buf.toString().trim());
  }

  Future<void> _logFeltEarthquake(FeltQuakeEntry entry) async {
    final next = [entry, ..._settings.feltJournal].take(40).toList();
    await _updateSettings(_settings.copyWith(feltJournal: next));
  }

  Future<void> _deleteFeltEntry(int index) async {
    if (index < 0 || index >= _settings.feltJournal.length) return;
    final next = [..._settings.feltJournal]..removeAt(index);
    await _updateSettings(_settings.copyWith(feltJournal: next));
  }

  Future<String> _buildEmergencyStatusMessage({required bool isHelp}) async {
    final lat = _settings.effectiveLatitude;
    final lon = _settings.effectiveLongitude;
    final battery = await _nativeMonitor.getBatteryLevel();
    final batteryText = battery >= 0 ? ' • Pil: %$battery' : '';
    final mapUrl = 'https://maps.google.com/?q=${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)}';
    final med = _settings.medicalProfile;
    final medParts = <String>[
      if (med.bloodType.isNotEmpty) 'Kan: ${med.bloodType}',
      if (med.allergies.isNotEmpty) 'Alerji: ${med.allergies}',
      if (med.medications.isNotEmpty) 'İlaç: ${med.medications}',
    ];
    final medLine = medParts.isNotEmpty ? '\nTıbbi Bilgi: ${medParts.join(" • ")}' : '';
    final floorLine = _settings.residenceFloorNote.trim().isNotEmpty
        ? '\nBina/Kat: ${_settings.residenceFloorNote.trim()}'
        : '';
    final gpsAgeLine = _settings.lastGpsTimestampUtc != null
        ? ' (Son GPS: ${_settings.lastGpsTimeLabelTr})'
        : '';

    if (isHelp) {
      return 'ACİL YARDIM LAZIM! Göçük / deprem sonrası yardım bekliyorum.\n'
          'Konumum (${_settings.effectiveLocationLabel})$gpsAgeLine: $mapUrl$batteryText$floorLine$medLine\n'
          '(Anadolu Deprem Radarı Otonom SOS)';
    }
    return 'GÜVENDEYİM, durumum iyi. Merak etmeyin.\n'
        'Konumum (${_settings.effectiveLocationLabel})$gpsAgeLine: $mapUrl$batteryText';
  }

  Future<void> _sendEmergencySms({required bool isHelp}) async {
    final msg = await _buildEmergencyStatusMessage(isHelp: isHelp);
    unawaited(
      _broadcastToFamilyMesh(
        status: isHelp ? 'YARDIM' : 'GUVENDEYIM',
        isHelp: isHelp,
      ),
    );
    final phones = _settings.emergencyContacts.map((c) => c.phone).toList();
    if (isHelp && _settings.autoBackgroundSmsEnabled && phones.isNotEmpty) {
      final sentDirect = await _nativeMonitor.sendDirectEmergencySms(phones, msg);
      if (sentDirect) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: RadarColors.criticalRed,
              content: Text(
                '✅ Acil GPS SMS tüm kayıtlı yakınlara otomatik gönderildi!',
                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          );
        }
        return;
      }
    }
    await _nativeMonitor.openSmsComposer(phones, msg);
  }

  Future<void> _sendEmergencyWhatsApp({bool isHelp = false}) async {
    final msg = await _buildEmergencyStatusMessage(isHelp: isHelp);
    final phone = _settings.emergencyContacts.isNotEmpty
        ? _settings.emergencyContacts.first.phone
        : '';
    await _nativeMonitor.openWhatsApp(phone, msg);
  }

  Future<void> _toggleBleBroadcast() async {
    if (_isBleBroadcasting) {
      await _nativeMonitor.stopBleSosBroadcast();
      if (mounted) setState(() => _isBleBroadcasting = false);
      return;
    }
    final med = _settings.medicalProfile;
    final ok = await _nativeMonitor.startBleSosBroadcast(
      bloodType: med.bloodType.isNotEmpty ? med.bloodType : '-',
      label: med.fullName.isNotEmpty ? med.fullName : 'SOS',
      statusCode: _bleStatusCode,
    );
    await _refreshNativeStatus();
    if (mounted) setState(() => _isBleBroadcasting = ok);
  }

  Future<void> _selectBleStatusCode(String code) async {
    setState(() => _bleStatusCode = code);
    if (_isBleBroadcasting) {
      final med = _settings.medicalProfile;
      await _nativeMonitor.startBleSosBroadcast(
        bloodType: med.bloodType.isNotEmpty ? med.bloodType : '-',
        label: med.fullName.isNotEmpty ? med.fullName : 'SOS',
        statusCode: code,
      );
    }
  }

  void _stopGeigerBeep() {
    _geigerTimer?.cancel();
    _geigerTimer = null;
  }

  void _scheduleNextGeigerBeep() {
    _geigerTimer?.cancel();
    if (!mounted || !_isBleScanning || !_geigerBeepEnabled || _bleBeacons.isEmpty) {
      return;
    }
    int bestRssi = -100;
    for (final b in _bleBeacons) {
      if (b.rssi > bestRssi) bestRssi = b.rssi;
    }
    final intervalMs = bestRssi >= -60
        ? 350
        : bestRssi >= -72
            ? 650
            : bestRssi >= -85
                ? 1100
                : 1650;
    _nativeMonitor.playGeigerBeep();
    _geigerTimer = Timer(Duration(milliseconds: intervalMs), _scheduleNextGeigerBeep);
  }

  void _toggleGeigerBeep() {
    setState(() => _geigerBeepEnabled = !_geigerBeepEnabled);
    if (_geigerBeepEnabled) {
      _scheduleNextGeigerBeep();
    } else {
      _stopGeigerBeep();
    }
  }

  Future<void> _toggleBleScan() async {
    if (_isBleScanning) {
      _blePollTimer?.cancel();
      _stopGeigerBeep();
      await _nativeMonitor.stopBleSosScan();
      if (mounted) {
        setState(() {
          _isBleScanning = false;
          _bleBeacons = const [];
        });
      }
      return;
    }
    final ok = await _nativeMonitor.startBleSosScan();
    await _refreshNativeStatus();
    if (!mounted) return;
    setState(() => _isBleScanning = ok);
    if (ok) {
      _blePollTimer?.cancel();
      _blePollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
        if (!mounted || !_isBleScanning) return;
        final list = await _nativeMonitor.getBleSosBeacons();
        if (!mounted) return;
        final wasEmpty = _bleBeacons.isEmpty;
        setState(() => _bleBeacons = list);
        if (list.isEmpty) {
          _stopGeigerBeep();
        } else if (wasEmpty && _geigerBeepEnabled) {
          _scheduleNextGeigerBeep();
        }
      });
    }
  }

  Future<void> _openRubbleSosCockpit({bool autoStart = false}) async {
    if (!mounted || _rubbleCockpitOpen) return;
    _rubbleCockpitOpen = true;
    final battery = await _nativeMonitor.getBatteryLevel();
    if (!mounted) {
      _rubbleCockpitOpen = false;
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RubbleSosScreen(
          settings: _settings,
          alarmService: _alarmService,
          nativeMonitor: _nativeMonitor,
          batteryLevel: battery,
          autoStartRescue: autoStart,
          onSendHelpSms: () => _sendEmergencySms(isHelp: true),
          onSendHelpWhatsApp: () => _sendEmergencyWhatsApp(isHelp: true),
          onAutoBroadcastEmergency: _triggerAutoEmergencyDispatch,
          onCallPhone: (phone) => _nativeMonitor.openDialer(phone),
          onUpdateFloorNote: (note) => _updateSettings(
            _settings.copyWith(residenceFloorNote: note),
          ),
        ),
      ),
    );
    _rubbleCockpitOpen = false;
    await _refreshNativeStatus();
  }

  Future<void> _openSafetyCheckin() async {
    if (!mounted || _safetyCheckinOpen) return;
    _safetyCheckinOpen = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SafetyCheckinScreen(
          onTriggerAutoRescue: () => _openRubbleSosCockpit(autoStart: true),
          onSendSafeSms: () => _sendEmergencySms(isHelp: false),
          onSpeak: (text) => _nativeMonitor.speakTurkish(text),
        ),
      ),
    );
    _safetyCheckinOpen = false;
  }

  void _openPostQuakeCoach() {
    if (!mounted) return;
    PostQuakeCoachSheet.show(
      context,
      onSpeak: (text) => _nativeMonitor.speakTurkish(text),
    );
  }

  void _openEarthquakeDrill() {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EarthquakeDrillScreen(
          cityName: _settings.selectedCity.name,
          onSpeak: (text) => _nativeMonitor.speakTurkish(text),
          onStopSpeak: () => _nativeMonitor.stopSpeaking(),
          onOpenSafetyCheckin: _openSafetyCheckin,
        ),
      ),
    );
  }

  Future<void> _shareSeismicReport() async {
    final buf = StringBuffer()
      ..writeln('📊 ANADOLU DEPREM RADARI — SİSMİK RAPOR')
      ..writeln('Konum: ${_settings.effectiveLocationLabel}')
      ..writeln(
        'Bina Profili: ${_settings.buildingProfile.eraLabel} • ${_settings.buildingProfile.soilLabel}',
      );
    if (_allEarthquakes.isNotEmpty) {
      final top = _allEarthquakes.first;
      buf.writeln(
        'Son Deprem: M ${top.magnitude.toStringAsFixed(1)} • ${top.title} '
        '(Derinlik: ${top.depthKm.toStringAsFixed(1)} km, ${top.formattedTime}, ${top.providerLabel})',
      );
    }
    if (_blackboxEvents.isNotEmpty) {
      final ev = _blackboxEvents.first;
      buf.writeln(
        'Kara Kutu Son Kayıt: ${ev.peakG.toStringAsFixed(2)}g '
        '(PGA ${ev.pgaCmS2.round()} cm/sn², Süre ${ev.durationSec.toStringAsFixed(1)} sn, ${ev.mmi})',
      );
    } else {
      buf.writeln('Kara Kutu: Kayıtlı yerel sarsıntı yok.');
    }
    await _nativeMonitor.shareText(buf.toString().trim());
  }

  Future<void> _triggerEmergencyAlert(
    Earthquake earthquake, {
    required bool isTest,
    String? familyAlertNote,
  }) async {
    if (!mounted || _alertDialogOpen) return;
    _alertDialogOpen = true;

    await _alarmService.startSiren(
      playSound: _settings.soundEnabled,
      vibrate: _settings.vibrationEnabled,
    );

    if (_settings.autoEscapeFlashlight && _settings.isNightWindowNow) {
      final ok = await _nativeMonitor.setSteadyFlashlight(true);
      if (mounted && ok) setState(() => _isSteadyFlashlightActive = true);
    }

    if (_settings.voiceAlertEnabled) {
      final magStr = earthquake.magnitude.toStringAsFixed(1).replaceAll('.', ' nokta ');
      final tsunamiPrefix = earthquake.isTsunamiRisk
          ? 'Dikkat! Tsunami riski! Kıyıdan uzaklaşıp yüksek kesimlere çıkın! '
          : '';
      final speech = familyAlertNote != null
          ? '${tsunamiPrefix}Dikkat! $magStr büyüklüğünde deprem! $familyAlertNote'
          : '${tsunamiPrefix}Dikkat! $magStr büyüklüğünde deprem! Çök, kapan, tutun!';
      await _nativeMonitor.speakTurkish(speech);
    }

    if (!mounted) {
      _alertDialogOpen = false;
      return;
    }

    // Uzak şehirde (≥120 km) gerçek deprem/erken uyarı sinyali geldiyse bölge canlı kamerasına otomatik bağlan!
    final distToQuakeKm = earthquake.distanceKmTo(
      _settings.effectiveLatitude,
      _settings.effectiveLongitude,
    );
    if (!isTest && _settings.autoConnectRegionCamera && distToQuakeKm >= 120.0) {
      final province = TurkeyCameraService.resolveProvince(
        earthquake.latitude,
        earthquake.longitude,
        titleHint: earthquake.title,
      );
      if (_settings.voiceAlertEnabled) {
        unawaited(
          _nativeMonitor.speakTurkish(
            'Dikkat! ${province.name} bölgesinde ${earthquake.magnitude.toStringAsFixed(1).replaceAll('.', ' nokta ')} büyüklüğünde deprem sinyali! Bölge canlı kamerasına otomatik bağlanılıyor.',
          ),
        );
      }
      unawaited(_openRegionCameraForEarthquake(earthquake, autoTriggered: true));
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Sismik Uyarı',
      pageBuilder: (context, _, __) {
        return EmergencyAlertScreen(
          earthquake: earthquake,
          selectedCity: _settings.selectedCity,
          userLat: _settings.effectiveLatitude,
          userLon: _settings.effectiveLongitude,
          locationLabel: _settings.effectiveLocationLabel,
          familyAlertNote: familyAlertNote,
          soilBoostMmi: _settings.buildingProfile.soilAmplificationMmi,
          isTestAlert: isTest,
          onSendSafeMessage: () => _sendEmergencySms(isHelp: false),
          onOpenSafetyCheckin: _openSafetyCheckin,
          onOpenRegionCamera: () => _openRegionCameraForEarthquake(earthquake),
          onSilence: () {
            _alarmService.stopSiren();
            _nativeMonitor.stopSpeaking();
            _nativeMonitor.stopNativeAlarm();
          },
        );
      },
    );

    await _alarmService.stopSiren();
    await _nativeMonitor.stopSpeaking();
    await _nativeMonitor.stopNativeAlarm();
    _alertDialogOpen = false;
  }

  void _handleTestAlarm() {
    final city = _settings.selectedCity;
    final sample = Earthquake(
      id: 'test_${DateTime.now().millisecondsSinceEpoch}',
      title: '${city.name.toUpperCase()} AÇIKLARI (S-DALGASI TEST)',
      magnitude: _settings.alarmThreshold,
      depthKm: 8.4,
      latitude: _settings.effectiveLatitude + 0.45,
      longitude: _settings.effectiveLongitude + 0.35,
      dateTime: DateTime.now().toUtc(),
      provider: _activeProvider.apiKey,
    );
    _triggerEmergencyAlert(sample, isTest: true);
  }

  Future<void> _handleTestVoiceAlert() async {
    await _nativeMonitor.speakTurkish(
      'Dikkat! 5 nokta 2 büyüklüğünde deprem tespit edildi! Çök, kapan, tutun!',
    );
  }

  Future<void> _handleTestNativeAlarm() async {
    await _nativeMonitor.requestNotificationPermission();
    await _nativeMonitor.syncConfig(_settings);
    await _nativeMonitor.triggerNativeTestAlarm();
    await _refreshNativeStatus();
  }

  Future<void> _handleStopNativeAlarm() async {
    await _alarmService.stopSiren();
    await _nativeMonitor.stopSpeaking();
    await _nativeMonitor.stopNativeAlarm();
  }

  Future<void> _toggleWhistle() async {
    if (_isWhistlePlaying) {
      await _alarmService.stopWhistle();
    } else {
      await _alarmService.startWhistle();
    }
    if (!mounted) return;
    setState(() {
      _isWhistlePlaying = _alarmService.isWhistlePlaying;
    });
  }

  Future<void> _toggleSosFlash() async {
    final next = !_isSosFlashActive;
    final ok = await _nativeMonitor.setSosFlashlight(next);
    if (!mounted) return;
    setState(() {
      _isSosFlashActive = ok ? next : false;
      if (_isSosFlashActive) _isSteadyFlashlightActive = false;
    });
  }

  Future<void> _toggleSteadyFlashlight() async {
    final next = !_isSteadyFlashlightActive;
    final ok = await _nativeMonitor.setSteadyFlashlight(next);
    if (!mounted) return;
    setState(() {
      _isSteadyFlashlightActive = ok ? next : false;
      if (_isSteadyFlashlightActive) _isSosFlashActive = false;
    });
  }

  Future<void> _updateSettings(AppSettings updated) async {
    final providerChanged = updated.provider != _settings.provider;
    final intervalChanged =
        updated.effectiveRefreshSeconds != _settings.effectiveRefreshSeconds;
    final batteryModeChanged =
        updated.disasterBatteryMode != _settings.disasterBatteryMode;
    final roomCodeChanged = updated.familyRoomCode != _settings.familyRoomCode;

    setState(() {
      _settings = updated;
    });
    if (batteryModeChanged) {
      if (updated.disasterBatteryMode) {
        _radarController.stop();
      } else {
        _radarController.repeat();
      }
    }
    await _settingsService.save(updated);
    await _nativeMonitor.syncConfig(updated);
    await _syncLockscreenMedicalCard(updated);
    await _refreshNativeStatus();

    if (intervalChanged) _restartPollingTimer();
    if (roomCodeChanged) {
      _seededFamilyAlerts = false;
      _seenFamilyAlertIds.clear();
      _restartFamilyPollTimer();
    }
    if (providerChanged) {
      _hasSeededHistory = false;
      _seenIds.clear();
      await _refreshData();
    }
  }

  String _normTr(String input) {
    return input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .trim();
  }

  bool _matchesRegionFilter(Earthquake eq) {
    switch (_regionFilter) {
      case 'Yakınım':
        return eq.distanceKmTo(
              _settings.effectiveLatitude,
              _settings.effectiveLongitude,
            ) <=
            150.0;
      case 'Marmara':
        return eq.latitude >= 39.7 &&
            eq.latitude <= 42.1 &&
            eq.longitude >= 26.0 &&
            eq.longitude <= 30.9;
      case 'Ege':
        return eq.latitude >= 36.5 &&
            eq.latitude < 39.7 &&
            eq.longitude >= 26.0 &&
            eq.longitude <= 30.5;
      case 'Akdeniz':
        return eq.latitude >= 35.5 &&
            eq.latitude <= 37.9 &&
            eq.longitude >= 29.0 &&
            eq.longitude <= 37.2;
      case 'Doğu':
        return eq.longitude >= 37.2;
      case 'Tümü':
      default:
        return true;
    }
  }

  List<Earthquake> get _filteredEarthquakes {
    final q = _normTr(_searchQuery);
    return _allEarthquakes.where((eq) {
      if (eq.magnitude < _settings.minDisplayMagnitude) return false;
      if (!_matchesRegionFilter(eq)) return false;
      if (q.isEmpty) return true;
      final inTitle = _normTr(eq.title).contains(q);
      final inEpi = eq.epiCenterCity != null && _normTr(eq.epiCenterCity!).contains(q);
      return inTitle || inEpi;
    }).toList();
  }

  String get _lastUpdatedLabel {
    if (_lastUpdatedUtc == null) return '--:--:--';
    final tr = _lastUpdatedUtc!.add(const Duration(hours: 3));
    return '${tr.hour.toString().padLeft(2, '0')}:'
        '${tr.minute.toString().padLeft(2, '0')}:'
        '${tr.second.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const Icon(Icons.radar_rounded, color: RadarColors.liveGreen, size: 24),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ANADOLU RADAR',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
                Text(
                  _settings.disasterBatteryMode
                      ? 'Türkiye • Afet Pil Modu (60 sn)'
                      : 'Türkiye Canlı Deprem Radarı',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: _settings.disasterBatteryMode
                        ? RadarColors.warningAmber
                        : RadarColors.liveGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12, top: 10, bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openRubbleSosCockpit(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: RadarColors.criticalRed,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: RadarColors.criticalRed.withValues(alpha: 0.45),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sos_rounded, size: 15, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'GÖÇÜK SOS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          _buildRadarTab(),
          EmergencyToolsTab(
            isWhistlePlaying: _isWhistlePlaying,
            isSosFlashActive: _isSosFlashActive,
            isSteadyFlashlightActive: _isSteadyFlashlightActive,
            isBleBroadcasting: _isBleBroadcasting,
            isBleScanning: _isBleScanning,
            geigerBeepEnabled: _geigerBeepEnabled,
            bleStatusCode: _bleStatusCode,
            bleBeacons: _bleBeacons,
            onToggleWhistle: _toggleWhistle,
            onToggleSosFlash: _toggleSosFlash,
            onToggleSteadyFlashlight: _toggleSteadyFlashlight,
            onToggleBleBroadcast: _toggleBleBroadcast,
            onToggleBleScan: _toggleBleScan,
            onToggleGeigerBeep: _toggleGeigerBeep,
            onSelectBleStatusCode: _selectBleStatusCode,
            onTestAlarm: _handleTestAlarm,
            onTestNativeAlarm: _handleTestNativeAlarm,
            onStopNativeAlarm: _handleStopNativeAlarm,
            monitorStatus: _monitorStatus,
            backgroundEnabled: _settings.backgroundMonitorEnabled,
            nightGuardEnabled: _settings.nightGuardEnabled,
            nightGuardThresholdG: _settings.nightGuardThresholdG,
            disasterBatteryMode: _settings.disasterBatteryMode,
            onToggleDisasterBatteryMode: (v) => _updateSettings(
              _settings.copyWith(disasterBatteryMode: v),
            ),
            seismographSamples: _seismographSamples,
            currentG: _currentG,
            staLtaRatio: _staLtaRatio,
            isStationary: _isStationary,
            compassHeading: _compassHeading,
            blackboxEvents: _blackboxEvents,
            onRefreshBlackbox: _loadBlackboxEvents,
            onClearBlackbox: _clearBlackboxEvents,
            onShareSeismicReport: _shareSeismicReport,
            onOpenSafetyCheckin: _openSafetyCheckin,
            onOpenRubbleSos: () => _openRubbleSosCockpit(),
            onOpenPostQuakeCoach: _openPostQuakeCoach,
            onOpenDrill: _openEarthquakeDrill,
            onSpeakText: (text) => _nativeMonitor.speakTurkish(text),
            onStopSpeak: () => _nativeMonitor.stopSpeaking(),
            buildingProfile: _settings.buildingProfile,
            onSaveBuildingProfile: (bp) => _updateSettings(
              _settings.copyWith(buildingProfile: bp),
            ),
            effectiveLat: _settings.effectiveLatitude,
            effectiveLon: _settings.effectiveLongitude,
            effectiveLocationLabel: _settings.effectiveLocationLabel,
            earthquakes: _allEarthquakes,
            familyCities: _settings.familyCities,
            emergencyContacts: _settings.emergencyContacts,
            medicalProfile: _settings.medicalProfile,
            checkedKitItems: _settings.checkedKitItems,
            kitExpiryDates: _settings.kitExpiryDates,
            meetingPoints: _settings.meetingPoints,
            feltJournal: _settings.feltJournal,
            outdoorWeather: _outdoorWeather,
            hardwareBarometerHpa: _hardwareBarometerHpa,
            weatherOverlay: _settings.weatherSatelliteOverlay,
            onWeatherOverlayChanged: (mode) => _updateSettings(
              _settings.copyWith(weatherSatelliteOverlay: mode),
            ),
            familyRoomCode: _settings.familyRoomCode,
            autoBackgroundSmsEnabled: _settings.autoBackgroundSmsEnabled,
            autoConnectRegionCamera: _settings.autoConnectRegionCamera,
            familyAlerts: _familyAlerts,
            isLoadingFamily: _isLoadingFamily,
            onSaveFamilyRoomCode: (code) => _updateSettings(
              _settings.copyWith(familyRoomCode: code),
            ),
            onToggleAutoSms: (enabled) async {
              if (enabled) {
                await _nativeMonitor.requestSmsPermission();
                await _refreshNativeStatus();
              }
              await _updateSettings(
                _settings.copyWith(autoBackgroundSmsEnabled: enabled),
              );
            },
            onToggleAutoCamera: (enabled) => _updateSettings(
              _settings.copyWith(autoConnectRegionCamera: enabled),
            ),
            onRefreshFamily: _refreshFamilyAlerts,
            onBroadcastFamilySafe: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await _broadcastToFamilyMesh(
                status: 'GUVENDEYIM',
                isHelp: false,
              );
              if (!mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: ok ? RadarColors.liveGreen : RadarColors.warningAmber,
                  content: Text(
                    ok
                        ? '✅ "Güvendeyim" sinyali Aile Ağı\'ndaki herkese iletildi!'
                        : 'Aile Ağı\'na iletilemedi — interneti ve Aile Kodunu kontrol edin.',
                    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800),
                  ),
                ),
              );
            },
            onBroadcastFamilySos: () async {
              final messenger = ScaffoldMessenger.of(context);
              await _triggerAutoEmergencyDispatch();
              if (!mounted) return;
              messenger.showSnackBar(
                const SnackBar(
                  backgroundColor: RadarColors.criticalRed,
                  content: Text(
                    '🆘 Acil SOS sinyali Aile Ağı\'na yayınlandı!',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                  ),
                ),
              );
            },
            onOpenCityCamera: _openCityCamera,
            isLoadingWeather: _isLoadingWeather,
            onRefreshWeather: () => _loadWeather(fetchRemote: true),
            nearbyShelters: _nearbyShelters,
            isLoadingShelters: _isLoadingShelters,
            onToggleNightGuard: (enabled) => _updateSettings(
              _settings.copyWith(nightGuardEnabled: enabled),
            ),
            onSaveMedicalProfile: (profile) => _updateSettings(
              _settings.copyWith(medicalProfile: profile),
            ),
            onUpdateKitItems: (items) => _updateSettings(
              _settings.copyWith(checkedKitItems: items),
            ),
            onUpdateKitExpiry: (dates) => _updateSettings(
              _settings.copyWith(kitExpiryDates: dates),
            ),
            onUpdateMeetingPoints: (pts) => _updateSettings(
              _settings.copyWith(meetingPoints: pts),
            ),
            onRouteToMeetingPoint: _routeToMeetingPoint,
            onShareFamilyPlan: _shareFamilyMeetingPlan,
            onDeleteFeltEntry: _deleteFeltEntry,
            onCallPhone: (phone) => _nativeMonitor.openDialer(phone),
            onRequestNotificationPermission: () async {
              await _nativeMonitor.requestNotificationPermission();
              await _refreshNativeStatus();
            },
            onRequestBatteryExemption: () async {
              await _nativeMonitor.requestIgnoreBatteryOptimizations();
              await _refreshNativeStatus();
            },
            onRequestLocationPermission: () async {
              await _refreshGpsLocation(centerMap: false, askPermission: true);
            },
            onSendSafeSms: () => _sendEmergencySms(isHelp: false),
            onSendHelpSms: () => _sendEmergencySms(isHelp: true),
            onSendWhatsAppSafe: _sendEmergencyWhatsApp,
            onRefreshShelters: () => _loadShelters(fetchRemote: true),
            onRouteToShelter: (shelter) =>
                _openFullScreenLandscapeMap(routeToShelter: shelter),
            onOpenContactsSetup: () => setState(() => _selectedTab = 2),
          ),
          SettingsTab(
            settings: _settings,
            monitorStatus: _monitorStatus,
            onChanged: _updateSettings,
            onTestAlarm: _handleTestAlarm,
            onTestNativeAlarm: _handleTestNativeAlarm,
            onTestVoiceAlert: _handleTestVoiceAlert,
            onRequestNotificationPermission: () async {
              await _nativeMonitor.requestNotificationPermission();
              await _refreshNativeStatus();
            },
            onRequestBatteryExemption: () async {
              await _nativeMonitor.requestIgnoreBatteryOptimizations();
              await _refreshNativeStatus();
            },
            onRefreshGpsLocation: () async {
              await _refreshGpsLocation(centerMap: true, askPermission: true);
            },
            onCallPhone: (phone) => _nativeMonitor.openDialer(phone),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.satellite_alt_outlined),
            selectedIcon: Icon(Icons.satellite_alt_rounded),
            label: 'Harita',
          ),
          NavigationDestination(
            icon: Icon(
              Icons.health_and_safety_outlined,
              color: (_isWhistlePlaying || _isSosFlashActive || _isBleBroadcasting)
                  ? RadarColors.criticalRed
                  : null,
            ),
            selectedIcon: const Icon(Icons.health_and_safety_rounded),
            label: 'Acil & SOS',
          ),
          const NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Ayarlar',
          ),
        ],
      ),
    );
  }

  Widget _buildRadarTab() {
    if (_isInitialLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: RadarColors.liveGreen),
            SizedBox(height: 16),
            Text(
              'LIVING EARTH 3D SİSMİK HARİTA YÜKLENİYOR...',
              style: TextStyle(
                color: RadarColors.liveGreen,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    final filtered = _filteredEarthquakes;
    final selectedCity = _settings.selectedCity;

    return OrientationBuilder(
      builder: (context, orientation) {
        final isLandscape = orientation == Orientation.landscape;

        final mapEarthquakes = <Earthquake>[
          if (_focusedEarthquake != null &&
              !filtered.any((e) => e.id == _focusedEarthquake!.id))
            _focusedEarthquake!,
          ...filtered,
        ];

        final mapWidget = AnimatedBuilder(
          animation: _radarController,
          builder: (context, _) {
            return SeismicMapView(
              mapController: _mapController,
              earthquakes: mapEarthquakes,
              selectedCity: selectedCity,
              userLat: _settings.hasLiveGps ? _settings.gpsLat : null,
              userLon: _settings.hasLiveGps ? _settings.gpsLon : null,
              isGpsActive: _settings.hasLiveGps,
              focusedEarthquake: _focusedEarthquake,
              animationValue: _radarController.value,
              mapStyle: _mapStyle,
              showFaultLines: _settings.showFaultLines,
              alarmThreshold: _settings.effectiveAlarmThreshold,
              zeroUiMode: _settings.autoPilotMapEnabled,
              enableNetworkTiles: widget.enableNetworkTiles,
              weatherOverlay: _settings.weatherSatelliteOverlay,
              liveRadarTileTemplate: _outdoorWeather?.liveRadarTileTemplate,
              onStyleChanged: (style) => setState(() => _mapStyle = style),
              onToggleFaultLines: () {
                _updateSettings(
                  _settings.copyWith(showFaultLines: !_settings.showFaultLines),
                );
              },
              onOpenFullScreen: () => _openFullScreenLandscapeMap(),
              onOpenRubbleSos: () => _openRubbleSosCockpit(),
              onResetTurkeyView: _resetTurkeyMapView,
              onFocusMyLocation: _focusMyLocationOnMap,
              onFocusLatest: filtered.isNotEmpty
                  ? () => _focusEarthquakeOnMap(filtered.first)
                  : null,
              onEarthquakeTap: (eq) {
                _focusEarthquakeOnMap(eq);
                EarthquakeDetailSheet.show(
                  context,
                  earthquake: eq,
                  selectedCity: selectedCity,
                  userLat: _settings.effectiveLatitude,
                  userLon: _settings.effectiveLongitude,
                  locationLabel: _settings.effectiveLocationLabel,
                  soilBoostMmi: _settings.buildingProfile.soilAmplificationMmi,
                  onShowOnFullMap: () => _openFullScreenLandscapeMap(focus: eq),
                  onOpenRegionCamera: () => _openRegionCameraForEarthquake(eq),
                  onLogFelt: _logFeltEarthquake,
                );
              },
            );
          },
        );

        final feedColumn = Column(
          children: [
            if (!_settings.autoPilotMapEnabled && (_sourceTelemetry.isNotEmpty || _wsConnected)) ...[
              SourceTelemetryBar(
                wsConnected: _wsConnected,
                telemetry: _sourceTelemetry,
              ),
              const SizedBox(height: 5),
            ],
            if (_errorMessage != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: RadarColors.criticalRed.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: RadarColors.criticalRed.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: RadarColors.criticalRed, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(fontSize: 12, color: RadarColors.textPrimary),
                      ),
                    ),
                    TextButton(
                      onPressed: _refreshData,
                      child: const Text('Tekrar Dene'),
                    ),
                  ],
                ),
              ),
            if (!_settings.autoPilotMapEnabled) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _searchController,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'İl veya ilçe ara (örn. Muradiye, Van, İstanbul)...',
                          hintStyle: const TextStyle(fontSize: 12, color: RadarColors.textMuted),
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                          filled: true,
                          fillColor: RadarColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: RadarColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: RadarColors.border),
                          ),
                        ),
                        onChanged: (value) => setState(() => _searchQuery = value),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _magChip('Tümü', 0.0),
                                _magChip('2.5+', 2.5),
                                _magChip('3.0+', 3.0),
                                _magChip('3.5+', 3.5),
                                _magChip('4.0+', 4.0),
                                Container(
                                  width: 1,
                                  height: 18,
                                  margin: const EdgeInsets.symmetric(horizontal: 6),
                                  color: RadarColors.border,
                                ),
                                _regionChip('Yakınım', 'Yakınım <150km'),
                                _regionChip('Marmara', 'Marmara'),
                                _regionChip('Ege', 'Ege'),
                                _regionChip('Akdeniz', 'Akdeniz'),
                                _regionChip('Doğu', 'Doğu Anadolu'),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Son: $_lastUpdatedLabel',
                          style: const TextStyle(fontSize: 10.5, color: RadarColors.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
            ],
            Expanded(
              child: RefreshIndicator(
                color: RadarColors.liveGreen,
                backgroundColor: RadarColors.surfaceElevated,
                onRefresh: _refreshData,
                child: filtered.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 42),
                          const Icon(
                            Icons.check_circle_outline,
                            size: 42,
                            color: RadarColors.textMuted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _searchQuery.isNotEmpty
                                ? '"$_searchQuery" için eşleşen deprem kaydı yok.'
                                : _regionFilter != 'Tümü'
                                    ? '$_regionFilter bölgesinde M ≥ ${_settings.minDisplayMagnitude.toStringAsFixed(1)} deprem yok.'
                                    : 'Türkiye\'de M ≥ ${_settings.minDisplayMagnitude.toStringAsFixed(1)} deprem kaydı yok.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: RadarColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          return _buildEarthquakeCard(filtered[index]);
                        },
                      ),
              ),
            ),
          ],
        );

        if (isLandscape) {
          return Row(
            children: [
              Expanded(
                flex: 66,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 4, 8),
                  child: mapWidget,
                ),
              ),
              Expanded(flex: 34, child: feedColumn),
            ],
          );
        }

        final portraitMapHeight =
            (MediaQuery.sizeOf(context).height * 0.52).clamp(320.0, 480.0);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: SizedBox(
                height: _settings.autoPilotMapEnabled ? portraitMapHeight : 290,
                width: double.infinity,
                child: mapWidget,
              ),
            ),
            Expanded(child: feedColumn),
          ],
        );
      },
    );
  }

  Widget _magChip(String label, double value) {
    final selected = (_settings.minDisplayMagnitude - value).abs() < 0.01;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.black : RadarColors.textSecondary,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: RadarColors.liveGreen,
        backgroundColor: RadarColors.surface,
        side: BorderSide(
          color: selected ? RadarColors.liveGreen : RadarColors.border,
        ),
        visualDensity: VisualDensity.compact,
        onSelected: (_) {
          _updateSettings(_settings.copyWith(minDisplayMagnitude: value));
        },
      ),
    );
  }

  Widget _regionChip(String key, String label) {
    final selected = _regionFilter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.black : RadarColors.infoCyan,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: RadarColors.infoCyan,
        backgroundColor: RadarColors.surface,
        side: BorderSide(
          color: selected
              ? RadarColors.infoCyan
              : RadarColors.infoCyan.withValues(alpha: 0.45),
        ),
        visualDensity: VisualDensity.compact,
        onSelected: (_) {
          setState(() => _regionFilter = selected ? 'Tümü' : key);
        },
      ),
    );
  }

  Widget _buildEarthquakeCard(Earthquake eq) {
    final color = RadarColors.forMagnitude(eq.magnitude);
    final isAlertLevel = eq.magnitude >= _settings.effectiveAlarmThreshold;
    final isFocused = _focusedEarthquake?.id == eq.id;
    final city = _settings.selectedCity;
    final distanceKm = eq.distanceKmTo(
      _settings.effectiveLatitude,
      _settings.effectiveLongitude,
    );
    final locLabel = _settings.hasLiveGps ? 'Konumunuz' : city.name;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: isFocused
            ? color.withValues(alpha: 0.18)
            : isAlertLevel
                ? RadarColors.criticalRed.withValues(alpha: 0.12)
                : RadarColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(
            color: isFocused
                ? color
                : isAlertLevel
                    ? RadarColors.criticalRed.withValues(alpha: 0.55)
                    : RadarColors.border,
            width: isFocused ? 1.6 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            _focusEarthquakeOnMap(eq);
            EarthquakeDetailSheet.show(
              context,
              earthquake: eq,
              selectedCity: city,
              userLat: _settings.effectiveLatitude,
              userLon: _settings.effectiveLongitude,
              locationLabel: _settings.effectiveLocationLabel,
              soilBoostMmi: _settings.buildingProfile.soilAmplificationMmi,
              onShowOnFullMap: () => _openFullScreenLandscapeMap(focus: eq),
              onOpenRegionCamera: () => _openRegionCameraForEarthquake(eq),
              onLogFelt: _logFeltEarthquake,
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    eq.magnitude.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eq.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: RadarColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Derinlik: ${eq.depthKm.toStringAsFixed(1)} km  •  '
                        '$locLabel: ${distanceKm.round()} km  •  ${eq.providerLabel}',
                        style: const TextStyle(
                          color: RadarColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${eq.formattedTime}  •  ${eq.relativeTimeFrom(DateTime.now().toUtc())}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: RadarColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          if (eq.confirmedCount > 1) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: RadarColors.liveGreen.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: RadarColors.liveGreen.withValues(alpha: 0.5)),
                              ),
                              child: Text(
                                '${eq.confirmedCount}/4 ✓',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: RadarColors.liveGreen,
                                ),
                              ),
                            ),
                          ],
                          if (eq.isTsunamiRisk) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: RadarColors.criticalRed.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: RadarColors.criticalRed),
                              ),
                              child: const Text(
                                '🌊 TSUNAMİ',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: RadarColors.criticalRed,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Haritada Nokta Atışı Yakınlaştır',
                  onPressed: () => _focusEarthquakeOnMap(eq),
                  icon: Icon(
                    Icons.my_location_rounded,
                    size: 19,
                    color: isFocused ? RadarColors.liveGreen : RadarColors.infoCyan,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
