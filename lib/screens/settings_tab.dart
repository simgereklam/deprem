// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../services/native_monitor_service.dart';
import '../theme/radar_theme.dart';

/// Veri kaynağı, 7/24 arka plan servisi, konum şehri ve alarm eşiği ayarları sekmesi.
class SettingsTab extends StatelessWidget {
  final AppSettings settings;
  final NativeMonitorStatus monitorStatus;
  final ValueChanged<AppSettings> onChanged;
  final VoidCallback onTestAlarm;
  final VoidCallback onTestNativeAlarm;
  final VoidCallback onRequestNotificationPermission;
  final VoidCallback onRequestBatteryExemption;
  final VoidCallback onRefreshGpsLocation;

  const SettingsTab({
    super.key,
    required this.settings,
    required this.monitorStatus,
    required this.onChanged,
    required this.onTestAlarm,
    required this.onTestNativeAlarm,
    required this.onRequestNotificationPermission,
    required this.onRequestBatteryExemption,
    required this.onRefreshGpsLocation,
  });

  Future<void> _pickCity(BuildContext context) async {
    final chosen = await showModalBottomSheet<TurkishCity>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RadarColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CityPickerSheet(currentCity: settings.selectedCityName),
    );
    if (chosen != null) {
      onChanged(settings.copyWith(selectedCityName: chosen.name));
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
                title: const Text('Gece Sarsıntı Nöbeti (İvmeölçer)'),
                subtitle: Text(
                  'Telefon sabitken ${settings.nightGuardThresholdG.toStringAsFixed(2)}g üstü sürekli sarsıntıda anında siren çalar',
                  style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                ),
                value: settings.nightGuardEnabled,
                onChanged: (v) => onChanged(settings.copyWith(nightGuardEnabled: v)),
              ),
              if (settings.nightGuardEnabled) ...[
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
                  min: 0.15,
                  max: 0.60,
                  divisions: 9,
                  value: settings.nightGuardThresholdG.clamp(0.15, 0.60),
                  activeColor: RadarColors.warningAmber,
                  onChanged: (v) => onChanged(
                    settings.copyWith(nightGuardThresholdG: double.parse(v.toStringAsFixed(2))),
                  ),
                ),
              ],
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

        _sectionTitle('VERİ KAYNAĞI VE TAKİP'),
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
                'Seçili kaynak erişilemezse sistem otomatik olarak diğer kaynağa geçer.',
                style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
              ),
              const SizedBox(height: 12),
              SegmentedButton<EarthquakeProvider>(
                segments: const [
                  ButtonSegment(
                    value: EarthquakeProvider.kandilli,
                    label: Text('Kandilli Rasathanesi'),
                    icon: Icon(Icons.radar, size: 16),
                  ),
                  ButtonSegment(
                    value: EarthquakeProvider.afad,
                    label: Text('AFAD'),
                    icon: Icon(Icons.public, size: 16),
                  ),
                ],
                selected: {settings.provider},
                onSelectionChanged: (values) {
                  onChanged(settings.copyWith(provider: values.first));
                },
              ),
              const SizedBox(height: 16),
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

        _sectionTitle('ERKEN UYARI VE ALARM'),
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
                title: Text('Yalnızca ${settings.selectedCity.name} Çevresinde Alarm'),
                subtitle: Text(
                  settings.onlyNearCityAlarm
                      ? 'Sadece ${settings.alarmRadiusKm.round()} km içindeki depremlerde siren çalar'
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
                      icon: const Icon(Icons.notifications_active),
                      label: const Text('Sistem Alarmı Testi'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RadarColors.textSecondary,
                      side: const BorderSide(color: RadarColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    ),
                    onPressed: onTestAlarm,
                    child: const Text('Ekran'),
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

  const _CityPickerSheet({required this.currentCity});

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
              const Text(
                'Referans Şehir Seçin (81 İl)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
