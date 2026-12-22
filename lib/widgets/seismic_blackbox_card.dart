// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/native_monitor_service.dart';
import '../theme/radar_theme.dart';

/// Sismik Kara Kutu: Cihaz ivmeölçerinin kaydettiği pik yer ivmesi (PGA), süre ve yerel MMI raporları.
class SeismicBlackboxCard extends StatelessWidget {
  final List<BlackboxEvent> events;
  final VoidCallback onRefresh;
  final VoidCallback onClear;
  final VoidCallback? onShareReport;

  const SeismicBlackboxCard({
    super.key,
    required this.events,
    required this.onRefresh,
    required this.onClear,
    this.onShareReport,
  });

  String _formatTrTime(DateTime utc) {
    final tr = utc.add(const Duration(hours: 3));
    return '${tr.day.toString().padLeft(2, '0')}.${tr.month.toString().padLeft(2, '0')} '
        '${tr.hour.toString().padLeft(2, '0')}:${tr.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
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
                const Icon(Icons.memory_rounded, color: RadarColors.warningAmber, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sismik Kara Kutu (PGA İvme Kaydı)',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '0.20g üstü yerel sarsıntıların pik ivme ve süresini kaydeder',
                        style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (onShareReport != null)
                  IconButton(
                    tooltip: 'Sismik Raporu Paylaş',
                    onPressed: onShareReport,
                    icon: const Icon(Icons.share_rounded, size: 19, color: RadarColors.liveGreen),
                  ),
                IconButton(
                  tooltip: 'Kayıtları Yenile',
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 19, color: RadarColors.infoCyan),
                ),
                if (events.isNotEmpty)
                  IconButton(
                    tooltip: 'Kayıtları Temizle',
                    onPressed: onClear,
                    icon: const Icon(Icons.delete_outline, size: 19, color: RadarColors.textMuted),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              const Text(
                'Henüz kayıtlı yerel sarsıntı yok. Gece/STA-LTA nöbeti açıkken güçlü sarsıntı algılanırsa PGA (g ve cm/sn²) verisi burada saklanır.',
                style: TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
              )
            else
              ...events.take(4).map((ev) {
                final strong = ev.peakG >= 0.34;
                final col = strong ? RadarColors.criticalRed : RadarColors.warningAmber;
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: RadarColors.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: col.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${ev.peakG.toStringAsFixed(2)} g',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: col),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PGA: ${ev.pgaCmS2.round()} cm/sn²  •  Süre: ${ev.durationSec.toStringAsFixed(1)} sn',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${_formatTrTime(ev.timestamp)}  •  Tahmini ${ev.mmi}',
                              style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
