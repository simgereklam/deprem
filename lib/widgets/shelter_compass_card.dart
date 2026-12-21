import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/shelter_service.dart';
import '../theme/radar_theme.dart';

/// İnternetsiz Manyetik Toplanma Alanı Pusulası ve Türkçe Sesli Yönlendirme Kartı.
class ShelterCompassCard extends StatelessWidget {
  final double userLat;
  final double userLon;
  final double headingDegrees;
  final ShelterPoint? nearestShelter;
  final ValueChanged<String> onSpeakGuidance;
  final ValueChanged<ShelterPoint>? onOpenRoute;

  const ShelterCompassCard({
    super.key,
    required this.userLat,
    required this.userLon,
    required this.headingDegrees,
    required this.nearestShelter,
    required this.onSpeakGuidance,
    this.onOpenRoute,
  });

  @override
  Widget build(BuildContext context) {
    final target = nearestShelter;
    if (target == null) {
      return const SizedBox.shrink();
    }

    final bearingDeg = _bearingDegrees(userLat, userLon, target.latitude, target.longitude);
    final relativeDeg = (bearingDeg - headingDegrees + 360.0) % 360.0;
    final cardinalTr = _cardinalLabelTr(bearingDeg);
    final distM = target.distanceMeters.round();
    final walkMin = math.max(1, (distM / 75.0).round());

    final speechText =
        'En yakın toplanma alanı ${target.name}. Konumunuzun $cardinalTr yönünde, yaklaşık $distM metre uzaklıkta, yürüyerek $walkMin dakika.';

    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: RadarColors.liveGreen.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // Dönen Manyetik Pusula Oku
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: RadarColors.background,
                shape: BoxShape.circle,
                border: Border.all(color: RadarColors.liveGreen, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: RadarColors.liveGreen.withValues(alpha: 0.25),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Transform.rotate(
                angle: relativeDeg * math.pi / 180.0,
                child: const Icon(
                  Icons.navigation_rounded,
                  color: RadarColors.liveGreen,
                  size: 36,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'İNTERNETSİZ TOPLANMA PUSULASI',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: RadarColors.liveGreen,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    target.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$cardinalTr • $distM m (~$walkMin dk yürüyüş)',
                    style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: RadarColors.infoCyan,
                          side: const BorderSide(color: RadarColors.infoCyan),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => onSpeakGuidance(speechText),
                        icon: const Icon(Icons.volume_up_rounded, size: 15),
                        label: const Text('Sesli Yönlendir', style: TextStyle(fontSize: 11.5)),
                      ),
                      if (onOpenRoute != null) ...[
                        const SizedBox(width: 6),
                        TextButton(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => onOpenRoute!(target),
                          child: const Text('3D Rota', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static double _bearingDegrees(double lat1, double lon1, double lat2, double lon2) {
    final phi1 = lat1 * math.pi / 180.0;
    final phi2 = lat2 * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final y = math.sin(dLon) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLon);
    return (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
  }

  static String _cardinalLabelTr(double deg) {
    const dirs = [
      'Kuzey',
      'Kuzeydoğu',
      'Doğu',
      'Güneydoğu',
      'Güney',
      'Güneybatı',
      'Batı',
      'Kuzeybatı',
    ];
    final idx = ((deg + 22.5) % 360.0 / 45.0).floor() % 8;
    return dirs[idx];
  }
}
