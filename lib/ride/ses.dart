import 'package:flutter_tts/flutter_tts.dart';

import '../core/depo.dart';

enum SesDurumu { hazir, inmemis, yok }

/// Telefonun Türkçe sesiyle anons. Anons sırasında müzik kısılır.
class Ses {
  final _tts = FlutterTts();
  Future<void>? _kurulum;

  Future<void> _kur() async {
    await _tts.setLanguage('tr-TR');
    await _tts.setSpeechRate(0.5);
    await _tts.setQueueMode(1); // anonslar birbirini kesmesin
  }

  /// Telefonda Türkçe okuma sesi var mı? Her çağrıda yeniden bakılır.
  Future<SesDurumu> turkceDurumu() async {
    const bekle = Duration(seconds: 8);
    try {
      final var_ = await _tts.isLanguageAvailable('tr-TR').timeout(bekle);
      if (var_ != true) return SesDurumu.yok;
      final indi = await _tts.isLanguageInstalled('tr-TR').timeout(bekle);
      _kurulum = null; // yeni yüklenen ses hemen kullanılsın
      return indi == true ? SesDurumu.hazir : SesDurumu.inmemis;
    } catch (_) {
      return SesDurumu.yok;
    }
  }

  Future<void> soyle(String yazi) async {
    if (depo.sessiz) return;
    try {
      await (_kurulum ??= _kur());
      await _tts.speak(yazi, focus: true);
    } catch (_) {
      _kurulum = null; // sonraki anonsta yeniden kurulsun
      // Ses motoru yoksa sürüş yine de sürsün.
    }
  }

  Future<void> sus() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
