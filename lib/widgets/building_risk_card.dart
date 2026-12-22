// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../theme/radar_theme.dart';

/// Kişisel Bina & Zemin Risk Profili (Zemin Büyütmeli Yerel Şiddet Hesaplayıcı).
class BuildingRiskCard extends StatelessWidget {
  final BuildingSoilProfile profile;
  final ValueChanged<BuildingSoilProfile> onChanged;

  const BuildingRiskCard({
    super.key,
    required this.profile,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final score = profile.structuralRiskScore;
    final riskColor = score >= 68
        ? RadarColors.criticalRed
        : score >= 45
            ? RadarColors.warningAmber
            : RadarColors.liveGreen;
    final riskText = score >= 68
        ? 'YÜKSEK YEREL RİSK'
        : score >= 45
            ? 'ORTA DÜZEY RİSK'
            : 'DÜŞÜK-KONTROLLÜ RİSK';

    final boostStr = profile.soilAmplificationMmi >= 0
        ? '+${profile.soilAmplificationMmi.toStringAsFixed(1)} MMI'
        : '${profile.soilAmplificationMmi.toStringAsFixed(1)} MMI';

    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: riskColor.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.apartment_rounded, color: riskColor, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kişisel Bina & Zemin Risk Profili',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Zemin büyütmesine göre binanıza özel tahmini sarsıntı şiddetini hesaplar',
                        style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: riskColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: riskColor),
                  ),
                  child: Text(
                    '$score/100',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: riskColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: score / 100.0,
                minHeight: 7,
                backgroundColor: RadarColors.background,
                valueColor: AlwaysStoppedAnimation<Color>(riskColor),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$riskText • Zemin Büyütmesi: $boostStr • ${profile.floorCount} Katlı Yapı',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: riskColor,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Yapım Dönemi',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: RadarColors.textSecondary),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _choice('1999 Öncesi', profile.constructionEra == 'pre1999', () {
                  onChanged(BuildingSoilProfile(
                    constructionEra: 'pre1999',
                    soilType: profile.soilType,
                    floorCount: profile.floorCount,
                  ));
                }),
                _choice('1999–2018', profile.constructionEra == '1999_2018', () {
                  onChanged(BuildingSoilProfile(
                    constructionEra: '1999_2018',
                    soilType: profile.soilType,
                    floorCount: profile.floorCount,
                  ));
                }),
                _choice('2018+ TBDY', profile.constructionEra == 'post2018', () {
                  onChanged(BuildingSoilProfile(
                    constructionEra: 'post2018',
                    soilType: profile.soilType,
                    floorCount: profile.floorCount,
                  ));
                }),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Zemin Tipi',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: RadarColors.textSecondary),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _choice('Kaya Zemin', profile.soilType == 'rock', () {
                  onChanged(BuildingSoilProfile(
                    constructionEra: profile.constructionEra,
                    soilType: 'rock',
                    floorCount: profile.floorCount,
                  ));
                }),
                _choice('Sert Zemin', profile.soilType == 'stiff', () {
                  onChanged(BuildingSoilProfile(
                    constructionEra: profile.constructionEra,
                    soilType: 'stiff',
                    floorCount: profile.floorCount,
                  ));
                }),
                _choice('Alüvyon / Dolgu', profile.soilType == 'alluvium', () {
                  onChanged(BuildingSoilProfile(
                    constructionEra: profile.constructionEra,
                    soilType: 'alluvium',
                    floorCount: profile.floorCount,
                  ));
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: selected ? Colors.black : RadarColors.textPrimary,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: RadarColors.infoCyan,
      backgroundColor: RadarColors.surfaceElevated,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => onTap(),
    );
  }
}
