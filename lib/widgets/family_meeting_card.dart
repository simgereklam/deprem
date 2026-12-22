// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../services/shelter_service.dart';
import '../theme/radar_theme.dart';

/// Aile Buluşma Noktası Planı (en fazla 2 kalıcı buluşma alanı + 3D rota + tek tık WhatsApp aile planı).
class FamilyMeetingCard extends StatelessWidget {
  final List<FamilyMeetingPoint> meetingPoints;
  final double currentLat;
  final double currentLon;
  final String currentLocationLabel;
  final ShelterPoint? nearestShelter;
  final ValueChanged<List<FamilyMeetingPoint>> onUpdatePoints;
  final ValueChanged<FamilyMeetingPoint> onRouteToPoint;
  final VoidCallback onShareFamilyPlan;

  const FamilyMeetingCard({
    super.key,
    required this.meetingPoints,
    required this.currentLat,
    required this.currentLon,
    required this.currentLocationLabel,
    required this.nearestShelter,
    required this.onUpdatePoints,
    required this.onRouteToPoint,
    required this.onShareFamilyPlan,
  });

  Future<void> _addPointDialog(
    BuildContext context, {
    required String defaultName,
    required double lat,
    required double lon,
  }) async {
    if (meetingPoints.length >= 2) return;
    final nameCtrl = TextEditingController(text: defaultName);
    final noteCtrl = TextEditingController();

    final created = await showDialog<FamilyMeetingPoint>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RadarColors.surface,
        title: Text('${meetingPoints.length + 1}. Aile Buluşma Noktası'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Buluşma Alanı Adı (örn. Cumhuriyet Parkı)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Kısa Not (örn. Kuzey kapısı önü)',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Konum: ${lat.toStringAsFixed(5)}°K, ${lon.toStringAsFixed(5)}°D',
              style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              final n = nameCtrl.text.trim();
              if (n.isNotEmpty) {
                Navigator.of(ctx).pop(
                  FamilyMeetingPoint(
                    name: n,
                    note: noteCtrl.text.trim(),
                    latitude: lat,
                    longitude: lon,
                  ),
                );
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    nameCtrl.dispose();
    noteCtrl.dispose();

    if (created != null) {
      onUpdatePoints([...meetingPoints, created]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: RadarColors.liveGreen.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.holiday_village_rounded, color: RadarColors.liveGreen, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aile Buluşma Noktası Planı',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Telefonlar çekmese bile 3D haritada sabit görünür (En fazla 2 nokta)',
                        style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (meetingPoints.isEmpty)
              const Text(
                'Henüz buluşma noktası kaydedilmedi. Mevcut GPS konumunuzu veya en yakın toplanma alanını aile buluşma noktası olarak belirleyin.',
                style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
              )
            else
              ...meetingPoints.asMap().entries.map((entry) {
                final idx = entry.key;
                final pt = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: RadarColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: RadarColors.liveGreen.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: RadarColors.liveGreen.withValues(alpha: 0.2),
                        child: Text(
                          '${idx + 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            color: RadarColors.liveGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pt.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              pt.note.isNotEmpty
                                  ? pt.note
                                  : '${pt.latitude.toStringAsFixed(4)}°K, ${pt.longitude.toStringAsFixed(4)}°D',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: RadarColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => onRouteToPoint(pt),
                        child: const Text('3D Rota', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      IconButton(
                        tooltip: 'Sil',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: RadarColors.criticalRed,
                          size: 19,
                        ),
                        onPressed: () {
                          final next = [...meetingPoints]..removeAt(idx);
                          onUpdatePoints(next);
                        },
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 6),
            if (meetingPoints.length < 2)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.my_location_rounded, size: 16, color: RadarColors.infoCyan),
                    label: const Text('Mevcut Konumu Kaydet', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => _addPointDialog(
                      context,
                      defaultName: '$currentLocationLabel Buluşma Noktası',
                      lat: currentLat,
                      lon: currentLon,
                    ),
                  ),
                  if (nearestShelter != null)
                    ActionChip(
                      avatar: const Icon(Icons.park_rounded, size: 16, color: RadarColors.liveGreen),
                      label: const Text('En Yakın Parkı Kaydet', style: TextStyle(fontSize: 11.5)),
                      onPressed: () => _addPointDialog(
                        context,
                        defaultName: nearestShelter!.name,
                        lat: nearestShelter!.latitude,
                        lon: nearestShelter!.longitude,
                      ),
                    ),
                ],
              ),
            if (meetingPoints.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RadarColors.liveGreen,
                    side: BorderSide(color: RadarColors.liveGreen.withValues(alpha: 0.55)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onShareFamilyPlan,
                  icon: const Icon(Icons.share_location_rounded, size: 17),
                  label: const Text(
                    'Aile Buluşma Planını WhatsApp ile Paylaş',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
