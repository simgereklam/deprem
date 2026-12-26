// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/weather_service.dart';
import '../theme/radar_theme.dart';

/// Canlı Meteoroloji Uydusu (EUMETSAT Meteosat + RainViewer Radar), Barometre & NOAA Uzay Hava Durumu kartı.
class OutdoorWeatherCard extends StatelessWidget {
  final OutdoorWeather? weather;
  final double? hardwareBarometerHpa;
  final WeatherSatelliteOverlay selectedOverlay;
  final ValueChanged<WeatherSatelliteOverlay>? onOverlayChanged;
  final String locationLabel;
  final bool isLoading;
  final VoidCallback onRefresh;

  const OutdoorWeatherCard({
    super.key,
    required this.weather,
    this.hardwareBarometerHpa,
    this.selectedOverlay = WeatherSatelliteOverlay.both,
    this.onOverlayChanged,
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
        : (w.tonightMinTempC <= 2.0 || w.isSevereWind
            ? RadarColors.criticalRed
            : (w.isColdNight || w.isRainOrSnow || w.isLowPressureStorm)
                ? RadarColors.warningAmber
                : RadarColors.liveGreen);

    final effectivePressure = hardwareBarometerHpa ?? w?.surfacePressureHpa;
    final pressureSource = hardwareBarometerHpa != null ? 'Donanım Barometre' : 'Open-Meteo';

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
                  w != null ? _iconForCode(w.weatherCode) : Icons.satellite_alt_rounded,
                  color: alertColor,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Canlı Meteoroloji Uydusu & Uzay Hava Durumu',
                        style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '$locationLabel • EUMETSAT Meteosat • RainViewer • NOAA SWPC',
                        style: const TextStyle(fontSize: 10.5, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Uydu & Hava Verisini Yenile',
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
            if (onOverlayChanged != null) ...[
              const SizedBox(height: 8),
              const Text(
                'HARİTA ÜZERİNDE CANLI HAVA UYDUSU KATMANI',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: RadarColors.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: WeatherSatelliteOverlay.values.map((mode) {
                  final active = mode == selectedOverlay;
                  return ChoiceChip(
                    label: Text(
                      mode.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: active ? Colors.black : RadarColors.textPrimary,
                      ),
                    ),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: RadarColors.infoCyan,
                    backgroundColor: RadarColors.surfaceElevated,
                    onSelected: (_) => onOverlayChanged!(mode),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 10),
            if (w == null)
              const Text(
                'Canlı uydu bulut katmanı, sıcaklık, basınç ve NOAA jeomanyetik fırtına verisi yükleniyor...',
                style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
              )
            else ...[
              Row(
                children: [
                  _metricChip('Şu An', '${w.currentTempC.round()}°C', RadarColors.infoCyan),
                  const SizedBox(width: 6),
                  _metricChip(
                    'Gece En Düşük',
                    '${w.tonightMinTempC.round()}°C',
                    w.isColdNight ? RadarColors.criticalRed : RadarColors.liveGreen,
                  ),
                  const SizedBox(width: 6),
                  _metricChip(
                    'Rüzgâr Hamle',
                    '${w.windGustKmh.round()} km/s',
                    w.isSevereWind ? RadarColors.criticalRed : RadarColors.warningAmber,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _metricChip(
                    'Basınç ($pressureSource)',
                    effectivePressure != null ? '${effectivePressure.round()} hPa' : '--',
                    w.isLowPressureStorm ? RadarColors.warningAmber : RadarColors.infoCyan,
                  ),
                  const SizedBox(width: 6),
                  _metricChip(
                    'Bulut / Yağış',
                    '%${w.cloudCoverPct} • %${w.precipitationProbPct}',
                    w.precipitationProbPct >= 50 ? RadarColors.warningAmber : RadarColors.liveGreen,
                  ),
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
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: RadarColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (w.noaaKpIndex != null && w.noaaKpIndex! >= 5.0
                            ? RadarColors.warningAmber
                            : RadarColors.infoCyan)
                        .withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.solar_power_rounded,
                      size: 16,
                      color: w.noaaKpIndex != null && w.noaaKpIndex! >= 5.0
                          ? RadarColors.warningAmber
                          : RadarColors.infoCyan,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'NOAA Güneş & Jeomanyetik: ${w.geomagneticStatusTr}',
                        style: const TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          color: RadarColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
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
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: RadarColors.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 9.5, color: RadarColors.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
