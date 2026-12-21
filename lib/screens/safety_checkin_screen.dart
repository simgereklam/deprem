import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/radar_theme.dart';

/// Deprem Sonrası 30 Saniyelik "İYİ MİSİN?" Otomatik Enkaz Koruması (Dead-Man's Switch).
/// 30 saniye tepki verilmezse düdük, SOS Mors flaş ve internetsiz BLE SOS yayını otomatik başlar!
class SafetyCheckinScreen extends StatefulWidget {
  final VoidCallback onTriggerAutoRescue;
  final VoidCallback onSendSafeSms;
  final ValueChanged<String> onSpeak;

  const SafetyCheckinScreen({
    super.key,
    required this.onTriggerAutoRescue,
    required this.onSendSafeSms,
    required this.onSpeak,
  });

  @override
  State<SafetyCheckinScreen> createState() => _SafetyCheckinScreenState();
}

class _SafetyCheckinScreenState extends State<SafetyCheckinScreen> {
  static const int _initialSeconds = 30;
  int _remaining = _initialSeconds;
  bool _autoRescueTriggered = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.onSpeak(
      'Güvenlik kontrolü başladı. İyiyseniz ekrandaki İyiyim butonuna dokunun. '
      'Otuz saniye yanıt vermezseniz kurtarma düdüğü, S O S flaşı ve Bluetooth enkaz sinyali otomatik başlatılacak.',
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining <= 1) {
        _timer?.cancel();
        setState(() {
          _remaining = 0;
          _autoRescueTriggered = true;
        });
        widget.onTriggerAutoRescue();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _remaining / _initialSeconds;

    return Scaffold(
      backgroundColor: _autoRescueTriggered ? Colors.black : const Color(0xFF14070D),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _autoRescueTriggered ? Icons.sos_rounded : Icons.health_and_safety_rounded,
                size: 86,
                color: _autoRescueTriggered ? RadarColors.criticalRed : RadarColors.warningAmber,
              ),
              const SizedBox(height: 14),
              Text(
                _autoRescueTriggered
                    ? 'OTOMATİK ENKAZ KURTARMA AKTİF!'
                    : 'İYİ MİSİN?',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _autoRescueTriggered
                    ? '3150 Hz Kurtarma Düdüğü, SOS Mors Flaş ve İnternetsiz Bluetooth Enkaz Sinyali otomatik başlatıldı!'
                    : 'Yanıt vermezseniz $_remaining saniye içinde düdük, SOS flaş ve BLE enkaz sinyali kendiliğinden açılacak.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: RadarColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 24),
              if (!_autoRescueTriggered) ...[
                Text(
                  '$_remaining',
                  style: const TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.w900,
                    color: RadarColors.warningAmber,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation<Color>(RadarColors.warningAmber),
                  ),
                ),
                const SizedBox(height: 28),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RadarColors.liveGreen,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.check_circle_rounded, size: 24),
                  label: Text(
                    _autoRescueTriggered ? 'KONTROLÜ KAPAT' : 'İYİYİM, GÜVENDEYİM',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RadarColors.infoCyan,
                    side: const BorderSide(color: RadarColors.infoCyan),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onSendSafeSms();
                  },
                  icon: const Icon(Icons.sms_rounded, size: 20),
                  label: const Text(
                    'İyiyim + Aileme Konum SMS Gönder',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Deprem Sonrası Adım Adım Sesli ve İnteraktif Güvenlik Koçu.
class PostQuakeCoachSheet extends StatefulWidget {
  final ValueChanged<String> onSpeak;

  const PostQuakeCoachSheet({super.key, required this.onSpeak});

  static Future<void> show(BuildContext context, {required ValueChanged<String> onSpeak}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RadarColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => PostQuakeCoachSheet(onSpeak: onSpeak),
    );
  }

  @override
  State<PostQuakeCoachSheet> createState() => _PostQuakeCoachSheetState();
}

class _PostQuakeCoachSheetState extends State<PostQuakeCoachSheet> {
  static const _steps = [
    ('1. Sakin Ol & Yaralanma Kontrolü', 'Kendinizi ve yanınızdakileri kontrol edin, cam kırıklarına dikkat edin.'),
    ('2. Doğalgaz Vanasını Kapatın', 'Gaz kokusu varsa kibrit veya elektrik düğmesine basmadan vanayı kapatın.'),
    ('3. Elektrik Şalteri & Su Vanası', 'Kısa devre ve yangın riskine karşı ana sigorta şalterini indirin.'),
    ('4. Asansör Kullanmadan Çıkın', 'Sağlam ayakkabınızı giyip merdivenlerden açık alana inin.'),
    ('5. Toplanma Alanına Yürüyün', 'Hasarlı binalardan uzak durun, artçılar için güvenli açık alanda bekleyin.'),
  ];

  final Set<int> _done = <int>{};

  void _speakStep(int idx) {
    final s = _steps[idx];
    widget.onSpeak('${s.$1}. ${s.$2}');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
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
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.record_voice_over_rounded, color: RadarColors.liveGreen, size: 24),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Deprem Sonrası Sesli Güvenlik Koçu',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final nextIdx = List.generate(_steps.length, (i) => i)
                          .firstWhere((i) => !_done.contains(i), orElse: () => 0);
                      _speakStep(nextIdx);
                    },
                    icon: const Icon(Icons.volume_up_rounded, size: 17),
                    label: const Text('Sesli Oku'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ..._steps.asMap().entries.map((entry) {
                final idx = entry.key;
                final step = entry.value;
                final checked = _done.contains(idx);
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: RadarColors.liveGreen,
                  value: checked,
                  title: Text(
                    step.$1,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      decoration: checked ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  subtitle: Text(
                    step.$2,
                    style: const TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                  ),
                  secondary: IconButton(
                    icon: const Icon(Icons.volume_up_outlined, size: 18, color: RadarColors.infoCyan),
                    onPressed: () => _speakStep(idx),
                  ),
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _done.add(idx);
                      } else {
                        _done.remove(idx);
                      }
                    });
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
