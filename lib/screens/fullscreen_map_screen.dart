// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../theme/radar_theme.dart';
import '../widgets/earthquake_detail_sheet.dart';
import '../widgets/seismic_map_view.dart';

/// Telefonu yatay tam ekrana kilitleyerek tüm ekranı %100 kaplayan kuş bakışı deprem haritası.
class FullScreenMapScreen extends StatefulWidget {
  final List<Earthquake> earthquakes;
  final TurkishCity selectedCity;
  final Earthquake? initialFocus;
  final SeismicMapStyle initialStyle;
  final bool showFaultLines;
  final double alarmThreshold;
  final Future<void> Function()? onRefresh;

  const FullScreenMapScreen({
    super.key,
    required this.earthquakes,
    required this.selectedCity,
    this.initialFocus,
    this.initialStyle = SeismicMapStyle.satellite,
    this.showFaultLines = true,
    this.alarmThreshold = 4.5,
    this.onRefresh,
  });

  @override
  State<FullScreenMapScreen> createState() => _FullScreenMapScreenState();
}

class _FullScreenMapScreenState extends State<FullScreenMapScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late final AnimationController _pulseController;
  late SeismicMapStyle _mapStyle;
  late bool _showFaultLines;
  Earthquake? _focused;
  bool _showBottomStrip = true;

  @override
  void initState() {
    super.initState();
    _mapStyle = widget.initialStyle;
    _showFaultLines = widget.showFaultLines;
    _focused = widget.initialFocus ?? (widget.earthquakes.isNotEmpty ? widget.earthquakes.first : null);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    // Yatay tam ekran modunu etkinleştir
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    // Çıkarken ekran yönünü ve sistem çubuklarını normale döndür
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _flyToEarthquake(Earthquake eq, {double zoom = SeismicMapView.pinpointZoom}) {
    setState(() => _focused = eq);
    try {
      _mapController.move(LatLng(eq.latitude, eq.longitude), zoom);
    } catch (_) {}
  }

  void _resetTurkey() {
    setState(() => _focused = null);
    try {
      _mapController.move(SeismicMapView.turkeyCenter, 6.2);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final activeEq = _focused;

    return Scaffold(
      backgroundColor: const Color(0xFF060B13),
      body: Stack(
        children: [
          // %100 Tam Ekran Kuş Bakışı Harita
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                return SeismicMapView(
                  mapController: _mapController,
                  earthquakes: widget.earthquakes,
                  selectedCity: widget.selectedCity,
                  focusedEarthquake: _focused,
                  animationValue: _pulseController.value,
                  mapStyle: _mapStyle,
                  showFaultLines: _showFaultLines,
                  alarmThreshold: widget.alarmThreshold,
                  isFullScreen: true,
                  onEarthquakeTap: (eq) => _flyToEarthquake(eq),
                  onFocusLatest: widget.earthquakes.isNotEmpty
                      ? () => _flyToEarthquake(widget.earthquakes.first)
                      : null,
                  onResetTurkeyView: _resetTurkey,
                );
              },
            ),
          ),

          // Üst şeffaf komuta şeridi
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  _pillButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Geri',
                    color: Colors.white,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  // Katman seçici (Uydu / Karanlık / Bölge)
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: RadarColors.background.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: RadarColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: SeismicMapStyle.values.map((style) {
                        final selected = style == _mapStyle;
                        return InkWell(
                          borderRadius: BorderRadius.circular(7),
                          onTap: () => setState(() => _mapStyle = style),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: selected
                                  ? RadarColors.liveGreen.withValues(alpha: 0.22)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  style.icon,
                                  size: 14,
                                  color: selected ? RadarColors.liveGreen : RadarColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  style.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: selected ? RadarColors.liveGreen : RadarColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _pillButton(
                    icon: Icons.timeline,
                    label: 'Fay Hatları',
                    color: _showFaultLines ? RadarColors.warningAmber : RadarColors.textSecondary,
                    onTap: () => setState(() => _showFaultLines = !_showFaultLines),
                  ),
                  const Spacer(),
                  _pillButton(
                    icon: _showBottomStrip ? Icons.visibility_off_rounded : Icons.list_rounded,
                    label: _showBottomStrip ? 'Şeridi Gizle' : 'Depremler',
                    color: RadarColors.infoCyan,
                    onTap: () => setState(() => _showBottomStrip = !_showBottomStrip),
                  ),
                ],
              ),
            ),
          ),

          // Sol üstte odaklanan depremin canlı bilgi kartı
          if (activeEq != null)
            Positioned(
              top: 62,
              left: 12,
              child: SafeArea(
                bottom: false,
                child: Material(
                  color: RadarColors.background.withValues(alpha: 0.88),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: RadarColors.forMagnitude(activeEq.magnitude).withValues(alpha: 0.8),
                      width: 1.4,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => EarthquakeDetailSheet.show(
                      context,
                      earthquake: activeEq,
                      selectedCity: widget.selectedCity,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: RadarColors.forMagnitude(activeEq.magnitude)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              activeEq.magnitude.toStringAsFixed(1),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: RadarColors.forMagnitude(activeEq.magnitude),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 230),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  activeEq.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Derinlik: ${activeEq.depthKm.toStringAsFixed(1)} km • '
                                  '${widget.selectedCity.name}: '
                                  '${activeEq.distanceKmTo(widget.selectedCity.latitude, widget.selectedCity.longitude).round()} km',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: RadarColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  '${activeEq.formattedTime} • ${activeEq.providerLabel} • Detay için dokun',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: RadarColors.infoCyan,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Alt: Yatay kaydırılabilir hızlı nokta atışı deprem şeridi
          if (_showBottomStrip && widget.earthquakes.isNotEmpty)
            Positioned(
              left: 12,
              right: 12,
              bottom: 10,
              child: SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.earthquakes.length.clamp(0, 25),
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final eq = widget.earthquakes[index];
                    final isSelected = _focused?.id == eq.id;
                    final color = RadarColors.forMagnitude(eq.magnitude);
                    return Material(
                      color: isSelected
                          ? color.withValues(alpha: 0.24)
                          : RadarColors.background.withValues(alpha: 0.86),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected ? color : RadarColors.border,
                          width: isSelected ? 1.8 : 1.0,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _flyToEarthquake(eq),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                eq.magnitude.toStringAsFixed(1),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: color,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 165),
                                    child: Text(
                                      eq.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${eq.formattedTime} • ${eq.depthKm.toStringAsFixed(1)} km',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: RadarColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pillButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: RadarColors.background.withValues(alpha: 0.86),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: RadarColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
