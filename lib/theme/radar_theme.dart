// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Anadolu Deprem Radarı karanlık siber-radar renk paleti ve tema tanımları.
class RadarColors {
  RadarColors._();

  static const Color background = Color(0xFF05070C);
  static const Color surface = Color(0xFF0A101B);
  static const Color surfaceElevated = Color(0xFF101929);
  static const Color border = Color(0xFF1B3050);

  static const Color liveGreen = Color(0xFF00F5A0);
  static const Color infoCyan = Color(0xFF00D9FF);
  static const Color warningAmber = Color(0xFFFFB020);
  static const Color criticalRed = Color(0xFFFF1E56);

  static const Color textPrimary = Color(0xFFF0F6FF);
  static const Color textSecondary = Color(0xFF8AA2C4);
  static const Color textMuted = Color(0xFF556D91);

  static Color forMagnitude(double magnitude) {
    if (magnitude >= 5.0) return criticalRed;
    if (magnitude >= 4.0) return const Color(0xFFFF5A36);
    if (magnitude >= 3.0) return warningAmber;
    return infoCyan;
  }
}

ThemeData buildRadarTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: RadarColors.background,
    colorScheme: const ColorScheme.dark(
      primary: RadarColors.liveGreen,
      secondary: RadarColors.infoCyan,
      error: RadarColors.criticalRed,
      surface: RadarColors.surface,
      onSurface: RadarColors.textPrimary,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: RadarColors.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: RadarColors.textPrimary,
    ),
    cardTheme: CardThemeData(
      color: RadarColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: RadarColors.border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: RadarColors.surface,
      indicatorColor: RadarColors.liveGreen.withValues(alpha: 0.16),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? RadarColors.liveGreen : RadarColors.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? RadarColors.liveGreen : RadarColors.textSecondary,
        );
      }),
    ),
  );
}
