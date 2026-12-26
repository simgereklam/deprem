// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../services/family_mesh_service.dart';
import '../services/native_monitor_service.dart';
import '../services/shelter_service.dart';
import '../services/weather_service.dart';
import '../theme/radar_theme.dart';
import '../widgets/ble_enkaz_radar_card.dart';
import '../widgets/building_risk_card.dart';
import '../widgets/family_meeting_card.dart';
import '../widgets/family_mesh_card.dart';
import '../widgets/fault_risk_card.dart';
import '../widgets/felt_journal_card.dart';
import '../widgets/first_aid_voice_card.dart';
import '../widgets/medical_and_kit_card.dart';
import '../widgets/outdoor_weather_card.dart';
import '../widgets/seismic_7day_chart_card.dart';
import '../widgets/seismic_analytics_card.dart';
import '../widgets/seismic_blackbox_card.dart';
import '../widgets/seismograph_card.dart';
import '../widgets/shelter_compass_card.dart';

/// Deprem düdüğü, SOS Mors Flaş, Kaçış Feneri, Canlı Aile Ağı, Türkiye Bölge Kameraları, Sesli İlk Yardım, Hava Uydusu ve Kara Kutu sekmesi.
class EmergencyToolsTab extends StatefulWidget {
  final bool isWhistlePlaying;
  final bool isSosFlashActive;
  final bool isSteadyFlashlightActive;
  final bool isBleBroadcasting;
  final bool isBleScanning;
  final bool geigerBeepEnabled;
  final String bleStatusCode;
  final List<BleSosBeacon> bleBeacons;
  final VoidCallback onToggleWhistle;
  final VoidCallback onToggleSosFlash;
  final VoidCallback onToggleSteadyFlashlight;
  final VoidCallback onToggleBleBroadcast;
  final VoidCallback onToggleBleScan;
  final VoidCallback onToggleGeigerBeep;
  final ValueChanged<String> onSelectBleStatusCode;
  final VoidCallback onTestAlarm;
  final VoidCallback onTestNativeAlarm;
  final VoidCallback onStopNativeAlarm;
  final NativeMonitorStatus monitorStatus;
  final bool backgroundEnabled;
  final bool nightGuardEnabled;
  final double nightGuardThresholdG;
  final bool disasterBatteryMode;
  final ValueChanged<bool> onToggleDisasterBatteryMode;
  final List<double> seismographSamples;
  final double currentG;
  final double staLtaRatio;
  final bool isStationary;
  final double compassHeading;
  final List<BlackboxEvent> blackboxEvents;
  final VoidCallback onRefreshBlackbox;
  final VoidCallback onClearBlackbox;
  final VoidCallback onShareSeismicReport;
  final VoidCallback onOpenSafetyCheckin;
  final VoidCallback onOpenRubbleSos;
  final VoidCallback onOpenPostQuakeCoach;
  final VoidCallback onOpenDrill;
  final ValueChanged<String> onSpeakText;
  final VoidCallback onStopSpeak;
  final BuildingSoilProfile buildingProfile;
  final ValueChanged<BuildingSoilProfile> onSaveBuildingProfile;
  final double effectiveLat;
  final double effectiveLon;
  final String effectiveLocationLabel;
  final List<Earthquake> earthquakes;
  final List<TurkishCity> familyCities;
  final List<EmergencyContact> emergencyContacts;
  final EmergencyMedicalProfile medicalProfile;
  final List<String> checkedKitItems;
  final Map<String, String> kitExpiryDates;
  final List<FamilyMeetingPoint> meetingPoints;
  final List<FeltQuakeEntry> feltJournal;
  final OutdoorWeather? outdoorWeather;
  final double? hardwareBarometerHpa;
  final WeatherSatelliteOverlay weatherOverlay;
  final ValueChanged<WeatherSatelliteOverlay> onWeatherOverlayChanged;
  final String familyRoomCode;
  final bool autoBackgroundSmsEnabled;
  final bool autoConnectRegionCamera;
  final List<FamilyMeshAlert> familyAlerts;
  final bool isLoadingFamily;
  final ValueChanged<String> onSaveFamilyRoomCode;
  final ValueChanged<bool> onToggleAutoSms;
  final ValueChanged<bool> onToggleAutoCamera;
  final VoidCallback onRefreshFamily;
  final VoidCallback onBroadcastFamilySafe;
  final VoidCallback onBroadcastFamilySos;
  final ValueChanged<TurkishCity> onOpenCityCamera;
  final bool isLoadingWeather;
  final VoidCallback onRefreshWeather;
  final List<ShelterPoint> nearbyShelters;
  final bool isLoadingShelters;
  final ValueChanged<bool> onToggleNightGuard;
  final ValueChanged<EmergencyMedicalProfile> onSaveMedicalProfile;
  final ValueChanged<List<String>> onUpdateKitItems;
  final ValueChanged<Map<String, String>> onUpdateKitExpiry;
  final ValueChanged<List<FamilyMeetingPoint>> onUpdateMeetingPoints;
  final ValueChanged<FamilyMeetingPoint> onRouteToMeetingPoint;
  final VoidCallback onShareFamilyPlan;
  final ValueChanged<int> onDeleteFeltEntry;
  final ValueChanged<String> onCallPhone;
  final VoidCallback onRequestNotificationPermission;
  final VoidCallback onRequestBatteryExemption;
  final VoidCallback onRequestLocationPermission;
  final VoidCallback onSendSafeSms;
  final VoidCallback onSendHelpSms;
  final VoidCallback onSendWhatsAppSafe;
  final VoidCallback onRefreshShelters;
  final ValueChanged<ShelterPoint> onRouteToShelter;
  final VoidCallback onOpenContactsSetup;

  const EmergencyToolsTab({
    super.key,
    required this.isWhistlePlaying,
    required this.isSosFlashActive,
    required this.isSteadyFlashlightActive,
    required this.isBleBroadcasting,
    required this.isBleScanning,
    required this.geigerBeepEnabled,
    required this.bleStatusCode,
    required this.bleBeacons,
    required this.onToggleWhistle,
    required this.onToggleSosFlash,
    required this.onToggleSteadyFlashlight,
    required this.onToggleBleBroadcast,
    required this.onToggleBleScan,
    required this.onToggleGeigerBeep,
    required this.onSelectBleStatusCode,
    required this.onTestAlarm,
    required this.onTestNativeAlarm,
    required this.onStopNativeAlarm,
    required this.monitorStatus,
    required this.backgroundEnabled,
    required this.nightGuardEnabled,
    required this.nightGuardThresholdG,
    required this.disasterBatteryMode,
    required this.onToggleDisasterBatteryMode,
    required this.seismographSamples,
    required this.currentG,
    required this.staLtaRatio,
    required this.isStationary,
    required this.compassHeading,
    required this.blackboxEvents,
    required this.onRefreshBlackbox,
    required this.onClearBlackbox,
    required this.onShareSeismicReport,
    required this.onOpenSafetyCheckin,
    required this.onOpenRubbleSos,
    required this.onOpenPostQuakeCoach,
    required this.onOpenDrill,
    required this.onSpeakText,
    required this.onStopSpeak,
    required this.buildingProfile,
    required this.onSaveBuildingProfile,
    required this.effectiveLat,
    required this.effectiveLon,
    required this.effectiveLocationLabel,
    required this.earthquakes,
    required this.familyCities,
    required this.emergencyContacts,
    required this.medicalProfile,
    required this.checkedKitItems,
    required this.kitExpiryDates,
    required this.meetingPoints,
    required this.feltJournal,
    required this.outdoorWeather,
    this.hardwareBarometerHpa,
    required this.weatherOverlay,
    required this.onWeatherOverlayChanged,
    required this.familyRoomCode,
    required this.autoBackgroundSmsEnabled,
    required this.autoConnectRegionCamera,
    required this.familyAlerts,
    required this.isLoadingFamily,
    required this.onSaveFamilyRoomCode,
    required this.onToggleAutoSms,
    required this.onToggleAutoCamera,
    required this.onRefreshFamily,
    required this.onBroadcastFamilySafe,
    required this.onBroadcastFamilySos,
    required this.onOpenCityCamera,
    required this.isLoadingWeather,
    required this.onRefreshWeather,
    required this.nearbyShelters,
    required this.isLoadingShelters,
    required this.onToggleNightGuard,
    required this.onSaveMedicalProfile,
    required this.onUpdateKitItems,
    required this.onUpdateKitExpiry,
    required this.onUpdateMeetingPoints,
    required this.onRouteToMeetingPoint,
    required this.onShareFamilyPlan,
    required this.onDeleteFeltEntry,
    required this.onCallPhone,
    required this.onRequestNotificationPermission,
    required this.onRequestBatteryExemption,
    required this.onRequestLocationPermission,
    required this.onSendSafeSms,
    required this.onSendHelpSms,
    required this.onSendWhatsAppSafe,
    required this.onRefreshShelters,
    required this.onRouteToShelter,
    required this.onOpenContactsSetup,
  });

  @override
  State<EmergencyToolsTab> createState() => _EmergencyToolsTabState();
}

class _EmergencyToolsTabState extends State<EmergencyToolsTab> {
  bool _blackoutMode = false;

  void _enterBlackoutSosMode() {
    if (!widget.isSosFlashActive) widget.onToggleSosFlash();
    if (!widget.isWhistlePlaying) widget.onToggleWhistle();
    setState(() => _blackoutMode = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_blackoutMode) {
      return GestureDetector(
        onDoubleTap: () => setState(() => _blackoutMode = false),
        child: Container(
          color: Colors.black,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.flashlight_on_rounded, color: Color(0xFF441118), size: 54),
              const SizedBox(height: 14),
              const Text(
                'ENKAZ / PİL KORUMA SOS MODU AKTİF',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF88333F),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'SOS Flaş: ${widget.isSosFlashActive ? "Açık" : "Kapalı"} • Düdük: ${widget.isWhistlePlaying ? "Açık" : "Kapalı"}',
                style: const TextStyle(color: Color(0xFF555555), fontSize: 12),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF888888),
                  side: const BorderSide(color: Color(0xFF333333)),
                ),
                onPressed: () => setState(() => _blackoutMode = false),
                child: const Text('Ekrana Dön (Çift Dokun)'),
              ),
            ],
          ),
        ),
      );
    }

    final active724 = widget.backgroundEnabled && widget.monitorStatus.serviceRunning;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 26),
      children: [
        // 1. TEK TUŞLA "GÜVENDEYİM / ACİL YARDIM" AİLE MESAJI KARTI
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: RadarColors.liveGreen.withValues(alpha: 0.55)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.family_restroom_rounded, color: RadarColors.liveGreen, size: 24),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tek Tuşla Aileye Konum & Durum Gönder',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            widget.emergencyContacts.isEmpty
                                ? 'GPS koordinatı + Google Haritalar linki + pil yüzdesiyle gönderir'
                                : 'Kayıtlı ${widget.emergencyContacts.length} yakın: ${widget.emergencyContacts.map((e) => e.name).join(", ")}',
                            style: const TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Acil Kişileri Düzenle',
                      onPressed: widget.onOpenContactsSetup,
                      icon: const Icon(Icons.person_add_alt_1_rounded, color: RadarColors.infoCyan, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RadarColors.liveGreen,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                        onPressed: widget.onSendSafeSms,
                        icon: const Icon(Icons.check_circle_rounded, size: 18),
                        label: const Text(
                          'GÜVENDEYİM (SMS)',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RadarColors.criticalRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                        onPressed: widget.onSendHelpSms,
                        icon: const Icon(Icons.sos_rounded, size: 18),
                        label: const Text(
                          'YARDIM LAZIM!',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RadarColors.liveGreen,
                      side: BorderSide(color: RadarColors.liveGreen.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: widget.onSendWhatsAppSafe,
                    icon: const Icon(Icons.chat_rounded, size: 17),
                    label: const Text(
                      'WhatsApp ile Konum & Pil Bilgisi Paylaş',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF9F1239),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                        side: const BorderSide(color: RadarColors.criticalRed, width: 1.4),
                      ),
                    ),
                    onPressed: widget.onOpenRubbleSos,
                    icon: const Icon(Icons.emergency_share_rounded, size: 20),
                    label: const Text(
                      '🆘 GÖÇÜK ALTINDAYIM — OTONOM KURTARMA KOKPİTİ',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 1B. 30 SN OTOMATİK ENKAZ KONTROLÜ, SESLİ GÜVENLİK KOÇU & 60 SN AİLE TATBİKATI
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RadarColors.warningAmber.withValues(alpha: 0.18),
                  foregroundColor: RadarColors.warningAmber,
                  side: const BorderSide(color: RadarColors.warningAmber),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: widget.onOpenSafetyCheckin,
                icon: const Icon(Icons.timer_rounded, size: 17),
                label: const Text(
                  '30 sn İyi misin?',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RadarColors.infoCyan.withValues(alpha: 0.16),
                  foregroundColor: RadarColors.infoCyan,
                  side: const BorderSide(color: RadarColors.infoCyan),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: widget.onOpenPostQuakeCoach,
                icon: const Icon(Icons.record_voice_over_rounded, size: 17),
                label: const Text(
                  'Sesli Güvenlik Koçu',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: RadarColors.liveGreen,
              side: BorderSide(color: RadarColors.liveGreen.withValues(alpha: 0.65)),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: widget.onOpenDrill,
            icon: const Icon(Icons.play_lesson_rounded, size: 18),
            label: const Text(
              '60 sn Gerçekçi Aile Deprem Tatbikatı (Sesli Prova)',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. ENKAZ / KARANLIK SOS MODU (SOS MORS FLAŞ + SABİT KAÇIŞ FENERİ + 3150 Hz DÜDÜK + 5× SES TUŞU PANİK)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (widget.isWhistlePlaying || widget.isSosFlashActive || widget.isSteadyFlashlightActive)
                ? RadarColors.criticalRed.withValues(alpha: 0.14)
                : RadarColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: (widget.isWhistlePlaying || widget.isSosFlashActive || widget.isSteadyFlashlightActive)
                  ? RadarColors.criticalRed
                  : RadarColors.border,
              width: (widget.isWhistlePlaying || widget.isSosFlashActive) ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.campaign_rounded,
                    color: (widget.isWhistlePlaying || widget.isSosFlashActive)
                        ? RadarColors.criticalRed
                        : RadarColors.warningAmber,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Enkaz Kurtarma: SOS Flaş, Kaçış Feneri & Düdük',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'İpucu: Karanlıkta Ses Tuşuna peş peşe 5× basarak eller serbest SOS başlatın',
                          style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.isSosFlashActive
                            ? RadarColors.criticalRed
                            : RadarColors.infoCyan,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: widget.onToggleSosFlash,
                      icon: Icon(
                        widget.isSosFlashActive
                            ? Icons.flashlight_off_rounded
                            : Icons.flashlight_on_rounded,
                        size: 17,
                      ),
                      label: Text(
                        widget.isSosFlashActive ? 'FLAŞ DUR' : 'SOS FLAŞ',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.isSteadyFlashlightActive
                            ? RadarColors.liveGreen
                            : RadarColors.surfaceElevated,
                        foregroundColor:
                            widget.isSteadyFlashlightActive ? Colors.black : RadarColors.liveGreen,
                        side: const BorderSide(color: RadarColors.liveGreen),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: widget.onToggleSteadyFlashlight,
                      icon: const Icon(Icons.highlight_rounded, size: 17),
                      label: Text(
                        widget.isSteadyFlashlightActive ? 'FENER AÇIK' : 'KAÇIŞ FENERİ',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.isWhistlePlaying
                            ? RadarColors.criticalRed
                            : RadarColors.warningAmber,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: widget.onToggleWhistle,
                      icon: Icon(
                        widget.isWhistlePlaying ? Icons.stop_rounded : Icons.volume_up_rounded,
                        size: 17,
                      ),
                      label: Text(
                        widget.isWhistlePlaying ? 'DÜDÜK DUR' : 'DÜDÜK ÇAL',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RadarColors.warningAmber,
                    side: BorderSide(color: RadarColors.warningAmber.withValues(alpha: 0.6)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _enterBlackoutSosMode,
                  icon: const Icon(Icons.dark_mode_rounded, size: 17),
                  label: const Text(
                    'Enkaz Pil Koruma Modu (Ekranı Karart + SOS + Düdük)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2A. CANLI AİLE & TANIDIK AĞI + OTOMATİK ARKA PLAN SMS + TÜRKİYE 81 İL CANLI KAMERALAR (v10.0)
        FamilyMeshAndCameraCard(
          familyRoomCode: widget.familyRoomCode,
          autoBackgroundSmsEnabled: widget.autoBackgroundSmsEnabled,
          hasSmsPermission: widget.monitorStatus.hasSmsPermission,
          autoConnectRegionCamera: widget.autoConnectRegionCamera,
          familyAlerts: widget.familyAlerts,
          isLoadingFamily: widget.isLoadingFamily,
          onSaveRoomCode: widget.onSaveFamilyRoomCode,
          onToggleAutoSms: widget.onToggleAutoSms,
          onToggleAutoCamera: widget.onToggleAutoCamera,
          onRefreshFamily: widget.onRefreshFamily,
          onBroadcastSafe: widget.onBroadcastFamilySafe,
          onBroadcastSos: widget.onBroadcastFamilySos,
          onOpenCityCamera: widget.onOpenCityCamera,
        ),
        const SizedBox(height: 14),

        // 2A2. İNTERNETSİZ SESLİ İLK YARDIM & ENKAZ HAYATTA KALMA KOÇU (v10.0)
        FirstAidVoiceCard(
          onSpeak: widget.onSpeakText,
          onStopSpeak: widget.onStopSpeak,
        ),
        const SizedBox(height: 14),

        // 2B. İNTERNETSİZ BLUETOOTH BLE ENKAZ & MİNİ MESH RADARI (+ GEİGER YAKINLIK BİPİ)
        BleEnkazRadarCard(
          isBroadcasting: widget.isBleBroadcasting,
          isScanning: widget.isBleScanning,
          bluetoothEnabled: widget.monitorStatus.bluetoothEnabled,
          geigerEnabled: widget.geigerBeepEnabled,
          selectedStatusCode: widget.bleStatusCode,
          beacons: widget.bleBeacons,
          onToggleBroadcast: widget.onToggleBleBroadcast,
          onToggleScan: widget.onToggleBleScan,
          onToggleGeiger: widget.onToggleGeigerBeep,
          onSelectStatusCode: widget.onSelectBleStatusCode,
        ),
        const SizedBox(height: 14),

        // 2C. İNTERNETSİZ MANYETİK TOPLANMA / AİLE BULUŞMA PUSULASI + SESLİ YÖNLENDİRME
        if (widget.meetingPoints.isNotEmpty || widget.nearbyShelters.isNotEmpty) ...[
          ShelterCompassCard(
            userLat: widget.effectiveLat,
            userLon: widget.effectiveLon,
            headingDegrees: widget.compassHeading,
            nearestShelter: widget.nearbyShelters.isNotEmpty
                ? widget.nearbyShelters.first
                : ShelterPoint(
                    name: '🏕️ ${widget.meetingPoints.first.name}',
                    type: 'park',
                    latitude: widget.meetingPoints.first.latitude,
                    longitude: widget.meetingPoints.first.longitude,
                    distanceMeters: 0,
                    address: widget.meetingPoints.first.note.isNotEmpty
                        ? widget.meetingPoints.first.note
                        : 'Aile Buluşma Noktası',
                  ),
            onSpeakGuidance: widget.onSpeakText,
            onOpenRoute: widget.onRouteToShelter,
          ),
          const SizedBox(height: 14),
        ],

        // 3. EN YAKIN TOPLANMA ALANLARI & HASTANELER (ÇEVRİMDIŞI ÖNBELLEKLİ)
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: RadarColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.local_hospital_rounded, color: RadarColors.liveGreen, size: 22),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Yakındaki Toplanma Alanları & Hastaneler',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'Çevrimdışı önbellekli • Tek dokunuşla yürüyüş rotası',
                            style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Toplanma Alanlarını Yenile',
                      onPressed: widget.isLoadingShelters ? null : widget.onRefreshShelters,
                      icon: widget.isLoadingShelters
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, color: RadarColors.infoCyan),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (widget.nearbyShelters.isEmpty)
                  Text(
                    widget.isLoadingShelters
                        ? 'Konumunuz çevresindeki park ve hastaneler aranıyor...'
                        : 'Henüz toplanma alanı yüklenmedi. Yenile butonuna dokunun.',
                    style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                  )
                else
                  ...widget.nearbyShelters.take(5).map((s) {
                    final distLabel = s.distanceMeters >= 1000
                        ? '${(s.distanceMeters / 1000).toStringAsFixed(1)} km'
                        : '${s.distanceMeters.round()} m';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: (s.isHospital ? RadarColors.criticalRed : RadarColors.liveGreen)
                            .withValues(alpha: 0.18),
                        child: Icon(
                          s.isHospital ? Icons.local_hospital : Icons.park_rounded,
                          size: 16,
                          color: s.isHospital ? RadarColors.criticalRed : RadarColors.liveGreen,
                        ),
                      ),
                      title: Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '$distLabel • ${s.address}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                      trailing: TextButton(
                        onPressed: () => widget.onRouteToShelter(s),
                        child: const Text('Rota', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3A. CANLI METEOROLOJİ UYDUSU (EUMETSAT METEOSAT + RAINVIEWER + BAROMETRE + NOAA Kp)
        OutdoorWeatherCard(
          weather: widget.outdoorWeather,
          hardwareBarometerHpa: widget.hardwareBarometerHpa,
          selectedOverlay: widget.weatherOverlay,
          onOverlayChanged: widget.onWeatherOverlayChanged,
          locationLabel: widget.effectiveLocationLabel,
          isLoading: widget.isLoadingWeather,
          onRefresh: widget.onRefreshWeather,
        ),
        const SizedBox(height: 14),

        // 3A2. AİLE BULUŞMA NOKTASI PLANI (KALICI 3D PİN + WHATSAPP PLANI)
        FamilyMeetingCard(
          meetingPoints: widget.meetingPoints,
          currentLat: widget.effectiveLat,
          currentLon: widget.effectiveLon,
          currentLocationLabel: widget.effectiveLocationLabel,
          nearestShelter: widget.nearbyShelters.isNotEmpty ? widget.nearbyShelters.first : null,
          onUpdatePoints: widget.onUpdateMeetingPoints,
          onRouteToPoint: widget.onRouteToMeetingPoint,
          onShareFamilyPlan: widget.onShareFamilyPlan,
        ),
        const SizedBox(height: 14),

        // 3A3. 72 SAATLİK AFET PİL TASARRUFU HIZLI ANAHTARI
        Material(
          color: widget.disasterBatteryMode
              ? RadarColors.liveGreen.withValues(alpha: 0.14)
              : RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: widget.disasterBatteryMode ? RadarColors.liveGreen : RadarColors.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            secondary: Icon(
              Icons.battery_saver_rounded,
              color: widget.disasterBatteryMode ? RadarColors.liveGreen : RadarColors.warningAmber,
            ),
            title: const Text(
              '72 Saatlik Afet Pil Tasarrufu Modu',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
            subtitle: const Text(
              'Elektrik kesintisinde pili korur (60 sn tarama • GPS, siren ve BLE SOS korunur)',
              style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
            ),
            value: widget.disasterBatteryMode,
            onChanged: widget.onToggleDisasterBatteryMode,
          ),
        ),
        const SizedBox(height: 14),

        // 3B. KONUM FAY RİSK KARNESİ (100% ÇEVRİMDIŞI FAY MESAFE ANALİZİ)
        FaultRiskCard(
          latitude: widget.effectiveLat,
          longitude: widget.effectiveLon,
          locationLabel: widget.effectiveLocationLabel,
          nearestShelter: widget.nearbyShelters.isNotEmpty ? widget.nearbyShelters.first : null,
        ),
        const SizedBox(height: 14),

        // 3B2. KİŞİSEL BİNA & ZEMİN RİSK PROFİLİ (ZEMİN BÜYÜTMELİ ŞİDDET)
        BuildingRiskCard(
          profile: widget.buildingProfile,
          onChanged: widget.onSaveBuildingProfile,
        ),
        const SizedBox(height: 14),

        // 3C. ACİL TIBBİ KİMLİK & SKT TAKİPLİ DEPREM ÇANTASI
        MedicalAndKitCard(
          profile: widget.medicalProfile,
          checkedKitItems: widget.checkedKitItems,
          kitExpiryDates: widget.kitExpiryDates,
          onSaveProfile: widget.onSaveMedicalProfile,
          onUpdateKit: widget.onUpdateKitItems,
          onUpdateKitExpiry: widget.onUpdateKitExpiry,
        ),
        const SizedBox(height: 14),

        // 4. 24 SAATLİK SİSMİK ANALİZ, ÖNCÜ ANOMALİ & OMORİ-UTSU ARTÇI RADARI
        SeismicAnalyticsCard(
          earthquakes: widget.earthquakes,
          familyCities: widget.familyCities,
        ),
        const SizedBox(height: 14),

        // 4B. 7 GÜNLÜK SİSMİK ENERJİ BOŞALIMI & EN AKTİF 5 BÖLGE GRAFİĞİ
        Seismic7DayChartCard(earthquakes: widget.earthquakes),
        const SizedBox(height: 14),

        // 4C. "BEN DE HİSSETTİM" KİŞİSEL ÇEVRİMDIŞI DEPREM GÜNLÜĞÜ
        FeltJournalCard(
          entries: widget.feltJournal,
          onDeleteAt: widget.onDeleteFeltEntry,
        ),
        const SizedBox(height: 14),

        // 5. 7/24 ARKA PLAN KORUMA & İZİN KARTI
        Material(
          color: RadarColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: active724
                  ? RadarColors.liveGreen.withValues(alpha: 0.6)
                  : RadarColors.warningAmber.withValues(alpha: 0.6),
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
                      active724 ? Icons.verified_user_rounded : Icons.gpp_maybe_rounded,
                      color: active724 ? RadarColors.liveGreen : RadarColors.warningAmber,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            active724
                                ? '7/24 Arka Plan Koruması Aktif'
                                : '7/24 Arka Plan Koruması Hazırlanıyor',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: RadarColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'AFAD Resmi + Kandilli + USGS + 7/24 EMSC WebSocket + STA/LTA P-Dalgası nöbeti aktif.',
                            style: TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!widget.monitorStatus.hasNotificationPermission)
                      ActionChip(
                        avatar: const Icon(Icons.notifications_active, size: 16, color: RadarColors.warningAmber),
                        label: const Text('Bildirim İzni Ver'),
                        onPressed: widget.onRequestNotificationPermission,
                      ),
                    if (!widget.monitorStatus.hasLocationPermission)
                      ActionChip(
                        avatar: const Icon(Icons.gps_fixed_rounded, size: 16, color: RadarColors.infoCyan),
                        label: const Text('Konum (GPS) İzni Ver'),
                        onPressed: widget.onRequestLocationPermission,
                      ),
                    if (!widget.monitorStatus.batteryOptimizationIgnored)
                      ActionChip(
                        avatar: const Icon(Icons.battery_charging_full, size: 16, color: RadarColors.infoCyan),
                        label: const Text('Pil Kısıtlamasını Kaldır'),
                        onPressed: widget.onRequestBatteryExemption,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RadarColors.criticalRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                        onPressed: widget.onTestNativeAlarm,
                        icon: const Icon(Icons.notification_important_rounded, size: 19),
                        label: const Text(
                          'SİSTEM ALARMI TESTİ',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: RadarColors.criticalRed,
                        side: const BorderSide(color: RadarColors.criticalRed),
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: widget.onTestAlarm,
                      child: const Text('S-Dalga'),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: RadarColors.textPrimary,
                        side: const BorderSide(color: RadarColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: widget.onStopNativeAlarm,
                      child: const Text('Sustur', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 6. CANLI STA/LTA P-DALGASI DONANIM SİSMOGRAFI
        SeismographCard(
          samples: widget.seismographSamples,
          currentG: widget.currentG,
          staLtaRatio: widget.staLtaRatio,
          isStationary: widget.isStationary,
          nightGuardEnabled: widget.nightGuardEnabled,
          thresholdG: widget.nightGuardThresholdG,
          onToggleNightGuard: widget.onToggleNightGuard,
        ),
        const SizedBox(height: 14),

        // 6B. SİSMİK KARA KUTU (PGA İVME KAYDI & RAPOR PAYLAŞIMI)
        SeismicBlackboxCard(
          events: widget.blackboxEvents,
          onRefresh: widget.onRefreshBlackbox,
          onClear: widget.onClearBlackbox,
          onShareReport: widget.onShareSeismicReport,
        ),
        const SizedBox(height: 16),

        const Text(
          'ACİL ÇAĞRI NUMARALARI (TEK DOKUNUŞLA ARA)',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
            color: RadarColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _numberCard('112', 'Acil Çağrı', RadarColors.criticalRed)),
            const SizedBox(width: 10),
            Expanded(child: _numberCard('122', 'AFAD', RadarColors.warningAmber)),
            const SizedBox(width: 10),
            Expanded(child: _numberCard('168', 'Kızılay', RadarColors.infoCyan)),
          ],
        ),
        const SizedBox(height: 16),

        const Text(
          'DEPREM ANINDA YAPILACAKLAR',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
            color: RadarColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        _guideItem(
          '1. ÇÖK',
          'Güvenli ve sağlam bir eşyanın (masa, yatak veya koltuk yanı) yanında diz üstü çökün.',
          Icons.arrow_downward_rounded,
          RadarColors.liveGreen,
        ),
        _guideItem(
          '2. KAPAN',
          'Başınızı ve ensenizi iki elinizle koruyarak düşebilecek nesnelerden kendinizi gizleyin.',
          Icons.shield_outlined,
          RadarColors.infoCyan,
        ),
        _guideItem(
          '3. TUTUN',
          'Sarsıntı tamamen durana kadar sağlam bir noktaya tutunarak bekleyin; balkon, merdiven ve asansörden uzak durun.',
          Icons.pan_tool_alt_outlined,
          RadarColors.warningAmber,
        ),
        _guideItem(
          '4. SARSINTI SONRASI',
          'Doğalgaz, elektrik ve su vanalarını kapatın; acil durum çantanızı alıp toplanma alanına gidin.',
          Icons.exit_to_app_rounded,
          RadarColors.criticalRed,
        ),
      ],
    );
  }

  Widget _numberCard(String number, String title, Color color) {
    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onCallPhone(number),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.call_rounded, size: 16, color: color),
                  const SizedBox(width: 4),
                  Text(
                    number,
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: color),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: RadarColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _guideItem(String title, String body, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RadarColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RadarColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: color),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: RadarColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
