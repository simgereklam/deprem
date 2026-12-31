// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/radar_theme.dart';

/// Telefonun gerçek ivmeölçer sensöründen gelen canlı sismograf grafiği.
class SeismographCard extends StatelessWidget {
  final List<double> samples;
  final double currentG;
  final double staLtaRatio;
  final bool isStationary;
  final bool nightGuardEnabled;
  final double thresholdG;
  final ValueChanged<bool> onToggleNightGuard;

  const SeismographCard({
    super.key,
    required this.samples,
    required this.currentG,
    this.staLtaRatio = 1.0,
    this.isStationary = false,
    required this.nightGuardEnabled,
    required this.thresholdG,
    required this.onToggleNightGuard,
  });

  @override
  Widget build(BuildContext context) {
    final isPWaveAlert = isStationary && staLtaRatio >= 3.2 && currentG >= thresholdG * 0.65;
    final isShaking = currentG >= thresholdG || isPWaveAlert;
    final statusColor = isShaking
        ? RadarColors.criticalRed
        : currentG >= thresholdG * 0.45
            ? RadarColors.warningAmber
            : RadarColors.liveGreen;
    final statusText = isPWaveAlert
        ? 'P-DALGASI!'
        : isShaking
            ? 'SARSINTI!'
            : currentG >= thresholdG * 0.45
                ? 'TİTREŞİM'
                : 'SAKİN';

    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isShaking ? RadarColors.criticalRed : RadarColors.border,
          width: isShaking ? 1.8 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.monitor_heart_outlined, color: statusColor, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'STA/LTA P-Dalgası Sismografı',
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
                    color: statusColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: statusColor.withValues(alpha: 0.55)),
                  ),
                  child: Text(
                    '$statusText • ${currentG.toStringAsFixed(2)} g',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'STA/LTA Oranı: ${staLtaRatio.toStringAsFixed(1)}x',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: staLtaRatio >= 3.2 ? RadarColors.criticalRed : RadarColors.infoCyan,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  isStationary ? '● Masa Üstünde Sabit (Hazır)' : '○ Hareketli (Filtreli)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isStationary ? RadarColors.liveGreen : RadarColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 76,
              width: double.infinity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _SeismographPainter(
                    samples: samples,
                    thresholdG: thresholdG,
                    lineColor: statusColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'P-Dalgası Erken Uyarı Nöbeti (İnternetsiz)',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Yalnızca şarja takılı, ekran kapalı ve düz zeminde sabitken gerçek deprem salınımında çalar; telefonu eline alınca jiroskop engeller',
                style: TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
              ),
              value: nightGuardEnabled,
              onChanged: onToggleNightGuard,
            ),
          ],
        ),
      ),
    );
  }
}

class _SeismographPainter extends CustomPainter {
  final List<double> samples;
  final double thresholdG;
  final Color lineColor;

  _SeismographPainter({
    required this.samples,
    required this.thresholdG,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF060B13),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFF13223A)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      gridPaint,
    );

    // Eşik çizgisi
    final maxScale = (thresholdG * 2.2).clamp(0.5, 2.0);
    final threshY = size.height * (1 - (thresholdG / maxScale).clamp(0.05, 0.95));
    canvas.drawLine(
      Offset(0, threshY),
      Offset(size.width, threshY),
      Paint()
        ..color = RadarColors.criticalRed.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );

    if (samples.length < 2) return;

    final path = Path();
    final stepX = size.width / (samples.length - 1);
    for (var i = 0; i < samples.length; i++) {
      final norm = (samples[i] / maxScale).clamp(0.0, 1.0);
      final x = i * stepX;
      final y = size.height - norm * (size.height - 8) - 4;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SeismographPainter oldDelegate) => true;
}
