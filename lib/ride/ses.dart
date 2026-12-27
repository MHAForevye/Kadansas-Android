import 'package:flutter_tts/flutter_tts.dart';

import '../core/depo.dart';

/// Telefonun Türkçe sesiyle anons. Anons sırasında müzik kısılır.
class Ses {
  final _tts = FlutterTts();
  Future<void>? _kurulum;

  Future<void> _kur() async {
    await _tts.setLanguage('tr-TR');
    await _tts.setSpeechRate(0.5);
    await _tts.setQueueMode(1); // anonslar birbirini kesmesin
  }

  Future<void> soyle(String yazi) async {
    if (depo.sessiz) return;
    try {
      await (_kurulum ??= _kur());
      await _tts.speak(yazi, focus: true);
    } catch (_) {
      // Ses motoru yoksa sürüş yine de sürsün.
    }
  }

  Future<void> sus() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
