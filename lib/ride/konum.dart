import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/tema.dart';

LatLng konumdan(Position p) => LatLng(p.latitude, p.longitude);

Future<void> konumIzni() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const Hata('Telefonun konum özelliği kapalı.');
  }
  var izin = await Geolocator.checkPermission();
  if (izin == LocationPermission.denied) {
    izin = await Geolocator.requestPermission();
  }
  if (izin == LocationPermission.denied ||
      izin == LocationPermission.deniedForever) {
    throw const Hata(
        'Konum izni verilmedi. Telefon ayarlarından açabilirsin.');
  }
}

Future<Position> simdikiKonum(
    {Duration sinir = const Duration(seconds: 20)}) async {
  await konumIzni();
  try {
    return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: sinir));
  } catch (_) {
    throw const Hata('GPS sinyali alınamadı. Açık alana çıkıp tekrar dene.');
  }
}

const _sonKonumOmru = Duration(hours: 6);

/// Rota ve harita için: GPS zayıfsa telefonun son bildiği konumu verir.
/// [eski] doluysa konum o kadar süre öncesine aittir.
/// Geçit bildirmek gibi "şu an buradayım" işlerinde [simdikiKonum] kullanılır.
Future<({Position konum, Duration? eski})> rotaKonumu() async {
  await konumIzni();
  try {
    final p = await simdikiKonum(sinir: const Duration(seconds: 10));
    return (konum: p, eski: null);
  } on Hata {
    Position? son;
    try {
      son = await Geolocator.getLastKnownPosition();
    } catch (_) {}
    if (son != null) {
      final yas = DateTime.now().difference(son.timestamp);
      if (yas < _sonKonumOmru) return (konum: son, eski: yas);
    }
    rethrow;
  }
}

/// Sürüş akışı. Kalıcı bildirim sayesinde ekran kapalıyken de sürer.
Stream<Position> konumAkisi() => Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 2),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Sürüş devam ediyor',
          notificationText: 'Yönlendirme ve konum takibi açık',
          enableWakeLock: true,
        ),
      ),
    );
