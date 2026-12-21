import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Acil durum sireni ve deprem düdüğü ses / titreşim yöneticisi.
class AlarmService {
  // pubspec.yaml içindeki deterministik dosya yolları:
  // assets/audio/siren.wav ve assets/audio/whistle.wav
  static const String sirenAssetPath = 'audio/siren.wav';
  static const String whistleAssetPath = 'audio/whistle.wav';

  final AudioPlayer _sirenPlayer = AudioPlayer();
  final AudioPlayer _whistlePlayer = AudioPlayer();
  Timer? _vibrationTimer;

  bool _sirenPlaying = false;
  bool _whistlePlaying = false;

  bool get isSirenPlaying => _sirenPlaying;
  bool get isWhistlePlaying => _whistlePlaying;

  Future<void> startSiren({
    bool playSound = true,
    bool vibrate = true,
  }) async {
    await stopWhistle();
    _sirenPlaying = true;

    if (playSound) {
      try {
        await _sirenPlayer.setReleaseMode(ReleaseMode.loop);
        await _sirenPlayer.setVolume(1.0);
        await _sirenPlayer.play(AssetSource(sirenAssetPath));
      } catch (e) {
        debugPrint('Siren çalma hatası: $e');
      }
    }

    if (vibrate) {
      _startVibrationLoop();
    }
  }

  Future<void> stopSiren() async {
    _sirenPlaying = false;
    _stopVibrationLoop();
    try {
      await _sirenPlayer.stop();
    } catch (e) {
      debugPrint('Siren durdurma hatası: $e');
    }
  }

  Future<void> startWhistle() async {
    await stopSiren();
    _whistlePlaying = true;
    try {
      await _whistlePlayer.setReleaseMode(ReleaseMode.loop);
      await _whistlePlayer.setVolume(1.0);
      await _whistlePlayer.play(AssetSource(whistleAssetPath));
    } catch (e) {
      debugPrint('Düdük çalma hatası: $e');
    }
  }

  Future<void> stopWhistle() async {
    _whistlePlaying = false;
    try {
      await _whistlePlayer.stop();
    } catch (e) {
      debugPrint('Düdük durdurma hatası: $e');
    }
  }

  void _startVibrationLoop() {
    _vibrationTimer?.cancel();
    HapticFeedback.heavyImpact();
    _vibrationTimer = Timer.periodic(const Duration(milliseconds: 850), (_) {
      HapticFeedback.heavyImpact();
    });
  }

  void _stopVibrationLoop() {
    _vibrationTimer?.cancel();
    _vibrationTimer = null;
  }

  Future<void> dispose() async {
    _stopVibrationLoop();
    await _sirenPlayer.dispose();
    await _whistlePlayer.dispose();
  }
}
