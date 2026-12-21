import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/shelter_service.dart';
import '../theme/radar_theme.dart';

/// Kullanıcının bulunduğu noktanın Türkiye ana aktif fay hatlarına (KAF/DAF/BAF)
/// mesafesini hesaplayıp yerel Konum Risk Karnesi çıkaran 100% çevrimdışı kart.
class FaultRiskCard extends StatelessWidget {
  final double latitude;
  final double longitude;
  final String locationLabel;
  final ShelterPoint? nearestShelter;

  const FaultRiskCard({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.locationLabel,
    this.nearestShelter,
  });

  static const _faults = <String, List<List<double>>>{
    'Kuzey Anadolu Fayı (KAF)': [
      [40.58, 26.20], [40.75, 27.55], [40.82, 28.85], [40.72, 29.95],
      [40.75, 31.45], [40.86, 33.10], [40.92, 34.85], [40.74, 36.45],
      [40.25, 38.10], [39.75, 39.55], [39.25, 40.95],
    ],
    'Doğu Anadolu Fayı (DAF)': [
      [39.25, 40.95], [38.90, 40.30], [38.58, 39.35], [38.22, 38.55],
      [37.75, 37.65], [37.25, 36.85], [36.55, 36.35], [36.02, 36.10],
    ],
    'Batı Anadolu Fayı (BAF)': [
      [38.62, 27.15], [38.52, 28.05], [38.30, 28.85], [37.85, 29.25],
      [37.82, 28.15], [37.85, 27.30], [39.55, 26.85], [39.05, 28.85],
    ],
  };

  @override
  Widget build(BuildContext context) {
    var nearestName = 'Kuzey Anadolu Fayı (KAF)';
    var minKm = double.infinity;

    for (final entry in _faults.entries) {
      final pts = entry.value;
      for (var i = 0; i < pts.length - 1; i++) {
        final d = _pointToSegmentKm(
          latitude,
          longitude,
          pts[i][0],
          pts[i][1],
          pts[i + 1][0],
          pts[i + 1][1],
        );
        if (d < minKm) {
          minKm = d;
          nearestName = entry.key;
        }
      }
    }

    final String riskLabel;
    final Color riskColor;
    final String advice;
    if (minKm <= 35) {
      riskLabel = '1. DERECE • ÇOK YÜKSEK';
      riskColor = RadarColors.criticalRed;
      advice = 'Aktif ana fay zonuna çok yakınsınız. Eşyaları sabitleyin ve STA/LTA P-Dalgası nöbetini açık tutun.';
    } else if (minKm <= 85) {
      riskLabel = '2. DERECE • YÜKSEK';
      riskColor = RadarColors.warningAmber;
      advice = 'Güçlü sarsıntı hissedilebilir. Aile toplanma alanınızı ve deprem çantanızı güncel tutun.';
    } else if (minKm <= 160) {
      riskLabel = '3. DERECE • ORTA';
      riskColor = RadarColors.infoCyan;
      advice = 'Bölgesel büyük depremler hissedilebilir. Acil çıkış planınız hazır olsun.';
    } else {
      riskLabel = '4. DERECE • DÜŞÜK';
      riskColor = RadarColors.liveGreen;
      advice = 'Ana fay hatlarına görece uzaksınız; yerel ikincil faylar için 7/24 takip aktiftir.';
    }

    final shelterWalkMin = nearestShelter != null
        ? math.max(1, (nearestShelter!.distanceMeters / 75.0).round())
        : null;

    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: riskColor.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.shield_rounded, color: riskColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Konum Fay Risk Karnesi',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        locationLabel,
                        style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: riskColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: riskColor.withValues(alpha: 0.65)),
                  ),
                  child: Text(
                    riskLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: riskColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _infoTile(
                    'En Yakın Aktif Fay',
                    nearestName.split(' (').first,
                    '~${minKm.round()} km',
                    riskColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _infoTile(
                    'En Yakın Toplanma',
                    nearestShelter?.name ?? 'Önbellek bekleniyor',
                    shelterWalkMin != null ? '~$shelterWalkMin dk yürüyüş' : 'Haritadan yükle',
                    RadarColors.liveGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              advice,
              style: const TextStyle(fontSize: 11.5, color: RadarColors.textSecondary, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTile(String label, String title, String metric, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: RadarColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: RadarColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: RadarColors.textMuted)),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            metric,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: color),
          ),
        ],
      ),
    );
  }

  static double _pointToSegmentKm(
    double pLat,
    double pLon,
    double aLat,
    double aLon,
    double bLat,
    double bLon,
  ) {
    final cosLat = math.cos(pLat * math.pi / 180.0);
    final px = pLon * cosLat;
    final py = pLat;
    final ax = aLon * cosLat;
    final ay = aLat;
    final bx = bLon * cosLat;
    final by = bLat;

    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    var t = 0.0;
    if (len2 > 1e-12) {
      t = (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
    }
    final projLat = aLat + t * (bLat - aLat);
    final projLon = aLon + t * (bLon - aLon);
    return _haversineKm(pLat, pLon, projLat, projLon);
  }

  static double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
