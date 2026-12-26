// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/turkish_cities.dart';
import '../services/family_mesh_service.dart';
import '../theme/radar_theme.dart';

/// 3 Katmanlı Canlı Aile & Tanıdık Ağı + Otomatik Bölge Şehir Kamerası kontrol kartı.
class FamilyMeshAndCameraCard extends StatelessWidget {
  final String familyRoomCode;
  final bool autoBackgroundSmsEnabled;
  final bool hasSmsPermission;
  final bool autoConnectRegionCamera;
  final List<FamilyMeshAlert> familyAlerts;
  final bool isLoadingFamily;
  final ValueChanged<String> onSaveRoomCode;
  final ValueChanged<bool> onToggleAutoSms;
  final ValueChanged<bool> onToggleAutoCamera;
  final VoidCallback onRefreshFamily;
  final VoidCallback onBroadcastSafe;
  final VoidCallback onBroadcastSos;
  final ValueChanged<TurkishCity> onOpenCityCamera;

  const FamilyMeshAndCameraCard({
    super.key,
    required this.familyRoomCode,
    required this.autoBackgroundSmsEnabled,
    required this.hasSmsPermission,
    required this.autoConnectRegionCamera,
    required this.familyAlerts,
    required this.isLoadingFamily,
    required this.onSaveRoomCode,
    required this.onToggleAutoSms,
    required this.onToggleAutoCamera,
    required this.onRefreshFamily,
    required this.onBroadcastSafe,
    required this.onBroadcastSos,
    required this.onOpenCityCamera,
  });

  Future<void> _editRoomCodeDialog(BuildContext context) async {
    final ctrl = TextEditingController(text: familyRoomCode);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RadarColors.surface,
        title: const Text('Canlı Aile Kodu (Ücretsiz & Hesapsız)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aileniz ve yakınlarınızla ortak gizli bir kod belirleyin (en az 4 karakter). '
              'Göçük SOS veya "Güvendeyim" sinyali anında ağdaki herkesin telefonuna düşer.',
              style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Aile Odası Kodu',
                hintText: 'örn. YILMAZ2026',
                prefixIcon: Icon(Icons.vpn_key_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Bağlan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved != null) onSaveRoomCode(saved);
  }

  @override
  Widget build(BuildContext context) {
    final hasRoom = FamilyMeshService.buildTopicName(familyRoomCode).isNotEmpty;
    final quickCities = [
      TurkishCities.findByName('Van'),
      TurkishCities.findByName('İstanbul'),
      TurkishCities.findByName('Erzurum'),
      TurkishCities.findByName('İzmir'),
      TurkishCities.findByName('Tekirdağ'),
      TurkishCities.findByName('Kocaeli'),
      TurkishCities.findByName('Denizli'),
      TurkishCities.findByName('Trabzon'),
      TurkishCities.findByName('Antalya'),
    ];

    return Column(
      children: [
        // 1. CANLI AİLE & TANIDIK AĞI (ÜCRETSİZ & HESAPSIZ NTFY) + OTOMATİK SMS
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: (hasRoom ? RadarColors.liveGreen : RadarColors.infoCyan)
                  .withValues(alpha: 0.55),
            ),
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
                      Icons.hub_rounded,
                      color: hasRoom ? RadarColors.liveGreen : RadarColors.infoCyan,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Otomatik Aile & Tanıdık Bildirim Ağı',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            hasRoom
                                ? 'Bağlı Oda: ${familyRoomCode.toUpperCase()} • Ücretsiz Canlı Ağ'
                                : 'Hesapsız ücretsiz aile odası kurun — SOS anında herkese gider',
                            style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Aile Kodunu Düzenle',
                      onPressed: () => _editRoomCodeDialog(context),
                      icon: const Icon(Icons.edit_rounded, color: RadarColors.infoCyan, size: 19),
                    ),
                    if (hasRoom)
                      IconButton(
                        tooltip: 'Aile Durumlarını Yenile',
                        onPressed: isLoadingFamily ? null : onRefreshFamily,
                        icon: isLoadingFamily
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded, color: RadarColors.liveGreen, size: 20),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (!hasRoom)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RadarColors.infoCyan,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: () => _editRoomCodeDialog(context),
                      icon: const Icon(Icons.group_add_rounded, size: 18),
                      label: const Text(
                        'AİLE KODU BELİRLE & AĞA BAĞLAN',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                      ),
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: RadarColors.liveGreen,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: onBroadcastSafe,
                          icon: const Icon(Icons.verified_user_rounded, size: 17),
                          label: const Text(
                            'AĞA "GÜVENDEYİM"',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.2),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: RadarColors.criticalRed,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: onBroadcastSos,
                          icon: const Icon(Icons.sos_rounded, size: 17),
                          label: const Text(
                            'AĞA ACİL SOS YAY',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (familyAlerts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...familyAlerts.take(4).map((a) {
                      final col = a.isEmergency ? RadarColors.criticalRed : RadarColors.liveGreen;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: col.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: col.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${a.statusLabelTr} • ${a.sender} (${a.formattedTimeTr})',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: col,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    a.message,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.2,
                                      color: RadarColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ] else ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Son 24 saatte aile odasından gelen bildirim yok. Göçük SOS açıldığında otomatik yayınlanır.',
                      style: TextStyle(fontSize: 11.2, color: RadarColors.textSecondary),
                    ),
                  ],
                ],
                const Divider(color: RadarColors.border, height: 18),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'El Değmeden Otomatik Arka Plan Acil SMS',
                    style: TextStyle(fontSize: 12.8, fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    autoBackgroundSmsEnabled && hasSmsPermission
                        ? 'Aktif: 30 sn yanıt yoksa veya Göçük SOS başlarsa kayıtlı yakınlara otomatik GPS SMS gider'
                        : 'Açıldığında SMS izni ister; göçük altında ekrana basmadan otomatik SMS atar',
                    style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                  ),
                  value: autoBackgroundSmsEnabled,
                  onChanged: onToggleAutoSms,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. TÜRKİYE 81 İL CANLI BÖLGE KAMERALARI (DEPREM SİNYALİNDE OTOMATİK BAĞLANIR)
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: RadarColors.warningAmber.withValues(alpha: 0.5)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.videocam_rounded, color: RadarColors.warningAmber, size: 22),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Türkiye Canlı Deprem Bölgesi Kameraları',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'Örn. Van\'da deprem sinyali geldiğinde bölgedeki canlı şehir kameralarına otomatik bağlanır',
                            style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Deprem Sinyalinde Bölge Kamerasına Otomatik Bağlan',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text(
                    'Uzak şehirde M ≥ alarm eşiği deprem olunca en yakın canlı şehir kamerasını açar',
                    style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                  ),
                  value: autoConnectRegionCamera,
                  onChanged: onToggleAutoCamera,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: quickCities.map((city) {
                    return ActionChip(
                      avatar: const Icon(Icons.live_tv_rounded, size: 15, color: RadarColors.warningAmber),
                      label: Text(
                        '${city.name} Canlı',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                      ),
                      backgroundColor: RadarColors.surfaceElevated,
                      side: BorderSide(color: RadarColors.warningAmber.withValues(alpha: 0.45)),
                      onPressed: () => onOpenCityCamera(city),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
