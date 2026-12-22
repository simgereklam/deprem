// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/weather_service.dart';
import '../theme/radar_theme.dart';

/// Deprem sonrası dış ortam canlı hava durumu & soğuk gece hayatta kalma kartı (100% ücretsiz Open-Meteo).
class OutdoorWeatherCard extends StatelessWidget {
  final OutdoorWeather? weather;
  final String locationLabel;
  final bool isLoading;
  final VoidCallback onRefresh;

  const OutdoorWeatherCard({
    super.key,
    required this.weather,
    required this.locationLabel,
    required this.isLoading,
    required this.onRefresh,
  });

  IconData _iconForCode(int code) {
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 3) return Icons.cloud_queue_rounded;
    if (code <= 48) return Icons.foggy;
    if (code <= 67) return Icons.water_drop_rounded;
    if (code <= 77) return Icons.ac_unit_rounded;
    return Icons.thunderstorm_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final w = weather;
    final alertColor = w == null
        ? RadarColors.infoCyan
        : (w.tonightMinTempC <= 2.0
            ? RadarColors.criticalRed
            : (w.isColdNight || w.isRainOrSnow)
                ? RadarColors.warningAmber
                : RadarColors.liveGreen);

    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: alertColor.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  w != null ? _iconForCode(w.weatherCode) : Icons.thermostat_rounded,
                  color: alertColor,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Deprem Sonrası Dış Ortam Hava Durumu',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '$locationLabel • Ücretsiz Open-Meteo (Çevrimdışı önbellekli)',
                        style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Hava Durumunu Yenile',
                  onPressed: isLoading ? null : onRefresh,
                  icon: isLoading
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, color: RadarColors.infoCyan, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (w == null)
              const Text(
                'Dış ortam sıcaklığı ve gece don riski yükleniyor. Yenile butonuna dokunabilirsiniz.',
                style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
              )
            else ...[
              Row(
                children: [
                  _metricChip('Şu An', '${w.currentTempC.round()}°C', RadarColors.infoCyan),
                  const SizedBox(width: 8),
                  _metricChip(
                    'Gece En Düşük',
                    '${w.tonightMinTempC.round()}°C',
                    w.isColdNight ? RadarColors.criticalRed : RadarColors.liveGreen,
                  ),
                  const SizedBox(width: 8),
                  _metricChip('Rüzgâr', '${w.windKmh.round()} km/s', RadarColors.warningAmber),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: alertColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: alertColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  '${w.conditionTr} • ${w.survivalAdviceTr}',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: RadarColors.textPrimary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metricChip(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: RadarColors.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: RadarColors.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
