// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../theme/radar_theme.dart';

/// Acil Tıbbi Kimlik Kartı ve Deprem Çantası Hazırlık Takipçisi.
class MedicalAndKitCard extends StatelessWidget {
  final EmergencyMedicalProfile profile;
  final List<String> checkedKitItems;
  final ValueChanged<EmergencyMedicalProfile> onSaveProfile;
  final ValueChanged<List<String>> onUpdateKit;

  const MedicalAndKitCard({
    super.key,
    required this.profile,
    required this.checkedKitItems,
    required this.onSaveProfile,
    required this.onUpdateKit,
  });

  static const List<String> _kitItems = [
    'İçme Suyu (Kişi başı en az 4L)',
    'Bozulmayan Kuru Gıda & Konserve',
    'İlk Yardım Çantası & Düzenli İlaçlar',
    'El Feneri & Yedek Pil',
    'Dolu Powerbank & Şarj Kablosu',
    'Düdük & Toz Maskesi',
    'Kimlik / Tapu Fotokopileri & Nakit Para',
    'Termal Battaniye & Yedek Kıyafet',
    'Hijyen Malzemeleri & Islak Mendil',
  ];

  Future<void> _editMedical(BuildContext context) async {
    final nameCtrl = TextEditingController(text: profile.fullName);
    final bloodCtrl = TextEditingController(text: profile.bloodType);
    final allergyCtrl = TextEditingController(text: profile.allergies);
    final medCtrl = TextEditingController(text: profile.medications);

    final saved = await showDialog<EmergencyMedicalProfile>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RadarColors.surface,
        title: const Text('Acil Tıbbi Kimlik'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Ad Soyad'),
              ),
              TextField(
                controller: bloodCtrl,
                decoration: const InputDecoration(labelText: 'Kan Grubu (örn. A Rh+)'),
              ),
              TextField(
                controller: allergyCtrl,
                decoration: const InputDecoration(labelText: 'Alerjiler'),
              ),
              TextField(
                controller: medCtrl,
                decoration: const InputDecoration(labelText: 'Düzenli İlaç / Kronik Hastalık'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop(
                EmergencyMedicalProfile(
                  fullName: nameCtrl.text.trim(),
                  bloodType: bloodCtrl.text.trim(),
                  allergies: allergyCtrl.text.trim(),
                  medications: medCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    nameCtrl.dispose();
    bloodCtrl.dispose();
    allergyCtrl.dispose();
    medCtrl.dispose();

    if (saved != null) onSaveProfile(saved);
  }

  @override
  Widget build(BuildContext context) {
    final completedCount = _kitItems.where((item) => checkedKitItems.contains(item)).length;
    final progress = completedCount / _kitItems.length;

    return Column(
      children: [
        // ACİL TIBBİ KİMLİK KARTI
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: RadarColors.criticalRed.withValues(alpha: 0.45)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.medical_information_rounded,
                        color: RadarColors.criticalRed, size: 22),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Acil Tıbbi Kimlik (SOS & BLE İçin)',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _editMedical(context),
                      child: Text(profile.isEmpty ? 'Ekle' : 'Düzenle'),
                    ),
                  ],
                ),
                if (profile.isEmpty)
                  const Text(
                    'Kan grubu, alerji ve ilaç bilginizi ekleyin; hem kurtarma ekiplerine görünür hem SOS mesajına eklenir.',
                    style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (profile.bloodType.isNotEmpty)
                        _medBadge('Kan: ${profile.bloodType}', RadarColors.criticalRed),
                      if (profile.fullName.isNotEmpty)
                        _medBadge(profile.fullName, RadarColors.infoCyan),
                      if (profile.allergies.isNotEmpty)
                        _medBadge('Alerji: ${profile.allergies}', RadarColors.warningAmber),
                      if (profile.medications.isNotEmpty)
                        _medBadge('İlaç: ${profile.medications}', RadarColors.liveGreen),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // DEPREM ÇANTASI HAZIRLIK TAKİPÇİSİ
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: RadarColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            leading: const Icon(Icons.backpack_rounded, color: RadarColors.warningAmber),
            title: const Text(
              'Deprem Çantası Hazırlık Kontrolü',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: RadarColors.background,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      progress >= 0.8 ? RadarColors.liveGreen : RadarColors.warningAmber,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$completedCount / ${_kitItems.length} hazır (%${(progress * 100).round()})',
                  style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                ),
              ],
            ),
            children: _kitItems.map((item) {
              final checked = checkedKitItems.contains(item);
              return CheckboxListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                activeColor: RadarColors.liveGreen,
                value: checked,
                title: Text(
                  item,
                  style: TextStyle(
                    fontSize: 12.5,
                    decoration: checked ? TextDecoration.lineThrough : null,
                    color: checked ? RadarColors.textMuted : RadarColors.textPrimary,
                  ),
                ),
                onChanged: (val) {
                  final next = [...checkedKitItems];
                  if (val == true && !next.contains(item)) {
                    next.add(item);
                  } else if (val == false) {
                    next.remove(item);
                  }
                  onUpdateKit(next);
                },
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _medBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}
