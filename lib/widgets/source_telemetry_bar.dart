// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/earthquake_service.dart';
import '../theme/radar_theme.dart';

/// 5 Hatlı Canlı Kaynak Sağlık & Gecikme (ms) Telemetri Şeridi.
class SourceTelemetryBar extends StatelessWidget {
  final bool wsConnected;
  final List<SourceLatency> telemetry;

  const SourceTelemetryBar({
    super.key,
    required this.wsConnected,
    required this.telemetry,
  });

  @override
  Widget build(BuildContext context) {
    if (telemetry.isEmpty && !wsConnected) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: 26,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          _pill(
            label: wsConnected ? 'EMSC WS: CANLI' : 'EMSC WS: BEKLİYOR',
            color: wsConnected ? RadarColors.infoCyan : RadarColors.warningAmber,
            icon: Icons.bolt_rounded,
          ),
          ...telemetry.map((t) {
            final col = !t.ok
                ? RadarColors.criticalRed
                : t.latencyMs <= 900
                    ? RadarColors.liveGreen
                    : RadarColors.warningAmber;
            final text = t.ok ? '${t.name} ${t.latencyMs}ms' : '${t.name} ✕';
            return _pill(
              label: text,
              color: col,
              icon: t.ok ? Icons.circle : Icons.error_outline,
            );
          }),
        ],
      ),
    );
  }

  Widget _pill({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 9, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
