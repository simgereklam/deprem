// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../theme/radar_theme.dart';

/// Deprem kaydına dokunulduğunda açılan ayrıntılı bilgi kartı.
class EarthquakeDetailSheet extends StatelessWidget {
  final Earthquake earthquake;
  final TurkishCity selectedCity;
  final double? userLat;
  final double? userLon;
  final String? locationLabel;
  final double soilBoostMmi;
  final VoidCallback? onShowOnFullMap;
  final VoidCallback? onOpenRegionCamera;
  final ValueChanged<FeltQuakeEntry>? onLogFelt;

  const EarthquakeDetailSheet({
    super.key,
    required this.earthquake,
    required this.selectedCity,
    this.userLat,
    this.userLon,
    this.locationLabel,
    this.soilBoostMmi = 0.0,
    this.onShowOnFullMap,
    this.onOpenRegionCamera,
    this.onLogFelt,
  });

  static Future<void> show(
    BuildContext context, {
    required Earthquake earthquake,
    required TurkishCity selectedCity,
    double? userLat,
    double? userLon,
    String? locationLabel,
    double soilBoostMmi = 0.0,
    VoidCallback? onShowOnFullMap,
    VoidCallback? onOpenRegionCamera,
    ValueChanged<FeltQuakeEntry>? onLogFelt,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RadarColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(color: RadarColors.border),
      ),
      builder: (_) => EarthquakeDetailSheet(
        earthquake: earthquake,
        selectedCity: selectedCity,
        userLat: userLat,
        userLon: userLon,
        locationLabel: locationLabel,
        soilBoostMmi: soilBoostMmi,
        onShowOnFullMap: onShowOnFullMap,
        onOpenRegionCamera: onOpenRegionCamera,
        onLogFelt: onLogFelt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = RadarColors.forMagnitude(earthquake.magnitude);
    final distanceKm = earthquake.distanceKmTo(
      userLat ?? selectedCity.latitude,
      userLon ?? selectedCity.longitude,
    );
    final pWaveSec = earthquake.estimatedPWaveSeconds(distanceKm);
    final sWaveSec = earthquake.estimatedSWaveSeconds(distanceKm);
    final effectiveLabel = locationLabel ?? selectedCity.name;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: RadarColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: color.withValues(alpha: 0.6), width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      earthquake.magnitude.toStringAsFixed(1),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _badge(earthquake.severityLabel, color),
                            _badge(earthquake.providerLabel, RadarColors.infoCyan),
                            if (earthquake.confirmedCount > 1)
                              _badge(
                                '${earthquake.confirmedCount}/4 DOĞRULANDI',
                                RadarColors.liveGreen,
                              ),
                            if (earthquake.isTsunamiRisk)
                              _badge('🌊 TSUNAMİ RİSKİ', RadarColors.criticalRed),
                            _badge(
                              earthquake.estimatedFeltLabelAt(
                                distanceKm,
                                soilBoostMmi: soilBoostMmi,
                              ),
                              RadarColors.warningAmber,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          earthquake.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: RadarColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${earthquake.formattedDateTime} • ${earthquake.relativeTimeFrom(DateTime.now().toUtc())}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: RadarColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (earthquake.isTsunamiRisk) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RadarColors.criticalRed.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: RadarColors.criticalRed),
                  ),
                  child: const Text(
                    '🌊 TSUNAMİ UYARISI: Deniz/kıyı kaynaklı sığ ve büyük deprem! Kıyı şeridinden uzaklaşıp yüksek noktalara çıkın.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: RadarColors.textPrimary,
                    ),
                  ),
                ),
              ],
              if (onShowOnFullMap != null) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RadarColors.liveGreen,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onShowOnFullMap!();
                    },
                    icon: const Icon(Icons.view_in_ar_rounded, size: 20),
                    label: const Text(
                      '3D CANLI HARİTADA GÖSTER (BİNA + UYDU)',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
              if (onOpenRegionCamera != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RadarColors.warningAmber,
                      side: const BorderSide(color: RadarColors.warningAmber, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onOpenRegionCamera!();
                    },
                    icon: const Icon(Icons.videocam_rounded, size: 20),
                    label: const Text(
                      '📹 BÖLGE CANLI ŞEHİR KAMERASINA BAĞLAN',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _metricTile(
                      label: 'Derinlik',
                      value: '${earthquake.depthKm.toStringAsFixed(1)} km',
                      icon: Icons.vertical_align_bottom,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _metricTile(
                      label: '$effectiveLabel Uzaklık',
                      value: '${distanceKm.round()} km',
                      icon: Icons.near_me_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _metricTile(
                      label: 'Koordinat',
                      value:
                          '${earthquake.latitude.toStringAsFixed(3)}°K, ${earthquake.longitude.toStringAsFixed(3)}°D',
                      icon: Icons.my_location,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _metricTile(
                      label: 'Tahmini P / S Dalgası',
                      value: '${pWaveSec.round()} sn / ${sWaveSec.round()} sn',
                      icon: Icons.waves,
                    ),
                  ),
                ],
              ),
              if (earthquake.closestCities.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'MERKEZ ÜSSÜNE EN YAKIN İLLER',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: RadarColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: earthquake.closestCities.take(5).map((city) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: RadarColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: RadarColors.border),
                      ),
                      child: Text(
                        '${city.name} (${city.distanceKm.round()} km)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: RadarColors.textPrimary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (onLogFelt != null) ...[
                const SizedBox(height: 18),
                _FeltLoggerSection(
                  earthquake: earthquake,
                  onSave: onLogFelt!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: color,
        ),
      ),
    );
  }

  Widget _metricTile({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: RadarColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RadarColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: RadarColors.infoCyan),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: RadarColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: RadarColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeltLoggerSection extends StatefulWidget {
  final Earthquake earthquake;
  final ValueChanged<FeltQuakeEntry> onSave;

  const _FeltLoggerSection({
    required this.earthquake,
    required this.onSave,
  });

  @override
  State<_FeltLoggerSection> createState() => _FeltLoggerSectionState();
}

class _FeltLoggerSectionState extends State<_FeltLoggerSection> {
  String _selectedLevel = 'Orta';
  final TextEditingController _noteCtrl = TextEditingController();
  bool _saved = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: RadarColors.surfaceElevated,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: (_saved ? RadarColors.liveGreen : RadarColors.infoCyan).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _saved ? Icons.check_circle_rounded : Icons.edit_note_rounded,
                size: 18,
                color: _saved ? RadarColors.liveGreen : RadarColors.infoCyan,
              ),
              const SizedBox(width: 6),
              Text(
                _saved
                    ? 'Günlüğünüze Kaydedildi (Ben de Hissettim)'
                    : 'BEN DE HİSSETTİM (KİŞİSEL GÜNLÜK)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: _saved ? RadarColors.liveGreen : RadarColors.infoCyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['Hafif', 'Orta', 'Şiddetli'].map((lvl) {
              final selected = _selectedLevel == lvl;
              final c = lvl == 'Şiddetli'
                  ? RadarColors.criticalRed
                  : lvl == 'Orta'
                      ? RadarColors.warningAmber
                      : RadarColors.liveGreen;
              return ChoiceChip(
                label: Text(
                  lvl,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.black : RadarColors.textPrimary,
                  ),
                ),
                selected: selected,
                showCheckmark: false,
                selectedColor: c,
                backgroundColor: RadarColors.surface,
                onSelected: (_) => setState(() {
                  _selectedLevel = lvl;
                  _saved = false;
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _noteCtrl,
                  style: const TextStyle(fontSize: 12),
                  decoration: InputDecoration(
                    hintText: 'Kısa not (örn. 4. katta avize sallandı)',
                    hintStyle: const TextStyle(fontSize: 11.5, color: RadarColors.textMuted),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    filled: true,
                    fillColor: RadarColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: RadarColors.border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RadarColors.infoCyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
                onPressed: () {
                  widget.onSave(
                    FeltQuakeEntry(
                      quakeId: widget.earthquake.id,
                      title: widget.earthquake.title,
                      magnitude: widget.earthquake.magnitude,
                      feltLevel: _selectedLevel,
                      note: _noteCtrl.text.trim(),
                      savedAtUtc: DateTime.now().toUtc(),
                    ),
                  );
                  setState(() => _saved = true);
                },
                child: const Text('Kaydet', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
