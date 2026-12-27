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

Future<Position> simdikiKonum() async {
  await konumIzni();
  return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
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
