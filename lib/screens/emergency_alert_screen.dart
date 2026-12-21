// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/earthquake.dart';
import '../models/turkish_cities.dart';
import '../theme/radar_theme.dart';

/// Kritik büyüklükte deprem tespit edildiğinde açılan tam ekran acil uyarı arayüzü.
class EmergencyAlertScreen extends StatefulWidget {
  final Earthquake earthquake;
  final TurkishCity selectedCity;
  final VoidCallback onSilence;
  final bool isTestAlert;

  const EmergencyAlertScreen({
    super.key,
    required this.earthquake,
    required this.selectedCity,
    required this.onSilence,
    this.isTestAlert = false,
  });

  @override
  State<EmergencyAlertScreen> createState() => _EmergencyAlertScreenState();
}

class _EmergencyAlertScreenState extends State<EmergencyAlertScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final distanceKm = widget.earthquake.distanceKmTo(
      widget.selectedCity.latitude,
      widget.selectedCity.longitude,
    );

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
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.isTestAlert)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: RadarColors.warningAmber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: RadarColors.warningAmber),
                        ),
                        child: const Text(
                          'TEST ALARMI',
                          style: TextStyle(
                            color: RadarColors.warningAmber,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ScaleTransition(
                      scale: Tween<double>(begin: 0.92, end: 1.08).animate(
                        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        size: 112,
                        color: RadarColors.criticalRed,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'SİSMİK UYARI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 3.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ÇÖK • KAPAN • TUTUN',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.2,
                        color: RadarColors.warningAmber,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RadarColors.criticalRed, width: 2),
                      ),
                      child: Column(
                        children: [
                          Text(
                            widget.earthquake.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'BÜYÜKLÜK: ${widget.earthquake.magnitude.toStringAsFixed(1)}',
                            style: const TextStyle(
                              fontSize: 34,
                              color: RadarColors.criticalRed,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Derinlik: ${widget.earthquake.depthKm.toStringAsFixed(1)} km  •  '
                            '${widget.selectedCity.name}: ${distanceKm.round()} km',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: RadarColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 36),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RadarColors.criticalRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 18),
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
