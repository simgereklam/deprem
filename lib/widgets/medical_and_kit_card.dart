// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../theme/radar_theme.dart';

/// Acil Tıbbi Kimlik Kartı ve Son Kullanma Tarihli (SKT) Deprem Çantası Hazırlık Takipçisi.
class MedicalAndKitCard extends StatelessWidget {
  final EmergencyMedicalProfile profile;
  final List<String> checkedKitItems;
  final Map<String, String> kitExpiryDates;
  final ValueChanged<EmergencyMedicalProfile> onSaveProfile;
  final ValueChanged<List<String>> onUpdateKit;
  final ValueChanged<Map<String, String>>? onUpdateKitExpiry;

  const MedicalAndKitCard({
    super.key,
    required this.profile,
    required this.checkedKitItems,
    this.kitExpiryDates = const {},
    required this.onSaveProfile,
    required this.onUpdateKit,
    this.onUpdateKitExpiry,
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

  static const Set<String> _perishableItems = {
    'İçme Suyu (Kişi başı en az 4L)',
    'Bozulmayan Kuru Gıda & Konserve',
    'İlk Yardım Çantası & Düzenli İlaçlar',
    'El Feneri & Yedek Pil',
  };

  DateTime? _parseIsoDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> _pickExpiryDate(BuildContext context, String item) async {
    if (onUpdateKitExpiry == null) return;
    final now = DateTime.now();
    final existing = _parseIsoDate(kitExpiryDates[item]);
    final initial = existing ?? now.add(const Duration(days: 180));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(2020)) ? now : initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      helpText: 'SKT Tarihi Seçin',
      cancelText: 'İptal',
      confirmText: 'Kaydet',
    );
    if (picked == null) return;
    final iso =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    final next = Map<String, String>.from(kitExpiryDates)..[item] = iso;
    onUpdateKitExpiry!(next);
  }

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
    final now = DateTime.now();
    int expiringAlertCount = 0;
    for (final item in _perishableItems) {
      final dt = _parseIsoDate(kitExpiryDates[item]);
      if (dt != null && dt.difference(now).inDays <= 30) {
        expiringAlertCount++;
      }
    }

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

        // DEPREM ÇANTASI HAZIRLIK & SKT TAKİPÇİSİ
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: expiringAlertCount > 0 ? RadarColors.criticalRed : RadarColors.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            leading: const Icon(Icons.backpack_rounded, color: RadarColors.warningAmber),
            title: const Text(
              'Deprem Çantası & SKT Takipçisi',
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
                  expiringAlertCount > 0
                      ? '$completedCount / ${_kitItems.length} hazır • ⚠️ $expiringAlertCount ürünün SKT\'si yaklaştı/geçti!'
                      : '$completedCount / ${_kitItems.length} hazır (%${(progress * 100).round()}) • Su/Gıda/Pil SKT takibi',
                  style: TextStyle(
                    fontSize: 11,
                    color: expiringAlertCount > 0
                        ? RadarColors.criticalRed
                        : RadarColors.textSecondary,
                    fontWeight: expiringAlertCount > 0 ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
            children: _kitItems.map((item) {
              final checked = checkedKitItems.contains(item);
              final isPerishable = _perishableItems.contains(item);
              final expiry = _parseIsoDate(kitExpiryDates[item]);
              final daysLeft = expiry?.difference(now).inDays;

              String? sktLabel;
              Color sktColor = RadarColors.infoCyan;
              if (expiry != null && daysLeft != null) {
                if (daysLeft < 0) {
                  sktLabel = 'SKT Geçti!';
                  sktColor = RadarColors.criticalRed;
                } else if (daysLeft <= 30) {
                  sktLabel = 'SKT: $daysLeft gün';
                  sktColor = RadarColors.warningAmber;
                } else {
                  sktLabel =
                      'SKT ${expiry.month.toString().padLeft(2, '0')}.${expiry.year}';
                  sktColor = RadarColors.liveGreen;
                }
              }

              return Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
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
                    ),
                  ),
                  if (isPerishable && onUpdateKitExpiry != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _pickExpiryDate(context, item),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: (sktLabel != null ? sktColor : RadarColors.textMuted)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: (sktLabel != null ? sktColor : RadarColors.border)
                                .withValues(alpha: 0.65),
                          ),
                        ),
                        child: Text(
                          sktLabel ?? 'SKT Gir',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: sktLabel != null ? sktColor : RadarColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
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
