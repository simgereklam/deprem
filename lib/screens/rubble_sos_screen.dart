import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../services/alarm_service.dart';
import '../services/native_monitor_service.dart';
import '../theme/radar_theme.dart';

/// Tek Tuş "GÖÇÜK ALTINDAYIM" Otonom Enkaz Kurtarma Kokpiti (v9.0).
/// - 72 Saat Akıllı Döngülü (Duty-Cycle) Düdük + SOS Mors Flaş + Sesli Anons + BLE Enkaz Yayını.
/// - "Sesimi Duyan Var mı?" Akustik Mikrofon Dinleyicisi (dışarıdan çağrı/vuruş gelince otomatik cevap verir).
/// - Son Kesin GPS + Bina/Kat Kara Kutusu ile tek dokunuş 112 / 122 / 168 / Aile Arama & Acil SMS.
/// - OLED Tam Siyah 72s Pil Koruma Modu.
class RubbleSosScreen extends StatefulWidget {
  final AppSettings settings;
  final AlarmService alarmService;
  final NativeMonitorService nativeMonitor;
  final int batteryLevel;
  final bool autoStartRescue;
  final VoidCallback onSendHelpSms;
  final VoidCallback onSendHelpWhatsApp;
  final VoidCallback? onAutoBroadcastEmergency;
  final ValueChanged<String> onCallPhone;
  final ValueChanged<String> onUpdateFloorNote;

  const RubbleSosScreen({
    super.key,
    required this.settings,
    required this.alarmService,
    required this.nativeMonitor,
    required this.batteryLevel,
    this.autoStartRescue = false,
    required this.onSendHelpSms,
    required this.onSendHelpWhatsApp,
    this.onAutoBroadcastEmergency,
    required this.onCallPhone,
    required this.onUpdateFloorNote,
  });

  @override
  State<RubbleSosScreen> createState() => _RubbleSosScreenState();
}

class _RubbleSosScreenState extends State<RubbleSosScreen> {
  bool _rescueActive = false;
  bool _inSignalBurst = false;
  bool _oledBlackout = false;
  bool _acousticEnabled = false;
  bool _bleActive = false;
  String _bleStatus = 'SOS';
  int _phaseSecondsLeft = 0;
  int _acousticResponses = 0;
  int _cycleCount = 0;
  late String _floorNote;

  Timer? _cycleTimer;
  Timer? _acousticResumeTimer;
  StreamSubscription<double>? _acousticSub;

  bool get _isUltraLowBattery => widget.batteryLevel >= 0 && widget.batteryLevel <= 20;
  int get _burstSeconds => _isUltraLowBattery ? 8 : 10;
  int get _quietSeconds => _isUltraLowBattery ? 110 : 35;

  @override
  void initState() {
    super.initState();
    _floorNote = widget.settings.residenceFloorNote;
    _acousticSub = widget.nativeMonitor.acousticTriggerStream().listen(
      _onAcousticExternalSoundDetected,
      onError: (_) {},
    );
    if (widget.autoStartRescue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startAutonomousRescue();
      });
    }
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    _acousticResumeTimer?.cancel();
    _acousticSub?.cancel();
    _stopAllHardwareSignals();
    super.dispose();
  }

  Future<void> _stopAllHardwareSignals() async {
    await widget.alarmService.stopWhistle();
    await widget.nativeMonitor.setSosFlashlight(false);
    await widget.nativeMonitor.stopSpeaking();
    await widget.nativeMonitor.stopAcousticRescueListener();
    if (_bleActive) {
      await widget.nativeMonitor.stopBleSosBroadcast();
      _bleActive = false;
    }
  }

  Future<void> _startAutonomousRescue() async {
    if (_rescueActive) return;
    setState(() {
      _rescueActive = true;
      _cycleCount = 0;
    });

    // 0. Aile & Tanıdık Ağı + isteğe bağlı el değmeden otomatik arka plan SMS yayını
    widget.onAutoBroadcastEmergency?.call();

    // 1. Kilit ekranı tıbbi kimlik kartını hemen güncelle
    final med = widget.settings.medicalProfile;
    final bodyParts = <String>[
      '🆘 ENKAZ ALTINDA YARDIM BEKLİYOR!',
      if (med.fullName.isNotEmpty) med.fullName,
      if (med.bloodType.isNotEmpty) 'Kan: ${med.bloodType}',
      if (_floorNote.isNotEmpty) 'Kat/Bina: $_floorNote',
      'Son Konum: ${widget.settings.effectiveLatitude.toStringAsFixed(5)}, ${widget.settings.effectiveLongitude.toStringAsFixed(5)}',
    ];
    await widget.nativeMonitor.updateLockscreenMedicalCard(
      title: '🆘 ACİL ENKAZ SOS — ANADOLU RADAR',
      body: bodyParts.join(' • '),
    );

    // 2. İnternetsiz BLE Enkaz Sinyalini sürekli yayına al
    final bleOk = await widget.nativeMonitor.startBleSosBroadcast(
      bloodType: med.bloodType.isNotEmpty ? med.bloodType : '-',
      label: med.fullName.isNotEmpty ? med.fullName : 'ENKAZ',
      statusCode: _bleStatus,
    );
    if (mounted) setState(() => _bleActive = bleOk);

    // 3. İlk sinyal döngüsünü başlat
    await _enterSignalBurstPhase(voiceText: 'Buradayım! Yardım edin! Enkaz altındayım!');
    _startDutyCycleTicker();
  }

  Future<void> _stopAutonomousRescue() async {
    _cycleTimer?.cancel();
    _acousticResumeTimer?.cancel();
    await _stopAllHardwareSignals();
    if (!mounted) return;
    setState(() {
      _rescueActive = false;
      _inSignalBurst = false;
      _acousticEnabled = false;
      _oledBlackout = false;
      _phaseSecondsLeft = 0;
    });
  }

  Future<void> _enterSignalBurstPhase({String? voiceText}) async {
    // Kendi düdüğümüzü mikrofonun algılamaması için dinleyiciyi geçici sustur
    if (_acousticEnabled) {
      await widget.nativeMonitor.stopAcousticRescueListener();
    }
    if (mounted) {
      setState(() {
        _inSignalBurst = true;
        _phaseSecondsLeft = _burstSeconds;
        _cycleCount++;
      });
    }
    await widget.nativeMonitor.setSosFlashlight(true);
    await widget.alarmService.startWhistle();
    if (voiceText != null && voiceText.isNotEmpty) {
      await widget.nativeMonitor.speakTurkish(voiceText);
    }
  }

  Future<void> _enterQuietListenPhase() async {
    await widget.alarmService.stopWhistle();
    await widget.nativeMonitor.setSosFlashlight(false);
    if (mounted) {
      setState(() {
        _inSignalBurst = false;
        _phaseSecondsLeft = _quietSeconds;
      });
    }
    if (_acousticEnabled) {
      await widget.nativeMonitor.startAcousticRescueListener();
    }
  }

  void _startDutyCycleTicker() {
    _cycleTimer?.cancel();
    _cycleTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted || !_rescueActive) return;
      if (_phaseSecondsLeft > 1) {
        setState(() => _phaseSecondsLeft--);
        return;
      }
      if (_inSignalBurst) {
        await _enterQuietListenPhase();
      } else {
        await _enterSignalBurstPhase(
          voiceText: _cycleCount % 2 == 0
              ? 'Buradayım! Sesimi duyan var mı? Yardım edin!'
              : null,
        );
      }
    });
  }

  Future<void> _toggleAcousticListener(bool enable) async {
    if (!enable) {
      await widget.nativeMonitor.stopAcousticRescueListener();
      if (mounted) setState(() => _acousticEnabled = false);
      return;
    }

    final ok = await widget.nativeMonitor.startAcousticRescueListener();
    if (!mounted) return;
    if (ok) {
      setState(() => _acousticEnabled = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: RadarColors.liveGreen,
          content: Text(
            '🎙️ "Sesimi Duyan Var mı?" dinleyicisi aktif! Dışarıdan yüksek ses/düdük gelince telefon otomatik cevap verecek.',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.w800),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akustik dinleyici için mikrofon izni verin ve tekrar dokunun.'),
        ),
      );
    }
  }

  Future<void> _onAcousticExternalSoundDetected(double db) async {
    if (!mounted || !_acousticEnabled || _inSignalBurst) return;
    setState(() => _acousticResponses++);
    await widget.nativeMonitor.stopAcousticRescueListener();
    await widget.nativeMonitor.setSosFlashlight(true);
    await widget.alarmService.startWhistle();
    await widget.nativeMonitor.speakTurkish(
      'Buradayım! Yardım edin! Buradayım!',
    );

    _acousticResumeTimer?.cancel();
    _acousticResumeTimer = Timer(const Duration(seconds: 9), () async {
      if (!mounted) return;
      if (!_rescueActive) {
        await widget.alarmService.stopWhistle();
        await widget.nativeMonitor.setSosFlashlight(false);
      }
      if (_acousticEnabled && !_inSignalBurst) {
        await widget.nativeMonitor.startAcousticRescueListener();
      }
    });
  }

  Future<void> _manualHereIAmBurst() async {
    await widget.nativeMonitor.setSosFlashlight(true);
    await widget.alarmService.startWhistle();
    await widget.nativeMonitor.speakTurkish(
      'Buradayım! Yardım edin! Enkaz altındayım! Buradayım!',
    );
    if (!_rescueActive) {
      _acousticResumeTimer?.cancel();
      _acousticResumeTimer = Timer(const Duration(seconds: 8), () async {
        if (!mounted || _rescueActive) return;
        await widget.alarmService.stopWhistle();
        await widget.nativeMonitor.setSosFlashlight(false);
      });
    }
  }

  Future<void> _selectBleStatus(String code) async {
    setState(() => _bleStatus = code);
    if (_bleActive) {
      final med = widget.settings.medicalProfile;
      await widget.nativeMonitor.startBleSosBroadcast(
        bloodType: med.bloodType.isNotEmpty ? med.bloodType : '-',
        label: med.fullName.isNotEmpty ? med.fullName : 'ENKAZ',
        statusCode: code,
      );
    }
  }

  Future<void> _editFloorNoteDialog() async {
    final ctrl = TextEditingController(text: _floorNote);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RadarColors.surface,
        title: const Text('Bina / Kat / Daire Notu'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'örn. 3. Kat, Daire 7, Arka Cephe',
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
    if (saved != null && mounted) {
      setState(() => _floorNote = saved);
      widget.onUpdateFloorNote(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_oledBlackout) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: () => setState(() => _oledBlackout = false),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _inSignalBurst ? Icons.campaign_rounded : Icons.hearing_rounded,
                    color: const Color(0xFF661626),
                    size: 56,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _inSignalBurst
                        ? '72s ENKAZ SİNYALİ YAYINDA ($_phaseSecondsLeft sn)'
                        : '72s PİL KORUMA & DİNLEME ($_phaseSecondsLeft sn)',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF992238),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'BLE: ${_bleActive ? "Açık" : "Kapalı"} • Akustik Dinleyici: ${_acousticEnabled ? "Açık ($_acousticResponses cevap)" : "Kapalı"}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF555555), fontSize: 11.5),
                  ),
                  const SizedBox(height: 28),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF888888),
                      side: const BorderSide(color: Color(0xFF333333)),
                    ),
                    onPressed: () => setState(() => _oledBlackout = false),
                    child: const Text('Kokpite Dön (Çift Dokun)'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final firstContact = widget.settings.emergencyContacts.isNotEmpty
        ? widget.settings.emergencyContacts.first
        : null;
    final med = widget.settings.medicalProfile;
    final lat = widget.settings.effectiveLatitude.toStringAsFixed(5);
    final lon = widget.settings.effectiveLongitude.toStringAsFixed(5);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0509),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A070D),
        title: const Text(
          '🆘 GÖÇÜK ALTI KURTARMA KOKPİTİ',
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, letterSpacing: 0.8),
        ),
        actions: [
          IconButton(
            tooltip: 'OLED Tam Siyah Pil Koruma',
            onPressed: () => setState(() => _oledBlackout = true),
            icon: const Icon(Icons.dark_mode_rounded, color: RadarColors.warningAmber),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          // 1. DEV TEK TUŞ: GÖÇÜK ALTINDAYIM — 72 SAAT OTONOM KURTARMA ZİNCİRİ
          Material(
            color: _rescueActive
                ? RadarColors.criticalRed.withValues(alpha: 0.24)
                : const Color(0xFF240910),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: _rescueActive ? RadarColors.criticalRed : RadarColors.criticalRed.withValues(alpha: 0.7),
                width: _rescueActive ? 2.4 : 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _rescueActive ? _stopAutonomousRescue : _startAutonomousRescue,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Column(
                  children: [
                    Icon(
                      _rescueActive ? Icons.stop_circle_rounded : Icons.sos_rounded,
                      color: RadarColors.criticalRed,
                      size: 54,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _rescueActive
                          ? 'OTONOM KURTARMA AKTİF — DURDUR'
                          : 'GÖÇÜK ALTINDAYIM\nTEK TUŞLA TÜM SİNYALLERİ BAŞLAT',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        height: 1.25,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _rescueActive
                          ? (_inSignalBurst
                              ? '🔴 DÜDÜK + SOS FLAŞ + ANONS AKTİF ($_phaseSecondsLeft sn) • Döngü #$_cycleCount'
                              : '🎧 PİL KORUMA & DİNLEME FAZI ($_phaseSecondsLeft sn) • BLE Sinyali Yayında')
                          : '72 saat akıllı döngü: ${_burstSeconds}sn Düdük+Flaş+Anons / ${_quietSeconds}sn Pil Koruma + Sürekli BLE Enkaz Sinyali',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _rescueActive ? RadarColors.warningAmber : RadarColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. "SESİMİ DUYAN VAR MI?" AKUSTİK ENKAZ DİNLEYİCİSİ
          Material(
            color: _acousticEnabled
                ? RadarColors.liveGreen.withValues(alpha: 0.14)
                : RadarColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: _acousticEnabled ? RadarColors.liveGreen : RadarColors.infoCyan.withValues(alpha: 0.5),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              secondary: Icon(
                Icons.hearing_rounded,
                color: _acousticEnabled ? RadarColors.liveGreen : RadarColors.infoCyan,
                size: 28,
              ),
              title: const Text(
                '"Sesimi Duyan Var mı?" Akustik Dinleyici',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
              ),
              subtitle: Text(
                _acousticEnabled
                    ? '🎙️ Dinliyor! Kurtarma ekibi bağırınca/düdük çalınca telefon otomatik "BURADAYIM!" diye cevap verir (Cevap: $_acousticResponses)'
                    : 'Baygın veya telefona ulaşamıyorsanız dışarıdan gelen yüksek sese telefon kendi kendine düdük + flaş + sesle yanıt verir',
                style: const TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
              ),
              value: _acousticEnabled,
              onChanged: _toggleAcousticListener,
            ),
          ),
          const SizedBox(height: 12),

          // 3. TEK DOKUNUŞLA ÖNEMLİ NUMARALARI ARA (112, 122, 168, AİLE)
          const Text(
            'TEK DOKUNUŞLA ACİL ARAMA (ŞEBEKE VARSA ANINDA BAĞLAN)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: RadarColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _dialBtn('112', 'ACİL ÇAĞRI', RadarColors.criticalRed)),
              const SizedBox(width: 8),
              Expanded(child: _dialBtn('122', 'AFAD', RadarColors.warningAmber)),
              const SizedBox(width: 8),
              Expanded(child: _dialBtn('168', 'KIZILAY', RadarColors.infoCyan)),
            ],
          ),
          if (firstContact != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RadarColors.liveGreen,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                onPressed: () => widget.onCallPhone(firstContact.phone),
                icon: const Icon(Icons.call_rounded, size: 22),
                label: Text(
                  'AİLE YAKININI ARA: ${firstContact.name.toUpperCase()} (${firstContact.phone})',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          // 4. TEK DOKUNUŞLA KONUM + KAT + KAN GRUBU ACİL SMS / WHATSAPP / ANONS
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RadarColors.criticalRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  onPressed: widget.onSendHelpSms,
                  icon: const Icon(Icons.sms_rounded, size: 20),
                  label: const Text(
                    'ACİL KONUM SMS',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF15803D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  onPressed: widget.onSendHelpWhatsApp,
                  icon: const Icon(Icons.chat_rounded, size: 20),
                  label: const Text(
                    'WHATSAPP SOS',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RadarColors.warningAmber,
                    side: const BorderSide(color: RadarColors.warningAmber),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _manualHereIAmBurst,
                  icon: const Icon(Icons.record_voice_over_rounded, size: 19),
                  label: const Text(
                    'BURADAYIM! (ANONS + DÜDÜK)',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: RadarColors.textPrimary,
                  side: const BorderSide(color: RadarColors.border),
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => setState(() => _oledBlackout = true),
                icon: const Icon(Icons.battery_saver_rounded, size: 18),
                label: const Text('Siyah Ekran', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 5. BLE ENKAZ DURUM KODU SEÇİCİ (İNTERNETSİZ YAYIN)
          Material(
            color: RadarColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: const BorderSide(color: RadarColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'İNTERNETSİZ BLUETOOTH ENKAZ DURUM KODU (${_bleActive ? "YAYINDA" : "HAZIR"})',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: RadarColors.infoCyan,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: const [
                      ('SOS', '🆘 Enkaz Altındayım'),
                      ('INJ', '🩸 Yaralıyım'),
                      ('GRP', '👨‍👩‍👧 2+ Kişi Varız'),
                      ('MED', '💧 Su / İlaç Lazım'),
                    ].map((pair) {
                      final selected = _bleStatus == pair.$1;
                      return ChoiceChip(
                        label: Text(
                          pair.$2,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.black : RadarColors.textPrimary,
                          ),
                        ),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: RadarColors.criticalRed,
                        backgroundColor: RadarColors.surfaceElevated,
                        onSelected: (_) => _selectBleStatus(pair.$1),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 6. SON KESİN KONUM & BİNA/KAT KARA KUTUSU (GPS ÇEKMESE BİLE HAZIR!)
          Material(
            color: RadarColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: BorderSide(color: RadarColors.warningAmber.withValues(alpha: 0.5)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_history_rounded,
                          color: RadarColors.warningAmber, size: 20),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'Son Kesin Konum & Bina/Kat Kara Kutusu',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      TextButton(
                        onPressed: _editFloorNoteDialog,
                        child: Text(_floorNote.isEmpty ? 'Kat Ekle' : 'Düzenle'),
                      ),
                    ],
                  ),
                  Text(
                    'GPS: $lat°K, $lon°D (${widget.settings.effectiveLocationLabel} • ${widget.settings.lastGpsTimeLabelTr})',
                    style: const TextStyle(fontSize: 11.5, color: RadarColors.textPrimary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Bina / Kat: ${_floorNote.isNotEmpty ? _floorNote : "Girilmedi (örn. 3. Kat, Daire 7 ekleyin)"}',
                    style: const TextStyle(fontSize: 11.5, color: RadarColors.warningAmber),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Pil: ${widget.batteryLevel >= 0 ? "%${widget.batteryLevel}" : "--"}  •  '
                    'Kan Grubu: ${med.bloodType.isNotEmpty ? med.bloodType : "Girilmedi"}'
                    '${med.allergies.isNotEmpty ? "  •  Alerji: ${med.allergies}" : ""}',
                    style: const TextStyle(fontSize: 11.5, color: RadarColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dialBtn(String number, String label, Color color) {
    return Material(
      color: color.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color, width: 1.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onCallPhone(number),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.call_rounded, size: 17, color: color),
                  const SizedBox(width: 4),
                  Text(
                    number,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
