import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/earthquake.dart';
import '../services/alarm_service.dart';
import '../services/earthquake_service.dart';
import '../services/native_monitor_service.dart';
import '../services/settings_service.dart';
import '../theme/radar_theme.dart';
import '../widgets/earthquake_detail_sheet.dart';
import '../widgets/turkey_radar_map.dart';
import 'emergency_alert_screen.dart';
import 'emergency_tools_tab.dart';
import 'settings_tab.dart';

/// Anadolu Deprem Radarı ana kontrol ekranı.
class RadarHomeScreen extends StatefulWidget {
  final EarthquakeService? earthquakeService;
  final SettingsService? settingsService;
  final AlarmService? alarmService;
  final NativeMonitorService? nativeMonitorService;

  const RadarHomeScreen({
    super.key,
    this.earthquakeService,
    this.settingsService,
    this.alarmService,
    this.nativeMonitorService,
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
  late final bool _ownsEarthquakeService;
  late final bool _ownsAlarmService;

  late final AnimationController _radarController;
  final TextEditingController _searchController = TextEditingController();

  AppSettings _settings = const AppSettings();
  NativeMonitorStatus _monitorStatus = const NativeMonitorStatus();
  List<Earthquake> _allEarthquakes = [];
  EarthquakeProvider _activeProvider = EarthquakeProvider.kandilli;
  bool _usedFallback = false;
  DateTime? _lastUpdatedUtc;
  String? _errorMessage;
  bool _isInitialLoading = true;
  bool _isRefreshing = false;

  int _selectedTab = 0;
  String _searchQuery = '';
  bool _isWhistlePlaying = false;
  bool _alertDialogOpen = false;

  // Canlı donanım sismografı verisi
  final List<double> _seismographSamples = List<double>.filled(60, 0.0, growable: true);
  double _currentG = 0.0;
  StreamSubscription<double>? _seismographSub;

  // İlk yüklemede eski depremlerin yanlış alarm tetiklemesini önlemek için takip kümesi.
  bool _hasSeededHistory = false;
  final Set<String> _seenIds = <String>{};
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsEarthquakeService = widget.earthquakeService == null;
    _ownsAlarmService = widget.alarmService == null;
    _earthquakeService = widget.earthquakeService ?? EarthquakeService();
    _settingsService = widget.settingsService ?? SettingsService();
    _alarmService = widget.alarmService ?? AlarmService();
    _nativeMonitor = widget.nativeMonitorService ?? NativeMonitorService();

    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _bootstrap();
    _startSeismographListener();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNativeStatus();
    }
  }

  void _startSeismographListener() {
    _seismographSub = _nativeMonitor.seismographStream().listen(
      (gForce) {
        if (!mounted) return;
        setState(() {
          _currentG = gForce;
          if (_seismographSamples.length >= 60) {
            _seismographSamples.removeAt(0);
          }
          _seismographSamples.add(gForce);
        });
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

    // Android 13+ bildirim izni ve 7/24 arka plan servisini senkronize et
    await _nativeMonitor.requestNotificationPermission();
    await _nativeMonitor.syncConfig(loaded);
    await _refreshNativeStatus();
    await _refreshData();
    _restartPollingTimer();
  }

  Future<void> _refreshNativeStatus() async {
    final status = await _nativeMonitor.getStatus();
    if (!mounted) return;
    setState(() {
      _monitorStatus = status;
    });
  }

  void _restartPollingTimer() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      Duration(seconds: _settings.refreshSeconds),
      (_) => _refreshData(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _seismographSub?.cancel();
    _radarController.dispose();
    _searchController.dispose();
    if (_ownsEarthquakeService) {
      _earthquakeService.dispose();
    }
    if (_ownsAlarmService) {
      _alarmService.dispose();
    }
    super.dispose();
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
            }
          }
        }
      }

      setState(() {
        _allEarthquakes = result.earthquakes;
        _activeProvider = result.activeProvider;
        _usedFallback = result.usedFallback;
        _lastUpdatedUtc = result.fetchedAtUtc;
        _errorMessage = null;
        _isInitialLoading = false;
      });

      if (alarmCandidate != null) {
        _triggerEmergencyAlert(alarmCandidate, isTest: false);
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

  bool _shouldTriggerAlarm(Earthquake eq) {
    if (eq.magnitude < _settings.alarmThreshold) return false;
    if (_settings.onlyNearCityAlarm) {
      final city = _settings.selectedCity;
      final distance = eq.distanceKmTo(city.latitude, city.longitude);
      return distance <= _settings.alarmRadiusKm;
    }
    return true;
  }

  Future<void> _triggerEmergencyAlert(
    Earthquake earthquake, {
    required bool isTest,
  }) async {
    if (!mounted || _alertDialogOpen) return;
    _alertDialogOpen = true;

    await _alarmService.startSiren(
      playSound: _settings.soundEnabled,
      vibrate: _settings.vibrationEnabled,
    );

    if (!mounted) {
      _alertDialogOpen = false;
      return;
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Sismik Uyarı',
      pageBuilder: (context, _, __) {
        return EmergencyAlertScreen(
          earthquake: earthquake,
          selectedCity: _settings.selectedCity,
          isTestAlert: isTest,
          onSilence: () {
            _alarmService.stopSiren();
            _nativeMonitor.stopNativeAlarm();
          },
        );
      },
    );

    await _alarmService.stopSiren();
    await _nativeMonitor.stopNativeAlarm();
    _alertDialogOpen = false;
  }

  void _handleTestAlarm() {
    final city = _settings.selectedCity;
    final sample = Earthquake(
      id: 'test_${DateTime.now().millisecondsSinceEpoch}',
      title: '${city.name.toUpperCase()} AÇIKLARI (TEST)',
      magnitude: _settings.alarmThreshold,
      depthKm: 8.4,
      latitude: city.latitude,
      longitude: city.longitude,
      dateTime: DateTime.now().toUtc(),
      provider: _activeProvider.apiKey,
    );
    _triggerEmergencyAlert(sample, isTest: true);
  }

  Future<void> _handleTestNativeAlarm() async {
    await _nativeMonitor.requestNotificationPermission();
    await _nativeMonitor.syncConfig(_settings);
    await _nativeMonitor.triggerNativeTestAlarm();
    await _refreshNativeStatus();
  }

  Future<void> _handleStopNativeAlarm() async {
    await _alarmService.stopSiren();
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

  Future<void> _updateSettings(AppSettings updated) async {
    final providerChanged = updated.provider != _settings.provider;
    final intervalChanged = updated.refreshSeconds != _settings.refreshSeconds;

    setState(() {
      _settings = updated;
    });
    await _settingsService.save(updated);
    await _nativeMonitor.syncConfig(updated);
    await _refreshNativeStatus();

    if (intervalChanged) {
      _restartPollingTimer();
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

  List<Earthquake> get _filteredEarthquakes {
    final q = _normTr(_searchQuery);
    return _allEarthquakes.where((eq) {
      if (eq.magnitude < _settings.minDisplayMagnitude) return false;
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
                  _settings.backgroundMonitorEnabled
                      ? '7/24 Arka Plan Koruması Açık'
                      : 'Türkiye Anlık Deprem Takibi',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: _settings.backgroundMonitorEnabled
                        ? RadarColors.liveGreen
                        : RadarColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: (_errorMessage == null
                      ? RadarColors.liveGreen
                      : RadarColors.warningAmber)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (_errorMessage == null
                        ? RadarColors.liveGreen
                        : RadarColors.warningAmber)
                    .withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _errorMessage == null ? Icons.wifi_tethering : Icons.wifi_off,
                  size: 13,
                  color: _errorMessage == null
                      ? RadarColors.liveGreen
                      : RadarColors.warningAmber,
                ),
                const SizedBox(width: 4),
                Text(
                  _usedFallback
                      ? '${_activeProvider.label} (Yedek)'
                      : _activeProvider.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _errorMessage == null
                        ? RadarColors.liveGreen
                        : RadarColors.warningAmber,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Verileri Yenile',
            onPressed: _refreshData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          _buildRadarTab(),
          EmergencyToolsTab(
            isWhistlePlaying: _isWhistlePlaying,
            onToggleWhistle: _toggleWhistle,
            onTestAlarm: _handleTestAlarm,
            onTestNativeAlarm: _handleTestNativeAlarm,
            onStopNativeAlarm: _handleStopNativeAlarm,
            monitorStatus: _monitorStatus,
            backgroundEnabled: _settings.backgroundMonitorEnabled,
            nightGuardEnabled: _settings.nightGuardEnabled,
            nightGuardThresholdG: _settings.nightGuardThresholdG,
            seismographSamples: _seismographSamples,
            currentG: _currentG,
            onToggleNightGuard: (enabled) => _updateSettings(
              _settings.copyWith(nightGuardEnabled: enabled),
            ),
            onRequestNotificationPermission: () async {
              await _nativeMonitor.requestNotificationPermission();
              await _refreshNativeStatus();
            },
            onRequestBatteryExemption: () async {
              await _nativeMonitor.requestIgnoreBatteryOptimizations();
              await _refreshNativeStatus();
            },
          ),
          SettingsTab(
            settings: _settings,
            monitorStatus: _monitorStatus,
            onChanged: _updateSettings,
            onTestAlarm: _handleTestAlarm,
            onTestNativeAlarm: _handleTestNativeAlarm,
            onRequestNotificationPermission: () async {
              await _nativeMonitor.requestNotificationPermission();
              await _refreshNativeStatus();
            },
            onRequestBatteryExemption: () async {
              await _nativeMonitor.requestIgnoreBatteryOptimizations();
              await _refreshNativeStatus();
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.radar_outlined),
            selectedIcon: Icon(Icons.radar_rounded),
            label: 'Radar',
          ),
          NavigationDestination(
            icon: Icon(
              Icons.health_and_safety_outlined,
              color: _isWhistlePlaying ? RadarColors.criticalRed : null,
            ),
            selectedIcon: const Icon(Icons.health_and_safety_rounded),
            label: 'Acil Durum',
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
              'SİSMİK RADAR BAŞLATILIYOR...',
              style: TextStyle(
                color: RadarColors.liveGreen,
                letterSpacing: 1.8,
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

    return Column(
      children: [
        if (_errorMessage != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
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

        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: SizedBox(
            height: 230,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _radarController,
              builder: (context, _) {
                return TurkeyRadarMap(
                  earthquakes: filtered,
                  selectedCity: selectedCity,
                  animationValue: _radarController.value,
                  showFaultLines: _settings.showFaultLines,
                  alarmThreshold: _settings.alarmThreshold,
                  onToggleFaultLines: () {
                    _updateSettings(
                      _settings.copyWith(showFaultLines: !_settings.showFaultLines),
                    );
                  },
                  onEarthquakeTap: (eq) {
                    EarthquakeDetailSheet.show(
                      context,
                      earthquake: eq,
                      selectedCity: selectedCity,
                    );
                  },
                );
              },
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            children: [
              SizedBox(
                height: 40,
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'İl veya bölge ara (örn. Balıkesir, Van, Ege)...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: RadarColors.textMuted),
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
              const SizedBox(height: 8),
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
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Son: $_lastUpdatedLabel',
                    style: const TextStyle(
                      fontSize: 11,
                      color: RadarColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        Expanded(
          child: RefreshIndicator(
            color: RadarColors.liveGreen,
            backgroundColor: RadarColors.surfaceElevated,
            onRefresh: _refreshData,
            child: filtered.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 54),
                      const Icon(
                        Icons.check_circle_outline,
                        size: 46,
                        color: RadarColors.textMuted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _searchQuery.isNotEmpty
                            ? '"$_searchQuery" için eşleşen deprem kaydı yok.'
                            : 'M ≥ ${_settings.minDisplayMagnitude.toStringAsFixed(1)} filtre kriterine uyan deprem yok.',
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
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final eq = filtered[index];
                      return _buildEarthquakeCard(eq);
                    },
                  ),
          ),
        ),
      ],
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

  Widget _buildEarthquakeCard(Earthquake eq) {
    final color = RadarColors.forMagnitude(eq.magnitude);
    final isAlertLevel = eq.magnitude >= _settings.alarmThreshold;
    final city = _settings.selectedCity;
    final distanceKm = eq.distanceKmTo(city.latitude, city.longitude);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: isAlertLevel
            ? RadarColors.criticalRed.withValues(alpha: 0.12)
            : RadarColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(
            color: isAlertLevel
                ? RadarColors.criticalRed.withValues(alpha: 0.55)
                : RadarColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            EarthquakeDetailSheet.show(
              context,
              earthquake: eq,
              selectedCity: city,
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    eq.magnitude.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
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
                      const SizedBox(height: 4),
                      Text(
                        'Derinlik: ${eq.depthKm.toStringAsFixed(1)} km  •  '
                        '${city.name}: ${distanceKm.round()} km',
                        style: const TextStyle(
                          color: RadarColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${eq.formattedTime}  •  ${eq.relativeTimeFrom(DateTime.now().toUtc())}',
                        style: const TextStyle(
                          color: RadarColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: isAlertLevel ? RadarColors.criticalRed : RadarColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
