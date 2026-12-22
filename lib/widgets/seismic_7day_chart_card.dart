import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/earthquake.dart';
import '../theme/radar_theme.dart';

/// 7 Günlük Sismik Enerji Boşalımı (Gutenberg-Richter) & En Aktif 5 Bölge / İl Görsel Grafiği.
class Seismic7DayChartCard extends StatelessWidget {
  final List<Earthquake> earthquakes;

  const Seismic7DayChartCard({
    super.key,
    required this.earthquakes,
  });

  String _extractProvince(Earthquake eq) {
    if (eq.epiCenterCity != null && eq.epiCenterCity!.trim().isNotEmpty) {
      return eq.epiCenterCity!.trim();
    }
    final title = eq.title.trim();
    final open = title.lastIndexOf('(');
    final close = title.lastIndexOf(')');
    if (open >= 0 && close > open + 1) {
      return title.substring(open + 1, close).trim();
    }
    return title.split(' ').take(2).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final nowTr = DateTime.now().toUtc().add(const Duration(hours: 3));
    final todayStart = DateTime.utc(nowTr.year, nowTr.month, nowTr.day);
    final dayCounts = List<int>.filled(7, 0);
    final dayLabels = List<String>.generate(7, (i) {
      final d = todayStart.subtract(Duration(days: 6 - i));
      return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    });

    double totalEnergyJ = 0.0;
    final regionCounts = <String, int>{};

    for (final eq in earthquakes) {
      final trTime = eq.dateTime.toUtc().add(const Duration(hours: 3));
      final eqDay = DateTime.utc(trTime.year, trTime.month, trTime.day);
      final diffDays = todayStart.difference(eqDay).inDays;
      if (diffDays >= 0 && diffDays < 7) {
        dayCounts[6 - diffDays]++;
      }

      // Gutenberg-Richter sismik enerji: log10(E) = 4.8 + 1.5*M (Joule)
      totalEnergyJ += math.pow(10.0, 4.8 + 1.5 * eq.magnitude).toDouble();

      final prov = _extractProvince(eq);
      if (prov.isNotEmpty) {
        regionCounts[prov] = (regionCounts[prov] ?? 0) + 1;
      }
    }

    final equivMag = totalEnergyJ > 0
        ? ((math.log(totalEnergyJ) / math.ln10) - 4.8) / 1.5
        : 0.0;
    final maxCount = dayCounts.fold<int>(1, (a, b) => a > b ? a : b);

    final topRegions = regionCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top5 = topRegions.take(5).toList();
    final maxRegionCount = top5.isNotEmpty ? top5.first.value : 1;

    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: RadarColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart_rounded, color: RadarColors.infoCyan, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '7 Günlük Sismik Enerji & En Aktif 5 Bölge',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Toplam ${earthquakes.length} kayıt • Eşdeğer Enerji: M ${equivMag.toStringAsFixed(1)}',
                        style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 82,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (i) {
                  final count = dayCounts[i];
                  final ratio = maxCount > 0 ? (count / maxCount) : 0.0;
                  final barHeight = 8.0 + (ratio * 42.0);
                  final isToday = i == 6;
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isToday ? RadarColors.liveGreen : RadarColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          width: 18,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: isToday
                                ? RadarColors.liveGreen
                                : RadarColors.infoCyan.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dayLabels[i],
                          style: const TextStyle(fontSize: 9, color: RadarColors.textMuted),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
            if (top5.isNotEmpty) ...[
              const Divider(color: RadarColors.border, height: 20),
              const Text(
                'EN AKTİF 5 BÖLGE / İL',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: RadarColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              ...top5.map((entry) {
                final frac = maxRegionCount > 0 ? entry.value / maxRegionCount : 0.0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 112,
                        child: Text(
                          entry.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: frac,
                            minHeight: 7,
                            backgroundColor: RadarColors.background,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              RadarColors.warningAmber,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${entry.value}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: RadarColors.warningAmber,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
