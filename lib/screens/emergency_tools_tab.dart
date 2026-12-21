// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/native_monitor_service.dart';
import '../theme/radar_theme.dart';
import '../widgets/seismograph_card.dart';

/// Deprem düdüğü, canlı sismograf, 7/24 koruma testi ve acil durum hazırlık rehberi sekmesi.
class EmergencyToolsTab extends StatelessWidget {
  final bool isWhistlePlaying;
  final VoidCallback onToggleWhistle;
  final VoidCallback onTestAlarm;
  final VoidCallback onTestNativeAlarm;
  final VoidCallback onStopNativeAlarm;
  final NativeMonitorStatus monitorStatus;
  final bool backgroundEnabled;
  final bool nightGuardEnabled;
  final double nightGuardThresholdG;
  final List<double> seismographSamples;
  final double currentG;
  final ValueChanged<bool> onToggleNightGuard;
  final VoidCallback onRequestNotificationPermission;
  final VoidCallback onRequestBatteryExemption;
  final VoidCallback onRequestLocationPermission;

  const EmergencyToolsTab({
    super.key,
    required this.isWhistlePlaying,
    required this.onToggleWhistle,
    required this.onTestAlarm,
    required this.onTestNativeAlarm,
    required this.onStopNativeAlarm,
    required this.monitorStatus,
    required this.backgroundEnabled,
    required this.nightGuardEnabled,
    required this.nightGuardThresholdG,
    required this.seismographSamples,
    required this.currentG,
    required this.onToggleNightGuard,
    required this.onRequestNotificationPermission,
    required this.onRequestBatteryExemption,
    required this.onRequestLocationPermission,
  });

  @override
  Widget build(BuildContext context) {
    final active724 = backgroundEnabled && monitorStatus.serviceRunning;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // 7/24 Arka Plan Koruma & İzin Kontrol Kartı
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: active724
                  ? RadarColors.liveGreen.withValues(alpha: 0.6)
                  : RadarColors.warningAmber.withValues(alpha: 0.6),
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
                    Icon(
                      active724 ? Icons.verified_user_rounded : Icons.gpp_maybe_rounded,
                      color: active724 ? RadarColors.liveGreen : RadarColors.warningAmber,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            active724
                                ? '7/24 Arka Plan Koruması Aktif'
                                : '7/24 Arka Plan Koruması Hazırlanıyor',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: RadarColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Ekran kapalıyken bile Kandilli & AFAD izlenir, ALARM kanalından siren çalar.',
                            style: TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!monitorStatus.hasNotificationPermission)
                      ActionChip(
                        avatar: const Icon(Icons.notifications_active, size: 16, color: RadarColors.warningAmber),
                        label: const Text('Bildirim İzni Ver'),
                        onPressed: onRequestNotificationPermission,
                      ),
                    if (!monitorStatus.hasLocationPermission)
                      ActionChip(
                        avatar: const Icon(Icons.gps_fixed_rounded, size: 16, color: RadarColors.infoCyan),
                        label: const Text('Konum (GPS) İzni Ver'),
                        onPressed: onRequestLocationPermission,
                      ),
                    if (!monitorStatus.batteryOptimizationIgnored)
                      ActionChip(
                        avatar: const Icon(Icons.battery_charging_full, size: 16, color: RadarColors.infoCyan),
                        label: const Text('Pil Kısıtlamasını Kaldır'),
                        onPressed: onRequestBatteryExemption,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RadarColors.criticalRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                        onPressed: onTestNativeAlarm,
                        icon: const Icon(Icons.notification_important_rounded, size: 19),
                        label: const Text(
                          'SİSTEM ALARMI TESTİ',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: RadarColors.textPrimary,
                        side: const BorderSide(color: RadarColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: onStopNativeAlarm,
                      child: const Text('Sustur', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Canlı Donanım Sismografı (İvmeölçer)
        SeismographCard(
          samples: seismographSamples,
          currentG: currentG,
          nightGuardEnabled: nightGuardEnabled,
          thresholdG: nightGuardThresholdG,
          onToggleNightGuard: onToggleNightGuard,
        ),
        const SizedBox(height: 14),

        // Deprem Düdüğü Kartı
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isWhistlePlaying
                ? RadarColors.criticalRed.withValues(alpha: 0.14)
                : RadarColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isWhistlePlaying ? RadarColors.criticalRed : RadarColors.border,
              width: isWhistlePlaying ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.campaign_rounded,
                    color: isWhistlePlaying
                        ? RadarColors.criticalRed
                        : RadarColors.warningAmber,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Acil Durum Deprem Düdüğü',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: RadarColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Yüksek frekanslı (3150 Hz) kurtarma çağrı sesi',
                          style: TextStyle(
                            fontSize: 12,
                            color: RadarColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isWhistlePlaying
                            ? RadarColors.criticalRed
                            : RadarColors.warningAmber,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onToggleWhistle,
                      icon: Icon(
                        isWhistlePlaying ? Icons.stop_rounded : Icons.volume_up_rounded,
                      ),
                      label: Text(
                        isWhistlePlaying ? 'DÜDÜĞÜ DURDUR' : 'DÜDÜĞÜ ÇAL',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RadarColors.criticalRed,
                      side: const BorderSide(color: RadarColors.criticalRed),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onTestAlarm,
                    child: const Text('Ekran Testi'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        const Text(
          'ACİL ÇAĞRI NUMARALARI',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
            color: RadarColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _numberCard('112', 'Acil Çağrı', RadarColors.criticalRed)),
            const SizedBox(width: 10),
            Expanded(child: _numberCard('122', 'AFAD', RadarColors.warningAmber)),
            const SizedBox(width: 10),
            Expanded(child: _numberCard('168', 'Kızılay', RadarColors.infoCyan)),
          ],
        ),
        const SizedBox(height: 18),

        const Text(
          'DEPREM ANINDA YAPILACAKLAR',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
            color: RadarColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        _guideItem(
          '1. ÇÖK',
          'Güvenli ve sağlam bir eşyanın (masa, yatak veya koltuk yanı) yanında diz üstü çökün.',
          Icons.arrow_downward_rounded,
          RadarColors.liveGreen,
        ),
        _guideItem(
          '2. KAPAN',
          'Başınızı ve ensenizi iki elinizle koruyarak düşebilecek nesnelerden kendinizi gizleyin.',
          Icons.shield_outlined,
          RadarColors.infoCyan,
        ),
        _guideItem(
          '3. TUTUN',
          'Sarsıntı tamamen durana kadar sağlam bir noktaya tutunarak bekleyin; balkon, merdiven ve asansörden uzak durun.',
          Icons.pan_tool_alt_outlined,
          RadarColors.warningAmber,
        ),
        _guideItem(
          '4. SARSINTI SONRASI',
          'Doğalgaz, elektrik ve su vanalarını kapatın; acil durum çantanızı alıp toplanma alanına gidin.',
          Icons.exit_to_app_rounded,
          RadarColors.criticalRed,
        ),
      ],
    );
  }

  Widget _numberCard(String number, String title, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: RadarColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: [
          Text(
            number,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: RadarColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _guideItem(String title, String body, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RadarColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RadarColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: RadarColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
