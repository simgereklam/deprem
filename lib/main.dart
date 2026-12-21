// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'screens/radar_home_screen.dart';
import 'services/alarm_service.dart';
import 'services/earthquake_service.dart';
import 'services/native_monitor_service.dart';
import 'services/settings_service.dart';
import 'theme/radar_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DepremAnadoluPro());
}

class DepremAnadoluPro extends StatelessWidget {
  final EarthquakeService? earthquakeService;
  final SettingsService? settingsService;
  final AlarmService? alarmService;
  final NativeMonitorService? nativeMonitorService;
  final bool enableNetworkTiles;

  const DepremAnadoluPro({
    super.key,
    this.earthquakeService,
    this.settingsService,
    this.alarmService,
    this.nativeMonitorService,
    this.enableNetworkTiles = true,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Anadolu Deprem Radarı',
      debugShowCheckedModeBanner: false,
      theme: buildRadarTheme(),
      home: RadarHomeScreen(
        earthquakeService: earthquakeService,
        settingsService: settingsService,
        alarmService: alarmService,
        nativeMonitorService: nativeMonitorService,
        enableNetworkTiles: enableNetworkTiles,
      ),
    );
  }
}
