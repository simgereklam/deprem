// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../theme/radar_theme.dart';

/// Harita katman görünüm seçenekleri.
enum SeismicMapStyle {
  satellite('Uydu', Icons.satellite_alt_rounded),
  dark('Karanlık', Icons.dark_mode_rounded),
  terrain('Bölge', Icons.map_rounded);

  final String label;
  final IconData icon;

  const SeismicMapStyle(this.label, this.icon);
}

/// Gerçek kuş bakışı uydu, karanlık radar ve bölge/ilçe etiketli Türkiye sismik haritası.
class SeismicMapView extends StatelessWidget {
  final MapController mapController;
  final List<Earthquake> earthquakes;
  final TurkishCity selectedCity;
  final Earthquake? focusedEarthquake;
  final double animationValue;
  final SeismicMapStyle mapStyle;
  final bool showFaultLines;
  final double alarmThreshold;
  final bool isFullScreen;
  final bool enableNetworkTiles;
  final ValueChanged<Earthquake>? onEarthquakeTap;
  final ValueChanged<SeismicMapStyle>? onStyleChanged;
  final VoidCallback? onToggleFaultLines;
  final VoidCallback? onOpenFullScreen;
  final VoidCallback? onResetTurkeyView;
  final VoidCallback? onFocusLatest;

  static const LatLng turkeyCenter = LatLng(39.05, 35.25);
  static const double turkeyDefaultZoom = 5.45;
  static const double pinpointZoom = 11.2;

  // Gerçek GPS koordinatlarıyla Türkiye ana aktif fay hatları
  static const List<LatLng> _kafFault = [
    LatLng(40.58, 26.20),
    LatLng(40.75, 27.55),
    LatLng(40.82, 28.85),
    LatLng(40.72, 29.95),
    LatLng(40.75, 31.45),
    LatLng(40.86, 33.10),
    LatLng(40.92, 34.85),
    LatLng(40.74, 36.45),
    LatLng(40.25, 38.10),
    LatLng(39.75, 39.55),
    LatLng(39.25, 40.95),
  ];

  static const List<LatLng> _dafFault = [
    LatLng(39.25, 40.95),
    LatLng(38.90, 40.30),
    LatLng(38.58, 39.35),
    LatLng(38.22, 38.55),
    LatLng(37.75, 37.65),
    LatLng(37.25, 36.85),
    LatLng(36.55, 36.35),
    LatLng(36.02, 36.10),
  ];

  static const List<List<LatLng>> _bafFaults = [
    [
      LatLng(38.62, 27.15),
      LatLng(38.52, 28.05),
      LatLng(38.30, 28.85),
      LatLng(37.85, 29.25),
    ],
    [
      LatLng(37.85, 27.30),
      LatLng(37.82, 28.15),
      LatLng(37.78, 29.10),
      LatLng(37.55, 30.15),
    ],
    [
      LatLng(39.55, 26.85),
      LatLng(39.30, 27.85),
      LatLng(39.05, 28.85),
    ],
  ];

  const SeismicMapView({
    super.key,
    required this.mapController,
    required this.earthquakes,
    required this.selectedCity,
    this.focusedEarthquake,
    required this.animationValue,
    required this.mapStyle,
    required this.showFaultLines,
    required this.alarmThreshold,
    this.isFullScreen = false,
    this.enableNetworkTiles = true,
    this.onEarthquakeTap,
    this.onStyleChanged,
    this.onToggleFaultLines,
    this.onOpenFullScreen,
    this.onResetTurkeyView,
    this.onFocusLatest,
  });

  List<Widget> _buildTileLayers() {
    if (!enableNetworkTiles) return const [];

    switch (mapStyle) {
      case SeismicMapStyle.satellite:
        return [
          // Kuş bakışı gerçek uydu görüntüsü (Esri World Imagery - API anahtarı gerektirmez)
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'com.simgereklam.deprem_uyari_sistemi',
            maxNativeZoom: 17,
            maxZoom: 18,
          ),
          // Şeffaf yol ağı katmanı
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'com.simgereklam.deprem_uyari_sistemi',
            maxNativeZoom: 17,
            maxZoom: 18,
          ),
          // Şeffaf il, ilçe, bölge ve sınır isimleri katmanı
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'com.simgereklam.deprem_uyari_sistemi',
            maxNativeZoom: 17,
            maxZoom: 18,
          ),
        ];
      case SeismicMapStyle.dark:
        return [
          // Koyu siber radar tabanı (Esri Dark Gray Canvas - API anahtarı gerektirmez)
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'com.simgereklam.deprem_uyari_sistemi',
            maxNativeZoom: 16,
            maxZoom: 18,
          ),
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'com.simgereklam.deprem_uyari_sistemi',
            maxNativeZoom: 16,
            maxZoom: 18,
          ),
        ];
      case SeismicMapStyle.terrain:
        return [
          // Detaylı Türkçe il, ilçe, köy ve sokak haritası (OpenStreetMap - API anahtarı gerektirmez)
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.simgereklam.deprem_uyari_sistemi',
            maxNativeZoom: 19,
            maxZoom: 19,
          ),
        ];
    }
  }

  List<Polyline> _buildPolylines() {
    final lines = <Polyline>[];

    if (showFaultLines) {
      lines.add(
        Polyline(
          points: _kafFault,
          color: RadarColors.warningAmber.withValues(alpha: 0.85),
          strokeWidth: 2.6,
        ),
      );
      lines.add(
        Polyline(
          points: _dafFault,
          color: RadarColors.warningAmber.withValues(alpha: 0.85),
          strokeWidth: 2.6,
        ),
      );
      for (final branch in _bafFaults) {
        lines.add(
          Polyline(
            points: branch,
            color: RadarColors.warningAmber.withValues(alpha: 0.72),
            strokeWidth: 2.0,
          ),
        );
      }
    }

    // Odaklanan deprem varsa seçili şehirle arasındaki mesafe hattını çiz
    if (focusedEarthquake != null) {
      lines.add(
        Polyline(
          points: [
            LatLng(selectedCity.latitude, selectedCity.longitude),
            LatLng(focusedEarthquake!.latitude, focusedEarthquake!.longitude),
          ],
          color: RadarColors.liveGreen.withValues(alpha: 0.85),
          strokeWidth: 2.2,
          pattern: const StrokePattern.dotted(spacingFactor: 2.2),
        ),
      );
    }

    return lines;
  }

  List<CircleMarker> _buildShockwaveCircles() {
    final circles = <CircleMarker>[];
    if (earthquakes.isEmpty) return circles;

    final pulseTargets = <Earthquake>{
      earthquakes.first,
      if (focusedEarthquake != null) focusedEarthquake!,
      ...earthquakes.where((e) => e.magnitude >= alarmThreshold).take(4),
    };

    for (final eq in pulseTargets) {
      final color = RadarColors.forMagnitude(eq.magnitude);
      final baseRadius = 14.0 + eq.magnitude * 3.5;
      final waveRadius = baseRadius + 38.0 * animationValue;
      final alpha = (1.0 - animationValue).clamp(0.0, 1.0);

      circles.add(
        CircleMarker(
          point: LatLng(eq.latitude, eq.longitude),
          radius: waveRadius,
          useRadiusInMeter: false,
          color: color.withValues(alpha: alpha * 0.14),
          borderColor: color.withValues(alpha: alpha * 0.9),
          borderStrokeWidth: 2.0,
        ),
      );
    }

    return circles;
  }

  List<Marker> _buildMarkers() {
    final markers = <Marker>[];

    // Kullanıcının referans şehir işareti
    markers.add(
      Marker(
        point: LatLng(selectedCity.latitude, selectedCity.longitude),
        width: 94,
        height: 36,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: RadarColors.background.withValues(alpha: 0.86),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: RadarColors.liveGreen, width: 1.2),
              ),
              child: Text(
                selectedCity.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: RadarColors.liveGreen,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: RadarColors.liveGreen,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.8),
              ),
            ),
          ],
        ),
      ),
    );

    // Deprem işaretçileri (eskiden yeniye çizilir, en son / odaklanan üstte kalır)
    for (var i = earthquakes.length - 1; i >= 0; i--) {
      final eq = earthquakes[i];
      final isFocused = focusedEarthquake?.id == eq.id;
      final color = RadarColors.forMagnitude(eq.magnitude);
      final size = _markerSize(eq.magnitude, isFocused: isFocused);

      markers.add(
        Marker(
          point: LatLng(eq.latitude, eq.longitude),
          width: isFocused ? 150 : size + 8,
          height: isFocused ? size + 30 : size + 8,
          alignment: Alignment.center,
          child: GestureDetector(
            onTap: () => onEarthquakeTap?.call(eq),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isFocused)
                  Container(
                    margin: const EdgeInsets.only(bottom: 3),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: RadarColors.background.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: color, width: 1.3),
                    ),
                    child: Text(
                      eq.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: isFocused ? 0.96 : 0.88),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isFocused ? Colors.white : Colors.black.withValues(alpha: 0.6),
                      width: isFocused ? 2.4 : 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.65),
                        blurRadius: isFocused ? 12 : 6,
                        spreadRadius: isFocused ? 2 : 0,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    eq.magnitude.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: size >= 34 ? 11.5 : 9.5,
                      fontWeight: FontWeight.w900,
                      color: eq.magnitude >= 4.0 ? Colors.white : Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return markers;
  }

  double _markerSize(double mag, {required bool isFocused}) {
    final base = mag >= 5.0
        ? 36.0
        : mag >= 4.0
            ? 31.0
            : mag >= 3.0
                ? 26.0
                : 22.0;
    return isFocused ? base + 5.0 : base;
  }

  void _zoomBy(double delta) {
    try {
      final cam = mapController.camera;
      final nextZoom = (cam.zoom + delta).clamp(4.5, 17.0);
      mapController.move(cam.center, nextZoom);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final initialCenter = focusedEarthquake != null
        ? LatLng(focusedEarthquake!.latitude, focusedEarthquake!.longitude)
        : turkeyCenter;
    final initialZoom = focusedEarthquake != null ? pinpointZoom : turkeyDefaultZoom;

    final mapContent = Stack(
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: initialCenter,
            initialZoom: initialZoom,
            minZoom: 4.5,
            maxZoom: 17.5,
            backgroundColor: const Color(0xFF070C15),
          ),
          children: [
            ..._buildTileLayers(),
            PolylineLayer(polylines: _buildPolylines()),
            CircleLayer(circles: _buildShockwaveCircles()),
            MarkerLayer(markers: _buildMarkers()),
          ],
        ),

        // Sol üst: Kuş bakışı durum etiketi (sadece gömülü görünümde)
        if (!isFullScreen)
          Positioned(
            top: 8,
            left: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: RadarColors.background.withValues(alpha: 0.84),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: RadarColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: RadarColors.liveGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${mapStyle.label.toUpperCase()} • ${earthquakes.length} KAYIT',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: RadarColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Sağ üst: Katman seçici + Fay + Yatay Tam Ekran butonu (gömülü modda)
        if (!isFullScreen)
          Positioned(
            top: 8,
            right: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onStyleChanged != null)
                  _mapChipButton(
                    icon: mapStyle.icon,
                    label: mapStyle.label,
                    active: true,
                    activeColor: RadarColors.infoCyan,
                    onTap: () {
                      final nextIndex =
                          (SeismicMapStyle.values.indexOf(mapStyle) + 1) %
                              SeismicMapStyle.values.length;
                      onStyleChanged!(SeismicMapStyle.values[nextIndex]);
                    },
                  ),
                const SizedBox(width: 5),
                if (onToggleFaultLines != null)
                  _mapChipButton(
                    icon: Icons.timeline,
                    label: 'Fay',
                    active: showFaultLines,
                    activeColor: RadarColors.warningAmber,
                    onTap: onToggleFaultLines!,
                  ),
                const SizedBox(width: 5),
                if (onOpenFullScreen != null)
                  _mapChipButton(
                    icon: Icons.screen_rotation_rounded,
                    label: 'Yatay Tam Ekran',
                    active: true,
                    activeColor: RadarColors.liveGreen,
                    onTap: onOpenFullScreen!,
                  ),
              ],
            ),
          ),

        // Sağ alt: Yakınlaştır / Uzaklaştır / Son Deprem / Türkiye
        Positioned(
          right: 10,
          bottom: isFullScreen ? 84 : 10,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _circleControl(Icons.add, 'Yakınlaştır', () => _zoomBy(1.4)),
              const SizedBox(height: 6),
              _circleControl(Icons.remove, 'Uzaklaştır', () => _zoomBy(-1.4)),
              if (onFocusLatest != null && earthquakes.isNotEmpty) ...[
                const SizedBox(height: 6),
                _circleControl(
                  Icons.my_location_rounded,
                  'Son Depreme Nokta Atışı Git',
                  onFocusLatest!,
                  highlightColor: RadarColors.criticalRed,
                ),
              ],
              if (onResetTurkeyView != null) ...[
                const SizedBox(height: 6),
                _circleControl(
                  Icons.public_rounded,
                  'Tüm Türkiye',
                  onResetTurkeyView!,
                ),
              ],
            ],
          ),
        ),

        // Sol alt: Şiddet renk skalası (gömülü modda)
        if (!isFullScreen)
          Positioned(
            left: 8,
            bottom: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: RadarColors.background.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _legendDot(RadarColors.infoCyan, '<3'),
                    const SizedBox(width: 7),
                    _legendDot(RadarColors.warningAmber, '3+'),
                    const SizedBox(width: 7),
                    _legendDot(const Color(0xFFFF5A36), '4+'),
                    const SizedBox(width: 7),
                    _legendDot(RadarColors.criticalRed, '5+'),
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    if (isFullScreen) {
      return mapContent;
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF070C15),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: RadarColors.border, width: 1.4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: mapContent,
      ),
    );
  }

  Widget _mapChipButton({
    required IconData icon,
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: active
          ? RadarColors.background.withValues(alpha: 0.88)
          : RadarColors.background.withValues(alpha: 0.72),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: active ? activeColor.withValues(alpha: 0.8) : RadarColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: active ? activeColor : RadarColors.textMuted),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: active ? activeColor : RadarColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleControl(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    Color? highlightColor,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: RadarColors.background.withValues(alpha: 0.86),
        shape: CircleBorder(
          side: BorderSide(
            color: (highlightColor ?? RadarColors.border).withValues(alpha: 0.85),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              icon,
              size: 18,
              color: highlightColor ?? RadarColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: const TextStyle(fontSize: 9.5, color: RadarColors.textSecondary),
        ),
      ],
    );
  }
}
