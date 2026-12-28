import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';

class Uye {
  final String id, ad;
  final LatLng? yer;
  final int yas; // son konumun yaşı, saniye
  final bool benim;
  Uye(this.id, this.ad, this.yer, this.yas, this.benim);
}

Future<void> _kaydet(dynamic g) async {
  await depo.yaz('grup_id', g['id'] as String);
  await depo.yaz('grup_kod', g['kod'] as String);
}

Future<void> grupKur() async => _kaydet(await sunucu.rpc('grup_kur'));

/// Kodu sunucunun beklediği biçime getirir; geçersizse null.
/// Eski şema (yalnız sema.sql) 6 rakamlı, güncel şema 8 karakterli kod üretir.
String? grupKoduDuzelt(String yazilan) {
  final kod = yazilan.replaceAll(RegExp(r'\s'), '').toUpperCase();
  return RegExp(r'^([0-9]{6}|[0-9A-F]{8})$').hasMatch(kod) ? kod : null;
}

Future<bool> grubaKatil(String kod) async {
  final g = await sunucu.rpc('gruba_katil', {'p_kod': kod});
  if (g == null) throw const Hata('Bu kodla açık bir grup yok.');
  if (g is Map && g['pending'] == true) return false;
  await _kaydet(g); return true;
}

Future<void> gruptanAyril() async {
  final id = depo.oku('grup_id');
  if (id != null) await sunucu.rpc('gruptan_ayril', {'p_id': id});
  await grupUnut();
}

/// Süresi dolan ya da artık üyesi olunmayan grubu telefondan siler.
Future<void> grupUnut() async {
  await depo.yaz('grup_id', null);
  await depo.yaz('grup_kod', null);
}

Future<void> konumGonder(String grup, LatLng p) => sunucu.rpc(
    'konum_gonder', {'p_id': grup, 'p_lat': p.latitude, 'p_lon': p.longitude});

Future<void> konumSil(String grup) =>
    sunucu.rpc('konum_sil', {'p_id': grup});

Future<List<Uye>> grupUyeleri(String grup) async {
  final l = await sunucu.rpc('grup_uyeleri', {'p_id': grup}) as List;
  return [
    for (final u in l)
      Uye(
        u['user_id'] as String,
        u['ad'] as String,
        u['lat'] == null
            ? null
            : LatLng(
                (u['lat'] as num).toDouble(), (u['lon'] as num).toDouble()),
        ((u['yas'] ?? 0) as num).toInt(),
        u['user_id'] == sunucu.kimlik,
      )
  ];
}

/// Tur bittiğinde internet yoktuysa konumu sonraki açılışta siler.
Future<void> bekleyenKonumSil() async {
  final id = depo.oku('konum_silinecek');
  if (id == null || !sunucu.hazir) return;
  try {
    await konumSil(id);
    await depo.yaz('konum_silinecek', null);
  } catch (_) {}
}
