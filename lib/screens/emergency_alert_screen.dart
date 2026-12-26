import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../theme/radar_theme.dart';

/// Kritik büyüklükte deprem tespit edildiğinde açılan canlı S-dalgası geri sayımlı acil uyarı ekranı.
class EmergencyAlertScreen extends StatefulWidget {
  final Earthquake earthquake;
  final TurkishCity selectedCity;
  final double? userLat;
  final double? userLon;
  final String? locationLabel;
  final String? familyAlertNote;
  final double soilBoostMmi;
  final VoidCallback onSilence;
  final VoidCallback? onSendSafeMessage;
  final VoidCallback? onOpenSafetyCheckin;
  final VoidCallback? onOpenRegionCamera;
  final bool isTestAlert;

  const EmergencyAlertScreen({
    super.key,
    required this.earthquake,
    required this.selectedCity,
    this.userLat,
    this.userLon,
    this.locationLabel,
    this.familyAlertNote,
    this.soilBoostMmi = 0.0,
    required this.onSilence,
    this.onSendSafeMessage,
    this.onOpenSafetyCheckin,
    this.onOpenRegionCamera,
    this.isTestAlert = false,
  });

  @override
  State<EmergencyAlertScreen> createState() => _EmergencyAlertScreenState();
}

class _EmergencyAlertScreenState extends State<EmergencyAlertScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  Timer? _countdownTimer;
  late final double _distanceKm;
  late final double _totalSWaveSec;
  late double _remainingSWaveSec;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);

    _distanceKm = widget.earthquake.distanceKmTo(
      widget.userLat ?? widget.selectedCity.latitude,
      widget.userLon ?? widget.selectedCity.longitude,
    );
    // Test alarmında bile görsel geri sayımı deneyimleyebilmek için min 15 sn simüle et
    final rawS = widget.earthquake.estimatedSWaveSeconds(_distanceKm);
    _totalSWaveSec = widget.isTestAlert ? (rawS < 12 ? 15.0 : rawS) : rawS;
    _remainingSWaveSec = _totalSWaveSec;

    _countdownTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (_remainingSWaveSec <= 0) {
        _countdownTimer?.cancel();
        return;
      }
      setState(() {
        _remainingSWaveSec = (_remainingSWaveSec - 0.25).clamp(0.0, 999.0);
      });
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locLabel = widget.locationLabel ?? widget.selectedCity.name;
    final feltLabel = widget.earthquake.estimatedFeltLabelAt(
      _distanceKm,
      soilBoostMmi: widget.soilBoostMmi,
    );
    final progress = _totalSWaveSec > 0
        ? (1.0 - (_remainingSWaveSec / _totalSWaveSec)).clamp(0.0, 1.0)
        : 1.0;

    return Scaffold(
      backgroundColor: const Color(0xFF1A0005),
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _HazardStripesPainter()),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.isTestAlert)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: RadarColors.warningAmber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: RadarColors.warningAmber),
                        ),
                        child: const Text(
                          'TEST ALARMI • SESLİ UYARI & S-DALGASI SİMÜLASYONU',
                          style: TextStyle(
                            color: RadarColors.warningAmber,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    if (widget.earthquake.isTsunamiRisk)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: RadarColors.criticalRed.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RadarColors.criticalRed, width: 2),
                        ),
                        child: const Text(
                          '🌊 TSUNAMİ RİSKİ! KIYIDAN UZAKLAŞIP DERHAL YÜKSEK KESİMLERE ÇIKIN!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    if (widget.familyAlertNote != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: RadarColors.warningAmber.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RadarColors.warningAmber),
                        ),
                        child: Text(
                          '💛 ${widget.familyAlertNote!}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ScaleTransition(
                      scale: Tween<double>(begin: 0.92, end: 1.08).animate(
                        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        size: 92,
                        color: RadarColors.criticalRed,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'SİSMİK UYARI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 3.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'ÇÖK • KAPAN • TUTUN',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.2,
                        color: RadarColors.warningAmber,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Canlı S-Dalgası Geri Sayım Kutusu
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: RadarColors.criticalRed.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RadarColors.criticalRed, width: 1.8),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _remainingSWaveSec > 0
                                ? 'YIKICI S DALGASINA KALAN SÜRE'
                                : 'SARSINTI DALGASI BÖLGEYE ULAŞTI!',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: RadarColors.warningAmber,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _remainingSWaveSec > 0
                                ? '${_remainingSWaveSec.ceil()} SANİYE'
                                : 'KENDİNİZİ KORUYUN',
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 8,
                              backgroundColor: Colors.black54,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                RadarColors.criticalRed,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tahmini Hissedilen Şiddet: $feltLabel',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RadarColors.criticalRed.withValues(alpha: 0.7), width: 1.5),
                      ),
                      child: Column(
                        children: [
                          Text(
                            widget.earthquake.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'BÜYÜKLÜK: ${widget.earthquake.magnitude.toStringAsFixed(1)}',
                            style: const TextStyle(
                              fontSize: 30,
                              color: RadarColors.criticalRed,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Derinlik: ${widget.earthquake.depthKm.toStringAsFixed(1)} km  •  '
                            '$locLabel: ${_distanceKm.round()} km  •  ${widget.earthquake.providerLabel}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: RadarColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (widget.onSendSafeMessage != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: RadarColors.liveGreen,
                            side: const BorderSide(color: RadarColors.liveGreen, width: 1.6),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: widget.onSendSafeMessage,
                          icon: const Icon(Icons.check_circle_outline, size: 22),
                          label: const Text(
                            'AİLEME "GÜVENDEYİM" + KONUM GÖNDER',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (widget.onOpenRegionCamera != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: RadarColors.infoCyan,
                            side: const BorderSide(color: RadarColors.infoCyan, width: 1.6),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            widget.onSilence();
                            Navigator.of(context).pop();
                            widget.onOpenRegionCamera!();
                          },
                          icon: const Icon(Icons.videocam_rounded, size: 20),
                          label: const Text(
                            '📹 BÖLGE CANLI ŞEHİR KAMERASINI AÇ',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (widget.onOpenSafetyCheckin != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: RadarColors.warningAmber,
                            side: const BorderSide(color: RadarColors.warningAmber, width: 1.6),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            widget.onSilence();
                            Navigator.of(context).pop();
                            widget.onOpenSafetyCheckin!();
                          },
                          icon: const Icon(Icons.health_and_safety_rounded, size: 20),
                          label: const Text(
                            'SARSINTI DURDU → İYİ MİSİN? KONTROLÜ',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RadarColors.criticalRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 17),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          widget.onSilence();
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.volume_off_rounded, size: 24),
                        label: const Text(
                          'SİRENİ SUSTUR',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HazardStripesPainter extends CustomPainter {
  const _HazardStripesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = RadarColors.criticalRed.withValues(alpha: 0.06)
      ..strokeWidth = 4;

    for (double x = -size.height; x < size.width + size.height; x += 26) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x - 140, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
