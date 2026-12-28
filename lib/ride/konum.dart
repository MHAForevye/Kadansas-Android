import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/tema.dart';

LatLng konumdan(Position p) => LatLng(p.latitude, p.longitude);

/// Yalnızca izni ister. Telefonun konumu kapalıyken de sorulabilir.
Future<void> izinAl() async {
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

Future<void> konumIzni() async {
  // Önce izin: konum kapalıyken de izin penceresi çıksın.
  await izinAl();
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const Hata('Telefonun konum özelliği kapalı.');
  }
}

/// Hiçbir pencere açmadan: konum açık ve izin verilmiş mi?
/// Kendiliğinden tekrar denemeler bunu kullanır.
Future<bool> konumHazirMi() async {
  try {
    final izin = await Geolocator.checkPermission();
    return izin != LocationPermission.denied &&
        izin != LocationPermission.deniedForever &&
        await Geolocator.isLocationServiceEnabled();
  } catch (_) {
    return false;
  }
}

/// Kullanıcı yalnızca "yaklaşık konum" izni verdiyse true.
Future<bool> yaklasikKonumMu() async {
  try {
    return await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.reduced;
  } catch (_) {
    return false;
  }
}

/// Eksik olan hangisiyse onun telefon ayarını açar.
Future<void> konumAyariniAc() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  } catch (_) {}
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

/// Rota ve harita için: GPS zayıfsa ya da konum kapalıysa telefonun son
/// bildiği konumu verir. [eski] doluysa konum o kadar süre öncesine aittir.
/// Geçit bildirmek gibi "şu an buradayım" işlerinde [simdikiKonum] kullanılır.
Future<({Position konum, Duration? eski})> rotaKonumu() async {
  await izinAl();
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

// geolocator Android'de aynı anda TEK konum akışı tutar: açık bir akış varken
// istenen ikincisi yeni ayarları yok sayıp eskisini döndürür. Harita
// önizlemesi açık kalırsa sürüş, arka plan servisini hiç başlatamaz. Bu yüzden
// iki akış da buradan yönetilir ve aynı anda yalnızca biri açıktır.

/// Sürüş ekranı açıkken harita önizlemesi çalışmaz.
final surusAcik = ValueNotifier<bool>(false);

StreamSubscription<Position>? _onizleme;

/// Haritadaki konum işareti için ön plan akışı.
void onizlemeBaslat(void Function(Position) al) {
  if (_onizleme != null || surusAcik.value) return;
  _onizleme = Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 3,
    ),
  ).listen(
    al,
    // Konum kapatılırsa akışı bırak; açılınca yeniden kurulabilsin.
    onError: (_) => onizlemeDurdur(),
  );
}

Future<void> onizlemeDurdur() async {
  final abone = _onizleme;
  _onizleme = null;
  await abone?.cancel();
}

/// Sürüş akışı. Kalıcı bildirim sayesinde ekran kapalıyken de sürer.
/// Çağırmadan önce [onizlemeDurdur] beklenmelidir.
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
