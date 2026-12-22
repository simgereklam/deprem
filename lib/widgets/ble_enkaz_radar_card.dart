// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/native_monitor_service.dart';
import '../theme/radar_theme.dart';

/// İnternetsiz Bluetooth Low Energy (BLE) Enkaz SOS, Mini Mesh Durum Kodu ve Çapraz Cihaz Sarsıntı Radarı.
class BleEnkazRadarCard extends StatelessWidget {
  final bool isBroadcasting;
  final bool isScanning;
  final bool bluetoothEnabled;
  final bool geigerEnabled;
  final String selectedStatusCode;
  final List<BleSosBeacon> beacons;
  final VoidCallback onToggleBroadcast;
  final VoidCallback onToggleScan;
  final VoidCallback? onToggleGeiger;
  final ValueChanged<String>? onSelectStatusCode;

  const BleEnkazRadarCard({
    super.key,
    required this.isBroadcasting,
    required this.isScanning,
    required this.bluetoothEnabled,
    this.geigerEnabled = true,
    this.selectedStatusCode = 'SOS',
    required this.beacons,
    required this.onToggleBroadcast,
    required this.onToggleScan,
    this.onToggleGeiger,
    this.onSelectStatusCode,
  });

  static const _statusOptions = [
    ('SOS', 'SOS'),
    ('OK', 'İyiyim'),
    ('INJ', 'Yaralıyım'),
    ('GRP', '2+ Kişi'),
    ('MED', 'Su/İlaç'),
  ];

  @override
  Widget build(BuildContext context) {
    final active = isBroadcasting || isScanning;
    return Material(
      color: active
          ? RadarColors.infoCyan.withValues(alpha: 0.1)
          : RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isBroadcasting
              ? RadarColors.criticalRed
              : isScanning
                  ? RadarColors.infoCyan
                  : RadarColors.border,
          width: active ? 1.6 : 1.0,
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
                  Icons.bluetooth_searching_rounded,
                  color: isBroadcasting ? RadarColors.criticalRed : RadarColors.infoCyan,
                  size: 24,
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'İnternetsiz Bluetooth Enkaz & Mini Mesh Radarı',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Şebeke kesikken SOS + durum kodu yayar, Geiger bipi ile yakın cihazları bulur',
                        style: TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!bluetoothEnabled) ...[
              const SizedBox(height: 8),
              const Text(
                'Not: Bluetooth kapalıysa cihaz ayarlarından Bluetooth\'u açın.',
                style: TextStyle(fontSize: 11, color: RadarColors.warningAmber),
              ),
            ],
            if (onSelectStatusCode != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _statusOptions.map((opt) {
                  final sel = selectedStatusCode == opt.$1;
                  return ChoiceChip(
                    label: Text(
                      opt.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: sel ? Colors.black : RadarColors.textPrimary,
                      ),
                    ),
                    selected: sel,
                    showCheckmark: false,
                    selectedColor: opt.$1 == 'OK'
                        ? RadarColors.liveGreen
                        : RadarColors.warningAmber,
                    backgroundColor: RadarColors.surfaceElevated,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onSelectStatusCode!(opt.$1),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isBroadcasting
                          ? RadarColors.criticalRed
                          : RadarColors.surfaceElevated,
                      foregroundColor: isBroadcasting ? Colors.white : RadarColors.criticalRed,
                      side: const BorderSide(color: RadarColors.criticalRed),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: onToggleBroadcast,
                    icon: Icon(
                      isBroadcasting ? Icons.cell_tower_rounded : Icons.podcasts_rounded,
                      size: 18,
                    ),
                    label: Text(
                      isBroadcasting ? 'YAYINI DURDUR' : 'SOS YAYINI AÇ',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isScanning ? RadarColors.infoCyan : RadarColors.surfaceElevated,
                      foregroundColor: isScanning ? Colors.black : RadarColors.infoCyan,
                      side: const BorderSide(color: RadarColors.infoCyan),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: onToggleScan,
                    icon: Icon(
                      isScanning ? Icons.radar_rounded : Icons.search_rounded,
                      size: 18,
                    ),
                    label: Text(
                      isScanning ? 'TARAMAYI DURDUR' : 'ENKAZ SİNYALİ TARA',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                    ),
                  ),
                ),
              ],
            ),
            if (isScanning) ...[
              const SizedBox(height: 10),
              if (onToggleGeiger != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    avatar: Icon(
                      geigerEnabled ? Icons.graphic_eq_rounded : Icons.volume_off_rounded,
                      size: 16,
                      color: geigerEnabled ? RadarColors.liveGreen : RadarColors.textMuted,
                    ),
                    label: Text(
                      geigerEnabled
                          ? '🔊 Geiger Yakınlık Bipi: AÇIK (Yaklaştıkça hızlanır)'
                          : '🔇 Geiger Yakınlık Bipi: KAPALI',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    onPressed: onToggleGeiger,
                  ),
                ),
              const SizedBox(height: 8),
              if (beacons.isEmpty)
                const Row(
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: RadarColors.infoCyan),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Çevredeki Anadolu Deprem Radarı BLE SOS & Sarsıntı sinyalleri taranıyor...',
                        style: TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
                      ),
                    ),
                  ],
                )
              else
                ...beacons.map((b) {
                  final isQuakeAlert = b.statusCode.toUpperCase() == 'QK';
                  final strengthColor = isQuakeAlert
                      ? RadarColors.criticalRed
                      : b.rssi >= -65
                          ? RadarColors.liveGreen
                          : b.rssi >= -80
                              ? RadarColors.warningAmber
                              : RadarColors.criticalRed;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isQuakeAlert
                          ? RadarColors.criticalRed.withValues(alpha: 0.16)
                          : RadarColors.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: strengthColor.withValues(alpha: 0.75)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isQuakeAlert ? Icons.warning_amber_rounded : Icons.person_pin_circle_rounded,
                          color: strengthColor,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${b.label}  •  Kan: ${b.bloodType}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: strengthColor.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      b.statusLabelTr,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        color: strengthColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                'Sinyal: ${b.rssi} dBm  •  Pil: ${b.battery >= 0 ? "%${b.battery}" : "?"}',
                                style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '~${b.distanceMeters.toStringAsFixed(1)} m',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: strengthColor,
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
