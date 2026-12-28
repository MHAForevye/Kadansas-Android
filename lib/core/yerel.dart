import 'package:flutter/services.dart';

const _kanal = MethodChannel('kadansas/yerel');

/// Android widget/bildirim köprüsü. Testte ve diğer platformlarda sessizce geçer.
Future<String?> yerel(String islem) async {
  try {
    return await _kanal.invokeMethod<String>(islem);
  } catch (_) {
    return null;
  }
}
