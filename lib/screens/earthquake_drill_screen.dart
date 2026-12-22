import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/radar_theme.dart';

/// 60 Saniyelik Gerçekçi Aile Deprem Tatbikatı (Adım Adım Sesli & Geri Sayımlı Simülatör).
class EarthquakeDrillScreen extends StatefulWidget {
  final String cityName;
  final ValueChanged<String> onSpeak;
  final VoidCallback onStopSpeak;
  final VoidCallback onOpenSafetyCheckin;

  const EarthquakeDrillScreen({
    super.key,
    required this.cityName,
    required this.onSpeak,
    required this.onStopSpeak,
    required this.onOpenSafetyCheckin,
  });

  @override
  State<EarthquakeDrillScreen> createState() => _EarthquakeDrillScreenState();
}

class _EarthquakeDrillScreenState extends State<EarthquakeDrillScreen> {
  static const int _totalSec = 60;
  String _selectedScenario = 'Marmara M 6.8';
  bool _running = false;
  bool _completed = false;
  int _elapsedSec = 0;
  Timer? _timer;
  int _lastStage = -1;

  List<String> get _scenarios => [
        'Marmara M 6.8',
        'Ege / İzmir M 6.6',
        'Doğu Anadolu M 7.0',
        '${widget.cityName} Yakını M 6.5',
      ];

  (int stage, String title, String instruction, Color color, String speech) _stageInfo(int sec) {
    if (sec < 15) {
      return (
        1,
        '1/4 • P-DALGASI ERKEN UYARISI (${15 - sec} sn)',
        'Yıkıcı S-dalgası gelmeden hemen sağlam bir masa, yatak veya koltuk yanına geçin! Pencerelerden uzaklaşın.',
        RadarColors.warningAmber,
        'Tatbikat başladı! $_selectedScenario senaryosu. P dalgası algılandı! Yıkıcı S dalgasına on beş saniye! Hemen güvenli bir eşyanın yanında çök, kapan, tutun!',
      );
    }
    if (sec < 35) {
      return (
        2,
        '2/4 • SARSINTI ANI — ÇÖK • KAPAN • TUTUN',
        'Başınızı ve ensenizi koruyun. Sarsıntı bitene kadar yerinizden kalkmayın; balkon, merdiven ve asansöre yönelmeyin!',
        RadarColors.criticalRed,
        'Sarsıntı dalgası ulaştı! Başınızı ve ensenizi iki elinizle koruyun, sakin kalın ve sarsıntı bitene kadar kalkmayın.',
      );
    }
    if (sec < 50) {
      return (
        3,
        '3/4 • SARSINTI DURDU — VANA & ŞALTER KONTROLÜ',
        'Doğalgaz vanasını ve elektrik şalterini kapatın. Sağlam ayakkabınızı giyip deprem çantanızı alın.',
        RadarColors.infoCyan,
        'Sarsıntı durdu. Yaralanma kontrolü yapın, doğalgaz vanası ve elektrik şalterini kapatın, deprem çantanızı alın.',
      );
    }
    return (
      4,
      '4/4 • TAHLİYE & TOPLANMA ALANI',
      'Asansör kullanmadan merdivenlerden açık alana inin. Toplanma Pusulası ile güvenli alana yürüyün ve ailenize "Güvendeyim" gönderin.',
      RadarColors.liveGreen,
      'Merdivenlerden güvenle dışarı çıkın, binalardan uzaklaşın ve toplanma alanına geçin. Tatbikat neredeyse tamamlandı.',
    );
  }

  void _startDrill() {
    _timer?.cancel();
    setState(() {
      _running = true;
      _completed = false;
      _elapsedSec = 0;
      _lastStage = -1;
    });
    _announceIfNeeded(0);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_elapsedSec + 1 >= _totalSec) {
        _timer?.cancel();
        setState(() {
          _elapsedSec = _totalSec;
          _running = false;
          _completed = true;
        });
        widget.onSpeak(
          'Tebrikler! Altmış saniyelik aile deprem tatbikatını başarıyla tamamladınız.',
        );
      } else {
        setState(() => _elapsedSec++);
        _announceIfNeeded(_elapsedSec);
      }
    });
  }

  void _announceIfNeeded(int sec) {
    final info = _stageInfo(sec);
    if (info.$1 != _lastStage) {
      _lastStage = info.$1;
      widget.onSpeak(info.$5);
    }
  }

  void _stopDrill() {
    _timer?.cancel();
    widget.onStopSpeak();
    setState(() {
      _running = false;
      _elapsedSec = 0;
      _lastStage = -1;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.onStopSpeak();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = _stageInfo(_elapsedSec);
    final progress = (_elapsedSec / _totalSec).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: RadarColors.background,
      appBar: AppBar(
        title: const Text(
          '60 sn Aile Deprem Tatbikatı',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: RadarColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _running ? info.$4 : RadarColors.infoCyan.withValues(alpha: 0.5),
                  width: _running ? 1.8 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TATBİKAT SENARYOSU SEÇİN',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: RadarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _scenarios.map((s) {
                      final selected = _selectedScenario == s;
                      return ChoiceChip(
                        label: Text(
                          s,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.black : RadarColors.textPrimary,
                          ),
                        ),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: RadarColors.warningAmber,
                        backgroundColor: RadarColors.surfaceElevated,
                        onSelected: _running ? null : (_) => setState(() => _selectedScenario = s),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: (_running ? info.$4 : RadarColors.liveGreen).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _running ? info.$4 : RadarColors.liveGreen.withValues(alpha: 0.55),
                  width: 1.6,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    _completed
                        ? Icons.verified_rounded
                        : _running
                            ? Icons.warning_amber_rounded
                            : Icons.play_circle_outline_rounded,
                    size: 58,
                    color: _completed ? RadarColors.liveGreen : info.$4,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _completed
                        ? 'TATBİKAT TAMAMLANDI! (100/100)'
                        : _running
                            ? info.$2
                            : 'AİLECE 60 SANİYELİK CANLI PROVA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: _completed ? RadarColors.liveGreen : Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _completed
                        ? 'Harika! Ailenizle birlikte Çök-Kapan-Tutun, vana kapatma ve toplanma alanı adımlarını başarıyla prova ettiniz.'
                        : _running
                            ? info.$3
                            : 'Gerçek bir deprem anında panik yapmamak için sesli yönlendirmeli 4 aşamalı tatbikatı başlatın.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: RadarColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: Colors.black45,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _completed ? RadarColors.liveGreen : info.$4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$_elapsedSec sn / $_totalSec sn',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _running ? RadarColors.criticalRed : RadarColors.liveGreen,
                  foregroundColor: _running ? Colors.white : Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _running ? _stopDrill : _startDrill,
                icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 24),
                label: Text(
                  _running ? 'TATBİKATI DURDUR' : 'SESLİ TATBİKATI BAŞLAT',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                ),
              ),
            ),
            if (_completed) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RadarColors.warningAmber,
                    side: const BorderSide(color: RadarColors.warningAmber),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onOpenSafetyCheckin();
                  },
                  icon: const Icon(Icons.health_and_safety_rounded, size: 20),
                  label: const Text(
                    'ŞİMDİ 30 SN "İYİ MİSİN?" PROVASINA GEÇ',
                    style: TextStyle(fontWeight: FontWeight.w800),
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
