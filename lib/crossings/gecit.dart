import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../privacy/gizlilik.dart';

/// Topluluğun bildirdiği yaya geçidi.
class SunucuGecit {
  final String id, durum;
  final LatLng yer;
  final DateTime? sonTeyit;
  SunucuGecit(this.id, this.durum, this.yer, this.sonTeyit);

  bool get rotadaKullanilir => durum == 'dogrulanmis' || durum == 'onayli';
  bool get eski =>
      sonTeyit != null && DateTime.now().difference(sonTeyit!).inDays > 180;
  bool get sorulmali => durum == 'aday' || (rotadaKullanilir && eski);

  String get durumYazisi => switch (durum) {
        'dogrulanmis' => 'Doğrulanmış geçit',
        'onayli' => 'Onaylı sürücü bildirdi',
        'askida' => 'Askıda (yok diyenler var)',
        _ => 'Aday geçit, henüz doğrulanmadı',
      };

  /// Haritadaki levha; köşesindeki nokta geçidin durumunu gösterir.
  String get resim => switch (durum) {
        'dogrulanmis' || 'onayli' => 'gecit_teyitli',
        'askida' => 'gecit_askida',
        _ => 'gecit_aday',
      };
}

Future<List<SunucuGecit>> gecitleriGetir(LatLngBounds s) async {
  if (!sunucu.hazir) return [];
  final l = await sunucu.rpc('gecitler', {
    'p_g': s.southwest.latitude,
    'p_b': s.southwest.longitude,
    'p_k': s.northeast.latitude,
    'p_d': s.northeast.longitude,
  }) as List;
  return [
    for (final g in l)
      SunucuGecit(
        g['id'] as String,
        g['durum'] as String,
        LatLng((g['lat'] as num).toDouble(), (g['lon'] as num).toDouble()),
        DateTime.tryParse('${g['son_teyit']}'),
      )
  ];
}

void _durmusMu(Position p) {
  if (p.speed * 3.6 >= 3) {
    throw const Hata('Geçit bildirmek için durman gerekiyor.');
  }
  if (p.accuracy > 25) {
    throw const Hata('GPS henüz yeterince hassas değil, biraz bekle.');
  }
}

/// Bulunduğun yerdeki geçidi bildirir.
/// Gönderildiyse true, vazgeçildiyse false.
Future<bool> gecitBildir(BuildContext context, Position p) async {
  _durmusMu(p);
  final yer = LatLng(p.latitude, p.longitude);
  if (evde(yer)) {
    final devam = await onayla(context, 'Ev bölgendesin',
        'Bu geçidi bildirirsen sunucu bu konumu görür. Yine de bildirilsin mi?');
    if (!devam) return false;
  }
  await sunucu.rpc('gecit_bildir', {
    'p_lat': p.latitude,
    'p_lon': p.longitude,
    'p_cihaz': depo.cihaz,
    'p_sahte': p.isMocked,
  });
  return true;
}

Future<void> gecitOyla(SunucuGecit g, bool evet, Position p) async {
  _durmusMu(p);
  if (mesafe(LatLng(p.latitude, p.longitude), g.yer) > 30) {
    throw const Hata('Oy vermek için geçide 30 metreden yakın olmalısın.');
  }
  await sunucu.rpc('gecit_oyla', {
    'p_id': g.id,
    'p_evet': evet,
    'p_lat': p.latitude,
    'p_lon': p.longitude,
    'p_cihaz': depo.cihaz,
    'p_sahte': p.isMocked,
  });
}
