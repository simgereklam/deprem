import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../theme/radar_theme.dart';

/// Son 24 saatlik sismik aktivite grafiği, deprem fırtınası algılayıcısı ve aile şehirleri özeti.
class SeismicAnalyticsCard extends StatelessWidget {
  final List<Earthquake> earthquakes;
  final List<TurkishCity> familyCities;

  const SeismicAnalyticsCard({
    super.key,
    required this.earthquakes,
    required this.familyCities,
  });

  @override
  Widget build(BuildContext context) {
    final nowUtc = DateTime.now().toUtc();
    final recent24h = earthquakes
        .where((e) => nowUtc.difference(e.dateTime.toUtc()).inHours <= 24)
        .toList();

    // 24 saatlik saat dilimi kovaları (en eskiden en yeniye)
    final hourlyCounts = List<int>.filled(24, 0);
    final hourlyMaxMag = List<double>.filled(24, 0.0);
    double maxMag24 = 0.0;
    int m4PlusCount = 0;

    for (final eq in recent24h) {
      final hoursAgo = nowUtc.difference(eq.dateTime.toUtc()).inHours.clamp(0, 23);
      final bucket = 23 - hoursAgo;
      hourlyCounts[bucket]++;
      if (eq.magnitude > hourlyMaxMag[bucket]) {
        hourlyMaxMag[bucket] = eq.magnitude;
      }
      if (eq.magnitude > maxMag24) maxMag24 = eq.magnitude;
      if (eq.magnitude >= 4.0) m4PlusCount++;
    }

    // Deprem fırtınası / kümeleşme tespiti (50 km içinde 4+ sarsıntı)
    String? swarmRegion;
    int swarmCount = 0;
    for (final eq in recent24h) {
      var cluster = 0;
      for (final other in recent24h) {
        if (eq.distanceKmTo(other.latitude, other.longitude) <= 50.0) {
          cluster++;
        }
      }
      if (cluster >= 4 && cluster > swarmCount) {
        swarmCount = cluster;
        swarmRegion = eq.title;
      }
    }

    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: RadarColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart_rounded, color: RadarColors.infoCyan, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '24 Saatlik Sismik Analiz & Artçı Radarı',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: RadarColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: RadarColors.infoCyan.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: RadarColors.infoCyan.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    '${recent24h.length} Kayıt',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: RadarColors.infoCyan,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 3 özet istatistik kutusu
            Row(
              children: [
                Expanded(
                  child: _statBox(
                    'En Büyük',
                    maxMag24 > 0 ? 'M ${maxMag24.toStringAsFixed(1)}' : '--',
                    maxMag24 >= 4.0 ? RadarColors.criticalRed : RadarColors.liveGreen,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statBox(
                    'M ≥ 4.0',
                    '$m4PlusCount',
                    m4PlusCount > 0 ? RadarColors.warningAmber : RadarColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statBox(
                    'Kümeleşme',
                    swarmCount >= 4 ? '$swarmCount Sarsıntı' : 'Normal',
                    swarmCount >= 4 ? RadarColors.warningAmber : RadarColors.liveGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 24 saatlik aktivite çubuk grafiği
            Container(
              height: 68,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: RadarColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: RadarColors.border),
              ),
              child: CustomPaint(
                painter: _HourlyActivityPainter(
                  counts: hourlyCounts,
                  maxMags: hourlyMaxMag,
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('24 sa önce', style: TextStyle(fontSize: 10, color: RadarColors.textMuted)),
                Text('12 sa önce', style: TextStyle(fontSize: 10, color: RadarColors.textMuted)),
                Text('Şimdi', style: TextStyle(fontSize: 10, color: RadarColors.liveGreen)),
              ],
            ),

            if (swarmRegion != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: RadarColors.warningAmber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: RadarColors.warningAmber.withValues(alpha: 0.55)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bolt_rounded, color: RadarColors.warningAmber, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Artçı / Deprem Fırtınası: $swarmRegion çevresinde son 24 saatte $swarmCount sarsıntı kümelendi.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: RadarColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (familyCities.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'AİLE ŞEHİRLERİ ANLIK DURUMU',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: RadarColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: familyCities.map((city) {
                  Earthquake? closest;
                  double bestKm = double.infinity;
                  for (final eq in earthquakes.take(40)) {
                    final d = eq.distanceKmTo(city.latitude, city.longitude);
                    if (d < bestKm) {
                      bestKm = d;
                      closest = eq;
                    }
                  }
                  final alert = closest != null && bestKm <= 120 && closest.magnitude >= 3.5;
                  final chipColor = alert ? RadarColors.warningAmber : RadarColors.liveGreen;
                  final text = closest != null
                      ? '${city.name}: M${closest.magnitude.toStringAsFixed(1)} (${bestKm.round()} km)'
                      : '${city.name}: Sakin';
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: chipColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: chipColor.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: chipColor,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: RadarColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: RadarColors.border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: RadarColors.textSecondary),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HourlyActivityPainter extends CustomPainter {
  final List<int> counts;
  final List<double> maxMags;

  const _HourlyActivityPainter({
    required this.counts,
    required this.maxMags,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final maxCount = counts.fold<int>(1, (a, b) => math.max(a, b));
    final barSlot = size.width / counts.length;
    final barWidth = math.max(2.0, barSlot - 3.0);

    for (var i = 0; i < counts.length; i++) {
      final count = counts[i];
      final ratio = count / maxCount;
      final barHeight = count == 0 ? 3.0 : math.max(6.0, ratio * (size.height - 6.0));
      final color = count == 0
          ? RadarColors.border
          : RadarColors.forMagnitude(maxMags[i]);

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          i * barSlot + 1.5,
          size.height - barHeight,
          barWidth,
          barHeight,
        ),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _HourlyActivityPainter oldDelegate) => true;
}
