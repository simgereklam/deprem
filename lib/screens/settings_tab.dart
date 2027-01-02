// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../services/native_monitor_service.dart';
import '../theme/radar_theme.dart';

/// Veri kaynağı (3'lü Hızlı), 7/24 koruma, aile şehirleri, acil kişiler ve sesli uyarı ayarları.
class SettingsTab extends StatelessWidget {
  final AppSettings settings;
  final NativeMonitorStatus monitorStatus;
  final ValueChanged<AppSettings> onChanged;
  final VoidCallback onTestAlarm;
  final VoidCallback onTestNativeAlarm;
  final VoidCallback onTestVoiceAlert;
  final VoidCallback onRequestNotificationPermission;
  final VoidCallback onRequestBatteryExemption;
  final VoidCallback onRefreshGpsLocation;
  final ValueChanged<String>? onCallPhone;

  const SettingsTab({
    super.key,
    required this.settings,
    required this.monitorStatus,
    required this.onChanged,
    required this.onTestAlarm,
    required this.onTestNativeAlarm,
    required this.onTestVoiceAlert,
    required this.onRequestNotificationPermission,
    required this.onRequestBatteryExemption,
    required this.onRefreshGpsLocation,
    this.onCallPhone,
  });

  Future<void> _pickCity(BuildContext context, {bool forFamily = false}) async {
    final chosen = await showModalBottomSheet<TurkishCity>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RadarColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CityPickerSheet(
        currentCity: forFamily ? '' : settings.selectedCityName,
        title: forFamily ? 'Aile Şehri Ekle (En Fazla 3 İl)' : 'Referans Şehir Seçin (81 İl)',
      ),
    );
    if (chosen == null) return;

    if (forFamily) {
      if (settings.familyCityNames.contains(chosen.name)) return;
      if (settings.familyCityNames.length >= 3) return;
      onChanged(
        settings.copyWith(familyCityNames: [...settings.familyCityNames, chosen.name]),
      );
    } else {
      onChanged(settings.copyWith(selectedCityName: chosen.name));
    }
  }

  Future<void> _addEmergencyContact(BuildContext context) async {
    if (settings.emergencyContacts.length >= 3) return;
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    final created = await showDialog<EmergencyContact>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: RadarColors.surface,
          title: const Text('Acil Durum Kişisi Ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ad Soyad / Yakınlık (örn. Annem)',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Telefon Numarası (örn. 05XX...)',
                  prefixIcon: Icon(Icons.phone_outlined),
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
              onPressed: () {
                final n = nameCtrl.text.trim();
                final p = phoneCtrl.text.trim();
                if (n.isNotEmpty && p.isNotEmpty) {
                  Navigator.of(ctx).pop(EmergencyContact(name: n, phone: p));
                }
              },
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();

    if (created != null) {
      onChanged(
        settings.copyWith(
          emergencyContacts: [...settings.emergencyContacts, created],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        _sectionTitle('7/24 ARKA PLAN KORUMASI (ANDROID SERVİSİ)'),
        _card(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('7/24 Arka Plan Deprem İzleme'),
                subtitle: const Text(
                  'Ekran kilitliyken ve uygulama kapalıyken bildirim + siren verir',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.backgroundMonitorEnabled,
                onChanged: (v) => onChanged(settings.copyWith(backgroundMonitorEnabled: v)),
              ),
              const Divider(color: RadarColors.border),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('STA/LTA P-Dalgası Erken Uyarı Nöbeti'),
                subtitle: Text(
                  'Yalnızca ekran kapalı, düz zeminde sabit ve jiroskop hareketsizken (eşik ${settings.nightGuardThresholdG.toStringAsFixed(2)}g) gerçek deprem salınımında çalar; ele alınca çalmaz',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.nightGuardEnabled,
                onChanged: (v) => onChanged(settings.copyWith(nightGuardEnabled: v)),
              ),
              if (settings.nightGuardEnabled) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Yalnızca Şarjdayken Aktif (Yanlış Alarm Koruması)'),
                  subtitle: const Text(
                    'Önerilen: Yalnızca şarja takılı ve ekran kapalıyken çalışır; telefonu eline alınca jiroskop + eğim filtresi alarmı anında engeller',
                    style: TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
                  ),
                  value: settings.nightGuardChargingOnly,
                  onChanged: (v) => onChanged(settings.copyWith(nightGuardChargingOnly: v)),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Sensör Hassasiyeti', style: TextStyle(fontSize: 13)),
                    Text(
                      '${settings.nightGuardThresholdG.toStringAsFixed(2)} g',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: RadarColors.warningAmber,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: 0.22,
                  max: 0.60,
                  divisions: 19,
                  value: settings.nightGuardThresholdG.clamp(0.22, 0.60),
                  activeColor: RadarColors.warningAmber,
                  onChanged: (v) => onChanged(
                    settings.copyWith(nightGuardThresholdG: double.parse(v.toStringAsFixed(2))),
                  ),
                ),
              ],
              const Divider(color: RadarColors.border),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Akıllı Gece / Gündüz Nöbet Profili'),
                subtitle: Text(
                  '${settings.nightStartHour.toString().padLeft(2, '0')}:00 – ${settings.nightEndHour.toString().padLeft(2, '0')}:00 arası AFAD/Kandilli/EMSC alarm eşiğini otomatik M ≥ ${settings.nightAlarmThreshold.toStringAsFixed(1)} yapar',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.nightProfileEnabled,
                onChanged: (v) => onChanged(settings.copyWith(nightProfileEnabled: v)),
              ),
              if (settings.nightProfileEnabled) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Gece Otomatik Alarm Eşiği', style: TextStyle(fontSize: 13)),
                    Text(
                      'M ≥ ${settings.nightAlarmThreshold.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: RadarColors.infoCyan,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: 3.5,
                  max: 5.0,
                  divisions: 15,
                  value: settings.nightAlarmThreshold.clamp(3.5, 5.0),
                  activeColor: RadarColors.infoCyan,
                  label: settings.nightAlarmThreshold.toStringAsFixed(1),
                  onChanged: (v) => onChanged(
                    settings.copyWith(nightAlarmThreshold: double.parse(v.toStringAsFixed(1))),
                  ),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Gece Elektrik Kesintisi Otomatik Kaçış Feneri'),
                subtitle: const Text(
                  'Gece büyük deprem alarmı çaldığında kamera fenerini otomatik sabit yakar',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.autoEscapeFlashlight,
                onChanged: (v) => onChanged(settings.copyWith(autoEscapeFlashlight: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Kilit Ekranında Tıbbi Kimlik Kartı'),
                subtitle: const Text(
                  'Kan grubunuz, alerjileriniz ve acil numaranız kilit ekranında kurtarma ekiplerine görünür',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.lockscreenMedicalCardEnabled,
                onChanged: (v) => onChanged(settings.copyWith(lockscreenMedicalCardEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('72 Saatlik Afet Pil Tasarrufu Modu'),
                subtitle: const Text(
                  'Radar animasyonunu durdurur ve yenilemeyi 60 sn yapar; acil uyarı, GPS ve BLE SOS tam güçte kalır',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.disasterBatteryMode,
                onChanged: (v) => onChanged(settings.copyWith(disasterBatteryMode: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Otonom Butonsuz Canlı Harita Modu'),
                subtitle: const Text(
                  'Harita kalabalık butonsuz açılır, son depreme otomatik odaklanır; noktaya dokununca bilgi verir',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.autoPilotMapEnabled,
                onChanged: (v) => onChanged(settings.copyWith(autoPilotMapEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('İlk Açılışta Tam Ekran Canlı Harita'),
                subtitle: const Text(
                  'Uygulama açılır açılmaz tam ekran Türkiye haritası ve canlı etki simülasyonu otomatik başlar',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.autoOpenFullscreenMap,
                onChanged: (v) => onChanged(settings.copyWith(autoOpenFullscreenMap: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Şiddetli Sarsıntıda Otomatik Enkaz Kontrolü'),
                subtitle: const Text(
                  'Uygulama açıkken cihaz sabit zeminde ≥ 0.55g sürekli sismik salınım (≥ 2 sn) algılarsa "İyi misin?" sayacını açar',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.autoRubbleOnHeavyShake,
                onChanged: (v) => onChanged(settings.copyWith(autoRubbleOnHeavyShake: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Deprem Sinyalinde Bölge Canlı Kamerasına Otomatik Bağlan'),
                subtitle: const Text(
                  'Örn. Van\'da M ≥ eşik deprem geldiğinde en yakın Türkiye canlı şehir kameralarını otomatik açar',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.autoConnectRegionCamera,
                onChanged: (v) => onChanged(settings.copyWith(autoConnectRegionCamera: v)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.apartment_rounded, color: RadarColors.warningAmber),
                title: const Text('Bina / Kat / Daire Notu (Göçük Altı İçin)'),
                subtitle: Text(
                  settings.residenceFloorNote.isNotEmpty
                      ? settings.residenceFloorNote
                      : 'Henüz girilmedi — GPS çekmese bile SMS ve kilit ekranında görünür',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                trailing: const Icon(Icons.edit_outlined, size: 19),
                onTap: () async {
                  final ctrl = TextEditingController(text: settings.residenceFloorNote);
                  final saved = await showDialog<String>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: RadarColors.surface,
                      title: const Text('Bina / Kat / Daire Notu'),
                      content: TextField(
                        controller: ctrl,
                        decoration: const InputDecoration(
                          hintText: 'örn. 3. Kat, Daire 7 — Arka Cephe',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('İptal'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
                          child: const Text('Kaydet'),
                        ),
                      ],
                    ),
                  );
                  ctrl.dispose();
                  if (saved != null) {
                    onChanged(settings.copyWith(residenceFloorNote: saved));
                  }
                },
              ),
              const Divider(color: RadarColors.border),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  monitorStatus.hasNotificationPermission
                      ? Icons.notifications_active
                      : Icons.notifications_off,
                  color: monitorStatus.hasNotificationPermission
                      ? RadarColors.liveGreen
                      : RadarColors.warningAmber,
                ),
                title: const Text('Android Bildirim İzni'),
                subtitle: Text(
                  monitorStatus.hasNotificationPermission
                      ? 'İzin verildi'
                      : 'Acil uyarılar için izin vermeniz gerekir',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                trailing: monitorStatus.hasNotificationPermission
                    ? const Icon(Icons.check_circle, color: RadarColors.liveGreen)
                    : TextButton(
                        onPressed: onRequestNotificationPermission,
                        child: const Text('İzin Ver'),
                      ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.battery_saver_rounded,
                  color: monitorStatus.batteryOptimizationIgnored
                      ? RadarColors.liveGreen
                      : RadarColors.infoCyan,
                ),
                title: const Text('Pil Kısıtlaması (Xiaomi / MIUI / Android)'),
                subtitle: Text(
                  monitorStatus.batteryOptimizationIgnored
                      ? 'Kısıtlama kaldırıldı — servis kesintisiz çalışır'
                      : 'Telefonun servisi kapatmaması için pil kısıtlamasını kaldırın',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                trailing: monitorStatus.batteryOptimizationIgnored
                    ? const Icon(Icons.check_circle, color: RadarColors.liveGreen)
                    : TextButton(
                        onPressed: onRequestBatteryExemption,
                        child: const Text('Kaldır'),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _sectionTitle('AİLE ŞEHİRLERİ & ACİL DURUM KİŞİLERİ'),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Aile Şehirleri Takibi (En fazla 3)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  if (settings.familyCityNames.length < 3)
                    TextButton.icon(
                      onPressed: () => _pickCity(context, forFamily: true),
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text('Şehir Ekle'),
                    ),
                ],
              ),
              const Text(
                'Ailenizin yaşadığı şehirlere yakın deprem olursa özel uyarı verilir.',
                style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
              ),
              const SizedBox(height: 8),
              if (settings.familyCityNames.isEmpty)
                const Text(
                  'Henüz aile şehri eklenmedi.',
                  style: TextStyle(fontSize: 12, color: RadarColors.textMuted),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: settings.familyCityNames.map((cityName) {
                    return Chip(
                      backgroundColor: RadarColors.warningAmber.withValues(alpha: 0.16),
                      side: BorderSide(color: RadarColors.warningAmber.withValues(alpha: 0.6)),
                      label: Text(
                        '💛 $cityName',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      onDeleted: () {
                        final next = settings.familyCityNames
                            .where((c) => c != cityName)
                            .toList();
                        onChanged(settings.copyWith(familyCityNames: next));
                      },
                    );
                  }).toList(),
                ),
              const Divider(color: RadarColors.border, height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Acil Durum Kişileri (En fazla 3)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  if (settings.emergencyContacts.length < 3)
                    TextButton.icon(
                      onPressed: () => _addEmergencyContact(context),
                      icon: const Icon(Icons.person_add_alt_1, size: 17),
                      label: const Text('Kişi Ekle'),
                    ),
                ],
              ),
              const Text(
                '"Güvendeyim" veya "Yardım Lazım" mesajları GPS konumunuzla bu kişilere hazırlanır.',
                style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
              ),
              const SizedBox(height: 6),
              if (settings.emergencyContacts.isEmpty)
                const Text(
                  'Henüz kişi eklenmedi.',
                  style: TextStyle(fontSize: 12, color: RadarColors.textMuted),
                )
              else
                ...settings.emergencyContacts.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final contact = entry.value;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.contact_phone_rounded, color: RadarColors.liveGreen),
                    title: Text(contact.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(contact.phone, style: const TextStyle(fontSize: 12)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onCallPhone != null)
                          IconButton(
                            tooltip: 'Ara',
                            icon: const Icon(
                              Icons.call_rounded,
                              color: RadarColors.liveGreen,
                              size: 20,
                            ),
                            onPressed: () => onCallPhone!(contact.phone),
                          ),
                        IconButton(
                          tooltip: 'Sil',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: RadarColors.criticalRed,
                            size: 20,
                          ),
                          onPressed: () {
                            final next = [...settings.emergencyContacts]..removeAt(idx);
                            onChanged(settings.copyWith(emergencyContacts: next));
                          },
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _sectionTitle('VERİ KAYNAĞI (4\'LÜ SÜPER ÇEKİRDEK)'),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Birincil Deprem Kaynağı',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 4),
              const Text(
                "4'lü Süper mod Kandilli + AFAD + EMSC (7/24 WebSocket) + USGS'i paralel dinleyip çapraz doğrular.",
                style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: EarthquakeProvider.values.map((prov) {
                  final selected = settings.provider == prov;
                  return ChoiceChip(
                    label: Text(
                      prov.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: selected ? Colors.black : RadarColors.textPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: RadarColors.liveGreen,
                    backgroundColor: RadarColors.surfaceElevated,
                    onSelected: (_) => onChanged(settings.copyWith(provider: prov)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Yenileme Sıklığı',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  DropdownButton<int>(
                    value: settings.refreshSeconds,
                    dropdownColor: RadarColors.surfaceElevated,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 10, child: Text('10 saniye')),
                      DropdownMenuItem(value: 15, child: Text('15 saniye')),
                      DropdownMenuItem(value: 30, child: Text('30 saniye')),
                      DropdownMenuItem(value: 60, child: Text('60 saniye')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        onChanged(settings.copyWith(refreshSeconds: val));
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _sectionTitle('KONUM VE RADAR'),
        _card(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Otomatik Canlı GPS Konumu'),
                subtitle: Text(
                  settings.hasLiveGps
                      ? 'Aktif GPS: ${settings.gpsLat!.toStringAsFixed(4)}°K, ${settings.gpsLon!.toStringAsFixed(4)}°D'
                      : 'Haritayı ve deprem uzaklıklarını gerçek konumunuza göre gösterir',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.useGpsLocation,
                onChanged: (v) {
                  onChanged(settings.copyWith(useGpsLocation: v));
                  if (v) onRefreshGpsLocation();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  monitorStatus.hasLocationPermission
                      ? Icons.gps_fixed_rounded
                      : Icons.gps_off_rounded,
                  color: monitorStatus.hasLocationPermission
                      ? RadarColors.infoCyan
                      : RadarColors.warningAmber,
                ),
                title: const Text('Konum (GPS) Durumu'),
                subtitle: Text(
                  monitorStatus.hasLocationPermission
                      ? 'GPS izni verildi • En yakın il otomatik seçilir'
                      : 'Konuma göre harita için GPS izni verin',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                trailing: TextButton(
                  onPressed: onRefreshGpsLocation,
                  child: Text(
                    monitorStatus.hasLocationPermission ? 'Güncelle' : 'İzin Ver',
                  ),
                ),
              ),
              const Divider(color: RadarColors.border),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_city, color: RadarColors.liveGreen),
                title: const Text('Referans Şehir'),
                subtitle: Text(
                  '${settings.selectedCity.name} (Plaka ${settings.selectedCity.plateCode})',
                  style: const TextStyle(color: RadarColors.liveGreen),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickCity(context),
              ),
              const Divider(color: RadarColors.border),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktif Fay Hatlarını Göster'),
                subtitle: const Text(
                  'KAF, DAF ve BAF hatlarını radar üzerinde çizer',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.showFaultLines,
                onChanged: (v) => onChanged(settings.copyWith(showFaultLines: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _sectionTitle('ERKEN UYARI, SESLİ ANONS VE ALARM'),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Alarm Şiddet Eşiği',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  Text(
                    'M ≥ ${settings.alarmThreshold.toStringAsFixed(1)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: RadarColors.criticalRed,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              Slider(
                min: 3.5,
                max: 6.0,
                divisions: 25,
                value: settings.alarmThreshold.clamp(3.5, 6.0),
                activeColor: RadarColors.criticalRed,
                label: settings.alarmThreshold.toStringAsFixed(1),
                onChanged: (v) => onChanged(
                  settings.copyWith(alarmThreshold: double.parse(v.toStringAsFixed(1))),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Türkçe Sesli Uyarı Anonsu (TTS)'),
                subtitle: const Text(
                  '"Dikkat! Deprem! Çök, kapan, tutun!" sesli uyarısı verir',
                  style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.voiceAlertEnabled,
                onChanged: (v) => onChanged(settings.copyWith(voiceAlertEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sesli Siren (ALARM Kanalı)'),
                value: settings.soundEnabled,
                onChanged: (v) => onChanged(settings.copyWith(soundEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Titreşim Uyarısı'),
                value: settings.vibrationEnabled,
                onChanged: (v) => onChanged(settings.copyWith(vibrationEnabled: v)),
              ),
              const Divider(color: RadarColors.border),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Yalnızca ${settings.selectedCity.name} İlini Etkileyen Alarmlar'),
                subtitle: Text(
                  settings.onlyNearCityAlarm
                      ? 'Sadece ${settings.selectedCity.name} çevresindeki ${settings.alarmRadiusKm.round()} km ve şehri hissedilir sarsan büyük (M ≥ 5.5) depremlerde bildirim + siren verir'
                      : 'Tüm Türkiye genelindeki eşik üstü depremlerde siren çalar',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.onlyNearCityAlarm,
                onChanged: (v) => onChanged(settings.copyWith(onlyNearCityAlarm: v)),
              ),
              if (settings.onlyNearCityAlarm) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Alarm Yarıçapı', style: TextStyle(fontSize: 13)),
                    Text(
                      '${settings.alarmRadiusKm.round()} km',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: RadarColors.infoCyan,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: 50,
                  max: 600,
                  divisions: 11,
                  value: settings.alarmRadiusKm.clamp(50, 600),
                  activeColor: RadarColors.infoCyan,
                  label: '${settings.alarmRadiusKm.round()} km',
                  onChanged: (v) => onChanged(settings.copyWith(alarmRadiusKm: v)),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: RadarColors.criticalRed,
                        side: const BorderSide(color: RadarColors.criticalRed),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: onTestNativeAlarm,
                      icon: const Icon(Icons.notifications_active, size: 18),
                      label: const Text('Sistem Testi'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RadarColors.infoCyan,
                      side: const BorderSide(color: RadarColors.infoCyan),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                    ),
                    onPressed: onTestVoiceAlert,
                    child: const Text('Ses'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RadarColors.textSecondary,
                      side: const BorderSide(color: RadarColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                    ),
                    onPressed: onTestAlarm,
                    child: const Text('S-Dalga'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.3,
          color: RadarColors.textSecondary,
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: RadarColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

class _CityPickerSheet extends StatefulWidget {
  final String currentCity;
  final String title;

  const _CityPickerSheet({
    required this.currentCity,
    required this.title,
  });

  @override
  State<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends State<_CityPickerSheet> {
  String _query = '';

  String _normTr(String input) {
    return input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final normQ = _normTr(_query);
    final filtered = TurkishCities.all.where((city) {
      if (normQ.isEmpty) return true;
      return _normTr(city.name).contains(normQ) ||
          city.plateCode.toString() == normQ;
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.9,
      minChildSize: 0.45,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: RadarColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  hintText: 'İl adı veya plaka kodu ara...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: RadarColors.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: RadarColors.border),
                  ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final city = filtered[index];
                    final selected = city.name == widget.currentCity;
                    return ListTile(
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: selected
                            ? RadarColors.liveGreen.withValues(alpha: 0.2)
                            : RadarColors.surfaceElevated,
                        child: Text(
                          city.plateCode.toString().padLeft(2, '0'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? RadarColors.liveGreen
                                : RadarColors.textSecondary,
                          ),
                        ),
                      ),
                      title: Text(city.name),
                      trailing: selected
                          ? const Icon(Icons.check_circle, color: RadarColors.liveGreen)
                          : null,
                      onTap: () => Navigator.of(context).pop(city),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
