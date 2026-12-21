import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../theme/radar_theme.dart';

/// Türkiye vektörel haritası, aktif fay hatları ve canlı sismik radar ekranı.
class TurkeyRadarMap extends StatelessWidget {
  final List<Earthquake> earthquakes;
  final TurkishCity selectedCity;
  final double animationValue;
  final bool showFaultLines;
  final double alarmThreshold;
  final ValueChanged<Earthquake>? onEarthquakeTap;
  final VoidCallback? onToggleFaultLines;

  // Coğrafi projeksiyon sınırları (Türkiye + yakın çevre)
  static const double minLon = 25.2;
  static const double maxLon = 45.2;
  static const double minLat = 35.4;
  static const double maxLat = 42.6;

  const TurkeyRadarMap({
    super.key,
    required this.earthquakes,
    required this.selectedCity,
    required this.animationValue,
    required this.showFaultLines,
    required this.alarmThreshold,
    this.onEarthquakeTap,
    this.onToggleFaultLines,
  });

  static Offset project(double lat, double lon, Size size) {
    final normX = ((lon - minLon) / (maxLon - minLon)).clamp(0.02, 0.98);
    final normY = (1.0 - (lat - minLat) / (maxLat - minLat)).clamp(0.04, 0.96);
    return Offset(size.width * normX, size.height * normY);
  }

  void _handleTap(TapUpDetails details, Size size) {
    if (onEarthquakeTap == null || earthquakes.isEmpty) return;
    final tapPos = details.localPosition;
    Earthquake? closest;
    double bestDistance = 26.0; // Dokunma toleransı (px)

    for (final eq in earthquakes) {
      final pt = project(eq.latitude, eq.longitude, size);
      final dist = (pt - tapPos).distance;
      if (dist < bestDistance) {
        bestDistance = dist;
        closest = eq;
      }
    }

    if (closest != null) {
      onEarthquakeTap!(closest);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF070C15),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: RadarColors.border, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: RadarColors.infoCyan.withValues(alpha: 0.06),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final mapSize = Size(constraints.maxWidth, constraints.maxHeight);
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  boundaryMargin: const EdgeInsets.all(24),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) => _handleTap(details, mapSize),
                    child: SizedBox(
                      width: mapSize.width,
                      height: mapSize.height,
                      child: CustomPaint(
                        size: mapSize,
                        painter: _TurkeyRadarPainter(
                          earthquakes: earthquakes,
                          selectedCity: selectedCity,
                          animationValue: animationValue,
                          showFaultLines: showFaultLines,
                          alarmThreshold: alarmThreshold,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            // Sol üst radar etiketi
            Positioned(
              top: 10,
              left: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: RadarColors.background.withValues(alpha: 0.78),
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
                        'TÜRKİYE SİSMİK RADARI • ${earthquakes.length} KAYIT',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: RadarColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Sağ üst fay hattı aç/kapa butonu
            if (onToggleFaultLines != null)
              Positioned(
                top: 8,
                right: 10,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onToggleFaultLines,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: showFaultLines
                            ? RadarColors.warningAmber.withValues(alpha: 0.16)
                            : RadarColors.background.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: showFaultLines
                              ? RadarColors.warningAmber.withValues(alpha: 0.6)
                              : RadarColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.timeline,
                            size: 13,
                            color: showFaultLines
                                ? RadarColors.warningAmber
                                : RadarColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Fay Hatları',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: showFaultLines
                                  ? RadarColors.warningAmber
                                  : RadarColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            // Sol alt renk skalası + etkileşim ipucu
            Positioned(
              bottom: 8,
              left: 10,
              right: 10,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: RadarColors.background.withValues(alpha: 0.76),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _legendDot(RadarColors.infoCyan, '<3.0'),
                          const SizedBox(width: 8),
                          _legendDot(RadarColors.warningAmber, '3.0+'),
                          const SizedBox(width: 8),
                          _legendDot(const Color(0xFFFF5A36), '4.0+'),
                          const SizedBox(width: 8),
                          _legendDot(RadarColors.criticalRed, '5.0+'),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: RadarColors.background.withValues(alpha: 0.76),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Konum: ${selectedCity.name}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: RadarColors.liveGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 9.5, color: RadarColors.textSecondary),
        ),
      ],
    );
  }
}

class _TurkeyRadarPainter extends CustomPainter {
  final List<Earthquake> earthquakes;
  final TurkishCity selectedCity;
  final double animationValue;
  final bool showFaultLines;
  final double alarmThreshold;

  _TurkeyRadarPainter({
    required this.earthquakes,
    required this.selectedCity,
    required this.animationValue,
    required this.showFaultLines,
    required this.alarmThreshold,
  });

  // Anadolu ana kara sınırı (lat, lon)
  static const List<(double, double)> _anatoliaPolygon = [
    (41.15, 29.08),
    (41.22, 30.20),
    (41.48, 31.78),
    (41.95, 33.40),
    (42.04, 35.15),
    (41.35, 36.35),
    (41.05, 37.90),
    (41.02, 39.72),
    (41.12, 40.85),
    (41.52, 41.55),
    (41.42, 42.75),
    (40.98, 43.45),
    (40.10, 43.65),
    (39.90, 44.55),
    (39.35, 44.78),
    (38.45, 44.35),
    (37.22, 44.75),
    (37.08, 43.65),
    (37.28, 42.35),
    (37.05, 41.20),
    (36.82, 39.85),
    (36.68, 38.20),
    (36.65, 36.75),
    (35.85, 36.12),
    (36.28, 35.88),
    (36.65, 36.15),
    (36.55, 35.35),
    (36.80, 34.60),
    (36.15, 33.65),
    (36.04, 32.80),
    (36.55, 31.95),
    (36.88, 30.72),
    (36.22, 30.25),
    (36.20, 29.40),
    (36.70, 28.10),
    (37.05, 27.30),
    (37.85, 27.25),
    (38.30, 26.35),
    (38.95, 26.85),
    (39.55, 26.08),
    (40.15, 26.40),
    (40.42, 27.85),
    (40.45, 29.05),
    (40.76, 29.88),
    (40.96, 29.05),
  ];

  // Trakya sınırı (lat, lon)
  static const List<(double, double)> _thracePolygon = [
    (41.98, 27.98),
    (41.90, 26.62),
    (41.68, 26.38),
    (40.75, 26.05),
    (40.55, 26.70),
    (40.12, 26.25),
    (40.45, 26.95),
    (40.98, 27.55),
    (41.00, 28.98),
    (41.25, 29.05),
  ];

  // Kıbrıs konturu
  static const List<(double, double)> _cyprusPolygon = [
    (35.12, 32.35),
    (35.35, 33.30),
    (35.68, 34.55),
    (35.02, 34.05),
    (34.68, 33.05),
  ];

  // Kuzey Anadolu Fay Hattı (KAF)
  static const List<(double, double)> _kafLine = [
    (40.58, 26.20),
    (40.75, 27.55),
    (40.82, 28.85),
    (40.72, 29.95),
    (40.75, 31.45),
    (40.86, 33.10),
    (40.92, 34.85),
    (40.74, 36.45),
    (40.25, 38.10),
    (39.75, 39.55),
    (39.25, 40.95),
  ];

  // Doğu Anadolu Fay Hattı (DAF)
  static const List<(double, double)> _dafLine = [
    (39.25, 40.95),
    (38.90, 40.30),
    (38.58, 39.35),
    (38.22, 38.55),
    (37.75, 37.65),
    (37.25, 36.85),
    (36.55, 36.35),
    (36.02, 36.10),
  ];

  // Batı Anadolu Fay Sistemi (BAF) - başlıca graben kolları
  static const List<List<(double, double)>> _bafLines = [
    [(38.62, 27.15), (38.52, 28.05), (38.30, 28.85), (37.85, 29.25)],
    [(37.85, 27.30), (37.82, 28.15), (37.78, 29.10), (37.55, 30.15)],
    [(39.55, 26.85), (39.30, 27.85), (39.05, 28.85)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1. Arka plan ızgarası ve radar halkaları
    final gridPaint = Paint()
      ..color = const Color(0xFF102038)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    const int cols = 8;
    const int rows = 5;
    for (var c = 1; c < cols; c++) {
      final x = (size.width / cols) * c;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var r = 1; r < rows; r++) {
      final y = (size.height / rows) * r;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final maxRadius = math.min(size.width, size.height) * 0.48;
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(center, (maxRadius / 3) * i, gridPaint);
    }

    // 2. Dönen radar tarama huzmesi
    final sweepAngle = animationValue * 2 * math.pi;
    final sweepRect = Rect.fromCircle(center: center, radius: size.width * 0.65);
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.pi / 3,
        colors: [
          RadarColors.liveGreen.withValues(alpha: 0.0),
          RadarColors.liveGreen.withValues(alpha: 0.14),
        ],
        transform: GradientRotation(sweepAngle),
      ).createShader(sweepRect);
    canvas.drawCircle(center, size.width * 0.65, sweepPaint);

    // 3. Türkiye + Kıbrıs vektörel harita poligonları
    final landFill = Paint()
      ..color = const Color(0xFF0E1B2F)
      ..style = PaintingStyle.fill;
    final landStroke = Paint()
      ..color = const Color(0xFF285082)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeJoin = StrokeJoin.round;

    _drawPolygon(canvas, _anatoliaPolygon, size, landFill, landStroke);
    _drawPolygon(canvas, _thracePolygon, size, landFill, landStroke);
    _drawPolygon(
      canvas,
      _cyprusPolygon,
      size,
      Paint()..color = const Color(0xFF0C1727),
      Paint()
        ..color = const Color(0xFF1F3B61)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 4. Aktif fay hatları (KAF / DAF / BAF)
    if (showFaultLines) {
      final faultGlow = Paint()
        ..color = RadarColors.warningAmber.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round;
      final faultCore = Paint()
        ..color = RadarColors.warningAmber.withValues(alpha: 0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round;

      _drawPolyline(canvas, _kafLine, size, faultGlow);
      _drawPolyline(canvas, _kafLine, size, faultCore);
      _drawPolyline(canvas, _dafLine, size, faultGlow);
      _drawPolyline(canvas, _dafLine, size, faultCore);
      for (final branch in _bafLines) {
        _drawPolyline(canvas, branch, size, faultCore);
      }
    }

    // 5. Seçili şehir işareti
    final cityPos = TurkeyRadarMap.project(
      selectedCity.latitude,
      selectedCity.longitude,
      size,
    );
    canvas.drawCircle(
      cityPos,
      8,
      Paint()
        ..color = RadarColors.liveGreen.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );
    final diamond = Path()
      ..moveTo(cityPos.dx, cityPos.dy - 4.5)
      ..lineTo(cityPos.dx + 4.5, cityPos.dy)
      ..lineTo(cityPos.dx, cityPos.dy + 4.5)
      ..lineTo(cityPos.dx - 4.5, cityPos.dy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = RadarColors.liveGreen);

    // 6. Deprem noktaları (eskiden yeniye çizilir, en son deprem en üstte kalır)
    for (var i = earthquakes.length - 1; i >= 0; i--) {
      final eq = earthquakes[i];
      final pt = TurkeyRadarMap.project(eq.latitude, eq.longitude, size);
      final color = RadarColors.forMagnitude(eq.magnitude);
      final radius = _radiusForMag(eq.magnitude);

      // Dış hale
      canvas.drawCircle(
        pt,
        radius + 3.5,
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      // Ana merkez noktası
      canvas.drawCircle(
        pt,
        radius,
        Paint()..color = color.withValues(alpha: i == 0 ? 1.0 : 0.88),
      );

      // En son deprem veya alarm eşiği üzerindeki depremlerde şok dalgası animasyonu
      if (i == 0 || eq.magnitude >= alarmThreshold) {
        final waveRadius = radius + (i == 0 ? 34.0 : 22.0) * animationValue;
        final alpha = (1.0 - animationValue).clamp(0.0, 1.0);
        canvas.drawCircle(
          pt,
          waveRadius,
          Paint()
            ..color = color.withValues(alpha: alpha * 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == 0 ? 2.0 : 1.3,
        );
      }
    }
  }

  void _drawPolygon(
    Canvas canvas,
    List<(double, double)> coords,
    Size size,
    Paint fill,
    Paint stroke,
  ) {
    if (coords.isEmpty) return;
    final path = Path();
    final first = TurkeyRadarMap.project(coords.first.$1, coords.first.$2, size);
    path.moveTo(first.dx, first.dy);
    for (var i = 1; i < coords.length; i++) {
      final pt = TurkeyRadarMap.project(coords[i].$1, coords[i].$2, size);
      path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  void _drawPolyline(
    Canvas canvas,
    List<(double, double)> coords,
    Size size,
    Paint paint,
  ) {
    if (coords.length < 2) return;
    final path = Path();
    final first = TurkeyRadarMap.project(coords.first.$1, coords.first.$2, size);
    path.moveTo(first.dx, first.dy);
    for (var i = 1; i < coords.length; i++) {
      final pt = TurkeyRadarMap.project(coords[i].$1, coords[i].$2, size);
      path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, paint);
  }

  double _radiusForMag(double mag) {
    if (mag >= 5.5) return 9.0;
    if (mag >= 4.5) return 7.2;
    if (mag >= 3.5) return 5.5;
    if (mag >= 2.5) return 4.2;
    return 3.2;
  }

  @override
  bool shouldRepaint(covariant _TurkeyRadarPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.earthquakes != earthquakes ||
        oldDelegate.selectedCity != selectedCity ||
        oldDelegate.showFaultLines != showFaultLines ||
        oldDelegate.alarmThreshold != alarmThreshold;
  }
}
