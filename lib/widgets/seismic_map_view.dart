import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../services/weather_service.dart';
import '../theme/radar_theme.dart';

/// Harita katman görünüm seçenekleri.
enum SeismicMapStyle {
  satellite('Uydu HD', Icons.satellite_alt_rounded),
  terrain('Sokak HD', Icons.map_rounded),
  dark('Karanlık', Icons.dark_mode_rounded);

  final String label;
  final IconData icon;

  const SeismicMapStyle(this.label, this.icon);
}

/// Gerçek Ultra-HD (zoom 20) uydu + sokak/bina + canlı meteoroloji uydusu (Meteosat + RainViewer) radar haritası.
class SeismicMapView extends StatelessWidget {
  final MapController mapController;
  final List<Earthquake> earthquakes;
  final TurkishCity selectedCity;
  final double? userLat;
  final double? userLon;
  final bool isGpsActive;
  final Earthquake? focusedEarthquake;
  final double animationValue;
  final SeismicMapStyle mapStyle;
  final bool showFaultLines;
  final double alarmThreshold;
  final bool isFullScreen;
  final bool zeroUiMode;
  final bool enableNetworkTiles;
  final WeatherSatelliteOverlay weatherOverlay;
  final String? liveRadarTileTemplate;
  final ValueChanged<Earthquake>? onEarthquakeTap;
  final ValueChanged<SeismicMapStyle>? onStyleChanged;
  final VoidCallback? onToggleFaultLines;
  final VoidCallback? onOpenFullScreen;
  final VoidCallback? onOpenRubbleSos;
  final VoidCallback? onResetTurkeyView;
  final VoidCallback? onFocusLatest;
  final VoidCallback? onFocusMyLocation;

  static const LatLng turkeyCenter = LatLng(39.05, 35.25);
  static const double turkeyDefaultZoom = 5.45;
  static const double pinpointZoom = 10.6;

  /// flutter_map 7.x TileLayer yapıcısı headers haritasına putIfAbsent uygular ve dispose() sırasında
  /// tileProvider'ı kapatır; bu yüzden her katman için yeni ve değiştirilebilir (mutable) bir Map oluşturulur.
  static NetworkTileProvider _makeBrowserTileProvider() => NetworkTileProvider(
        headers: <String, String>{
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
          'Accept-Language': 'tr-TR,tr;q=0.9',
        },
      );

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
    this.userLat,
    this.userLon,
    this.isGpsActive = false,
    this.focusedEarthquake,
    required this.animationValue,
    required this.mapStyle,
    required this.showFaultLines,
    required this.alarmThreshold,
    this.isFullScreen = false,
    this.zeroUiMode = true,
    this.enableNetworkTiles = true,
    this.weatherOverlay = WeatherSatelliteOverlay.both,
    this.liveRadarTileTemplate,
    this.onEarthquakeTap,
    this.onStyleChanged,
    this.onToggleFaultLines,
    this.onOpenFullScreen,
    this.onOpenRubbleSos,
    this.onResetTurkeyView,
    this.onFocusLatest,
    this.onFocusMyLocation,
  });

  LatLng get _effectiveUserPoint => LatLng(
        userLat ?? selectedCity.latitude,
        userLon ?? selectedCity.longitude,
      );

  List<Widget> _buildWeatherSatelliteLayers() {
    if (!enableNetworkTiles || weatherOverlay == WeatherSatelliteOverlay.off) {
      return const [];
    }
    final layers = <Widget>[];
    final showMeteosat = weatherOverlay == WeatherSatelliteOverlay.meteosat ||
        weatherOverlay == WeatherSatelliteOverlay.both;
    final showRadar = weatherOverlay == WeatherSatelliteOverlay.radar ||
        weatherOverlay == WeatherSatelliteOverlay.both;

    // 1. EUMETSAT Meteosat Canlı Kızılötesi Bulut Uydusu (Avrupa & Türkiye)
    if (showMeteosat) {
      layers.add(
        Opacity(
          opacity: 0.34,
          child: TileLayer(
            wmsOptions: WMSTileLayerOptions(
              baseUrl: WeatherService.eumetsatWmsBaseUrl,
              layers: const [WeatherService.eumetsatIrLayer],
              format: 'image/png',
              transparent: true,
              version: '1.3.0',
            ),
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 9,
            maxZoom: 20,
          ),
        ),
      );
    }

    // 2. RainViewer Canlı Doppler Yağış & Fırtına Radarı
    final radarTpl = liveRadarTileTemplate;
    if (showRadar && radarTpl != null && radarTpl.isNotEmpty) {
      layers.add(
        Opacity(
          opacity: 0.54,
          child: TileLayer(
            urlTemplate: radarTpl,
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 7,
            maxZoom: 20,
          ),
        ),
      );
    }
    return layers;
  }

  List<Widget> _buildTileLayers() {
    if (!enableNetworkTiles) return const [];

    final baseLayers = <Widget>[];
    switch (mapStyle) {
      case SeismicMapStyle.satellite:
        baseLayers.addAll([
          // 1. Kesintisiz yüksek çözünürlüklü uydu tabanı (boş kare kalmasını önler)
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 18,
            maxZoom: 20,
          ),
          // 2. Şeffaf sokak/cadde/şehir isim yedeği (Google gecikirse etiketler hep görünür)
          TileLayer(
            urlTemplate:
                'https://{s}.basemaps.cartocdn.com/rastertiles/voyager_only_labels/{z}/{x}/{y}@2x.png',
            subdomains: const ['a', 'b', 'c', 'd'],
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 19,
            maxZoom: 20,
          ),
          // 3. Google Ultra-HD Retina Uydu + Türkçe Sokak, Cadde & Bina Katmanı
          TileLayer(
            urlTemplate:
                'https://mt{s}.google.com/vt/lyrs=y&hl=tr&gl=TR&scale=2&x={x}&y={y}&z={z}',
            subdomains: const ['0', '1', '2', '3'],
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 20,
            maxZoom: 20,
          ),
        ]);
        break;
      case SeismicMapStyle.terrain:
        baseLayers.addAll([
          // 1. OpenStreetMap / Carto Türkçe sokak yedeği
          TileLayer(
            urlTemplate:
                'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}@2x.png',
            subdomains: const ['a', 'b', 'c', 'd'],
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 19,
            maxZoom: 20,
          ),
          // 2. Google Maps HD Sokak, Cadde, Mahalle, Bina & Hastane Katmanı
          TileLayer(
            urlTemplate:
                'https://mt{s}.google.com/vt/lyrs=m&hl=tr&gl=TR&scale=2&x={x}&y={y}&z={z}',
            subdomains: const ['0', '1', '2', '3'],
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 20,
            maxZoom: 20,
          ),
        ]);
        break;
      case SeismicMapStyle.dark:
        baseLayers.addAll([
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 16,
            maxZoom: 19,
          ),
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
            tileProvider: _makeBrowserTileProvider(),
            maxNativeZoom: 16,
            maxZoom: 19,
          ),
        ]);
        break;
    }

    return [...baseLayers, ..._buildWeatherSatelliteLayers()];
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

    // Odaklanan deprem varsa kullanıcı konumu/şehir ile arasındaki mesafe hattını çiz
    if (focusedEarthquake != null) {
      lines.add(
        Polyline(
          points: [
            _effectiveUserPoint,
            LatLng(focusedEarthquake!.latitude, focusedEarthquake!.longitude),
          ],
          color: (isGpsActive ? RadarColors.infoCyan : RadarColors.liveGreen)
              .withValues(alpha: 0.85),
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

    // 1. Odaklanan deprem için gerçek kilometrik 3 Kademeli MMI Etki Simülasyonu + Canlı P/S Dalga Cephesi
    final target = focusedEarthquake ?? earthquakes.first;
    final targetPt = LatLng(target.latitude, target.longitude);
    final baseScale = math.pow(10, 0.45 * (target.magnitude - 2.6)).toDouble();
    final rStrongM = (baseScale * 4.5 - target.depthKm * 0.15).clamp(3.0, 80.0) * 1000.0;
    final rModerateM = (baseScale * 11.5).clamp(8.0, 180.0) * 1000.0;
    final rLightM = (baseScale * 24.0).clamp(16.0, 340.0) * 1000.0;

    // Dış (Sarı), Orta (Turuncu), Merkez (Kırmızı) etki alanları
    circles.addAll([
      CircleMarker(
        point: targetPt,
        radius: rLightM,
        useRadiusInMeter: true,
        color: RadarColors.warningAmber.withValues(alpha: 0.08),
        borderColor: RadarColors.warningAmber.withValues(alpha: 0.52),
        borderStrokeWidth: 1.4,
      ),
      CircleMarker(
        point: targetPt,
        radius: rModerateM,
        useRadiusInMeter: true,
        color: const Color(0xFFFF5A36).withValues(alpha: 0.13),
        borderColor: const Color(0xFFFF5A36).withValues(alpha: 0.68),
        borderStrokeWidth: 1.8,
      ),
      CircleMarker(
        point: targetPt,
        radius: rStrongM,
        useRadiusInMeter: true,
        color: RadarColors.criticalRed.withValues(alpha: 0.22),
        borderColor: RadarColors.criticalRed.withValues(alpha: 0.90),
        borderStrokeWidth: 2.2,
      ),
      // Canlı genişleyen P-Dalgası (Mavi) ve Yıkıcı S-Dalgası (Kırmızı) simülasyon halkaları
      CircleMarker(
        point: targetPt,
        radius: rLightM * animationValue.clamp(0.05, 1.0),
        useRadiusInMeter: true,
        color: RadarColors.infoCyan.withValues(alpha: (1.0 - animationValue) * 0.08),
        borderColor: RadarColors.infoCyan.withValues(alpha: (1.0 - animationValue) * 0.92),
        borderStrokeWidth: 2.4,
      ),
      CircleMarker(
        point: targetPt,
        radius: rModerateM * animationValue.clamp(0.04, 1.0),
        useRadiusInMeter: true,
        color: RadarColors.criticalRed.withValues(alpha: (1.0 - animationValue) * 0.16),
        borderColor: RadarColors.criticalRed.withValues(alpha: (1.0 - animationValue) * 0.95),
        borderStrokeWidth: 2.8,
      ),
    ]);

    final pulseTargets = <Earthquake>{
      earthquakes.first,
      if (focusedEarthquake != null) focusedEarthquake!,
      ...earthquakes.where((e) => e.magnitude >= alarmThreshold).take(4),
    };

    for (final eq in pulseTargets) {
      final isMain = eq.id == target.id;
      final color = isMain ? RadarColors.criticalRed : RadarColors.forMagnitude(eq.magnitude);
      final baseRadius = isMain ? 24.0 : (14.0 + eq.magnitude * 3.5);
      final waveRadius = baseRadius + (isMain ? 52.0 : 38.0) * animationValue;
      final alpha = (1.0 - animationValue).clamp(0.0, 1.0);

      circles.add(
        CircleMarker(
          point: LatLng(eq.latitude, eq.longitude),
          radius: waveRadius,
          useRadiusInMeter: false,
          color: color.withValues(alpha: alpha * (isMain ? 0.20 : 0.14)),
          borderColor: color.withValues(alpha: alpha * 0.95),
          borderStrokeWidth: isMain ? 2.6 : 2.0,
        ),
      );
    }

    return circles;
  }

  List<Marker> _buildMarkers() {
    final markers = <Marker>[];
    final locColor = isGpsActive ? RadarColors.infoCyan : RadarColors.liveGreen;
    final locLabel = isGpsActive ? 'Konumum' : selectedCity.name;

    // Kullanıcının canlı GPS veya referans şehir işareti
    markers.add(
      Marker(
        point: _effectiveUserPoint,
        width: 112,
        height: 40,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: RadarColors.background.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: locColor, width: 1.3),
              ),
              child: Text(
                locLabel,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: locColor,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: locColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.0),
                boxShadow: [
                  BoxShadow(
                    color: locColor.withValues(alpha: 0.8),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // Deprem işaretçileri (odaklanan merkez üssü en son çizilerek daima en üstte görünür)
    final focusedId = focusedEarthquake?.id ?? (earthquakes.isNotEmpty ? earthquakes.first.id : null);
    final ordered = <Earthquake>[
      for (var i = earthquakes.length - 1; i >= 0; i--)
        if (earthquakes[i].id != focusedId) earthquakes[i],
      for (final eq in earthquakes)
        if (eq.id == focusedId) eq,
    ];

    for (final eq in ordered) {
      final isFocused = eq.id == focusedId;
      final color = isFocused ? RadarColors.criticalRed : RadarColors.forMagnitude(eq.magnitude);
      final size = isFocused ? 44.0 : _markerSize(eq.magnitude, isFocused: false);

      markers.add(
        Marker(
          point: LatLng(eq.latitude, eq.longitude),
          width: isFocused ? 200 : size + 8,
          height: isFocused ? size + 44 : size + 8,
          alignment: Alignment.center,
          child: GestureDetector(
            onTap: () => onEarthquakeTap?.call(eq),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isFocused)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xEE18040B),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: RadarColors.criticalRed, width: 1.6),
                      boxShadow: [
                        BoxShadow(
                          color: RadarColors.criticalRed.withValues(alpha: 0.65),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.gps_fixed_rounded,
                          size: 11,
                          color: RadarColors.warningAmber,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            eq.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isFocused)
                      Container(
                        width: size + 16,
                        height: size + 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: RadarColors.warningAmber.withValues(alpha: 0.9),
                            width: 2.0,
                          ),
                        ),
                      ),
                    Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        gradient: isFocused
                            ? const RadialGradient(
                                colors: [Color(0xFFFF6B81), Color(0xFFFF1E56), Color(0xFF9F1239)],
                              )
                            : null,
                        color: isFocused ? null : color.withValues(alpha: 0.90),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isFocused ? Colors.white : Colors.black.withValues(alpha: 0.65),
                          width: isFocused ? 2.8 : 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: isFocused ? 0.90 : 0.65),
                            blurRadius: isFocused ? 18 : 6,
                            spreadRadius: isFocused ? 3 : 0,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        eq.magnitude.toStringAsFixed(1),
                        style: TextStyle(
                          fontSize: isFocused ? 14.5 : (size >= 34 ? 11.5 : 9.5),
                          fontWeight: FontWeight.w900,
                          color: (isFocused || eq.magnitude >= 4.0) ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                  ],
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
      final nextZoom = (cam.zoom + delta).clamp(4.5, 20.0);
      mapController.move(cam.center, nextZoom);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final initialCenter = focusedEarthquake != null
        ? LatLng(focusedEarthquake!.latitude, focusedEarthquake!.longitude)
        : isGpsActive
            ? _effectiveUserPoint
            : turkeyCenter;
    final initialZoom = focusedEarthquake != null
        ? pinpointZoom
        : isGpsActive
            ? 15.8
            : turkeyDefaultZoom;

    final mapContent = Stack(
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: initialCenter,
            initialZoom: initialZoom,
            minZoom: 5.2,
            maxZoom: 20.0,
            cameraConstraint: CameraConstraint.contain(
              bounds: LatLngBounds(
                const LatLng(35.6, 25.4),
                const LatLng(42.4, 45.2),
              ),
            ),
            backgroundColor: const Color(0xFF070C15),
          ),
          children: [
            ..._buildTileLayers(),
            PolylineLayer(polylines: _buildPolylines()),
            CircleLayer(circles: _buildShockwaveCircles()),
            MarkerLayer(markers: _buildMarkers()),
          ],
        ),

        // Sadece Türkiye & Butonsuz Mod: üst %100 temiz; alt köşede yalnızca ince Sokak/Uydu + Tam Ekran ikonu
        if (!isFullScreen && zeroUiMode) ...[
          if (onStyleChanged != null)
            Positioned(
              left: 8,
              bottom: 8,
              child: Tooltip(
                message: 'Google Sokak / Uydu Görünümünü Değiştir',
                child: Material(
                  color: RadarColors.background.withValues(alpha: 0.72),
                  shape: const StadiumBorder(
                    side: BorderSide(color: RadarColors.infoCyan, width: 1.0),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      final next = mapStyle == SeismicMapStyle.satellite
                          ? SeismicMapStyle.terrain
                          : SeismicMapStyle.satellite;
                      onStyleChanged!(next);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            mapStyle == SeismicMapStyle.satellite
                                ? Icons.map_rounded
                                : Icons.satellite_alt_rounded,
                            size: 14,
                            color: RadarColors.infoCyan,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            mapStyle == SeismicMapStyle.satellite ? 'Sokak' : 'Uydu',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: RadarColors.infoCyan,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (onOpenFullScreen != null)
            Positioned(
              right: 8,
              bottom: 8,
              child: Tooltip(
                message: 'Tam Ekran Türkiye Haritası',
                child: Material(
                  color: RadarColors.background.withValues(alpha: 0.72),
                  shape: CircleBorder(
                    side: BorderSide(color: RadarColors.liveGreen.withValues(alpha: 0.6)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onOpenFullScreen,
                    child: const SizedBox(
                      width: 34,
                      height: 34,
                      child: Icon(
                        Icons.open_in_full_rounded,
                        size: 16,
                        color: RadarColors.liveGreen,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],

        // Klasik tam kontrol barı (Otonom Butonsuz Mod kapatılırsa)
        if (!isFullScreen && !zeroUiMode)
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onOpenFullScreen != null) ...[
                    _mapChipButton(
                      icon: Icons.view_in_ar_rounded,
                      label: '3D Canlı Yatay',
                      active: true,
                      activeColor: RadarColors.liveGreen,
                      onTap: onOpenFullScreen!,
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (onFocusMyLocation != null) ...[
                    _mapChipButton(
                      icon: Icons.gps_fixed_rounded,
                      label: 'Konumum',
                      active: isGpsActive,
                      activeColor: RadarColors.infoCyan,
                      onTap: onFocusMyLocation!,
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (onStyleChanged != null) ...[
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
                    const SizedBox(width: 6),
                  ],
                  if (onToggleFaultLines != null) ...[
                    _mapChipButton(
                      icon: Icons.timeline,
                      label: 'Fay',
                      active: showFaultLines,
                      activeColor: RadarColors.warningAmber,
                      onTap: onToggleFaultLines!,
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (onFocusLatest != null && earthquakes.isNotEmpty) ...[
                    _circleControl(
                      Icons.my_location_rounded,
                      'Son Depreme Odaklan',
                      onFocusLatest!,
                      highlightColor: RadarColors.criticalRed,
                    ),
                    const SizedBox(width: 5),
                  ],
                  if (onResetTurkeyView != null) ...[
                    _circleControl(
                      Icons.public_rounded,
                      'Tüm Türkiye',
                      onResetTurkeyView!,
                    ),
                    const SizedBox(width: 5),
                  ],
                  _circleControl(Icons.add, 'Yakınlaştır', () => _zoomBy(1.5)),
                  const SizedBox(width: 5),
                  _circleControl(Icons.remove, 'Uzaklaştır', () => _zoomBy(-1.5)),
                ],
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
}
