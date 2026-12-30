import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../data/edge_grup.dart';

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
  if (id != null) {
    if (cloudflareGrup.hazir) {
      try { await cloudflareGrup.gruptanAyril(id); } catch (_) { await cloudflareGrup.biletTemizle(id); }
    }
    await sunucu.rpc('gruptan_ayril', {'p_id': id});
  }
  await grupUnut();
}

/// Süresi dolan ya da artık üyesi olunmayan grubu telefondan siler.
Future<void> grupUnut() async {
  final eski = depo.oku('grup_id');
  if (eski != null) await cloudflareGrup.biletTemizle(eski);
  await depo.yaz('grup_id', null);
  await depo.yaz('grup_kod', null);
}

Future<void> konumGonder(String grup, LatLng p) async {
  if (cloudflareGrup.hazir) {
    try {
      await cloudflareGrup.konumGonder(grup, p.latitude, p.longitude);
      return;
    } catch (_) {
      // Edge servisi geçici olarak erişilemezse grup sürüşü Supabase üzerinden devam eder.
    }
  }
  await sunucu.rpc('konum_gonder', {'p_id': grup, 'p_lat': p.latitude, 'p_lon': p.longitude});
}

Future<void> konumSil(String grup) async {
  if (cloudflareGrup.hazir) {
    try { await cloudflareGrup.konumSil(grup); return; } catch (_) {}
  }
  await sunucu.rpc('konum_sil', {'p_id': grup});
}

Uye _uye(Map u) => Uye(
  u['user_id'] as String,
  (u['ad'] ?? 'Sürücü') as String,
  u['lat'] == null || u['lon'] == null ? null : LatLng((u['lat'] as num).toDouble(), (u['lon'] as num).toDouble()),
  ((u['yas'] ?? 0) as num).toInt(),
  u['user_id'] == sunucu.kimlik,
);

Future<List<Uye>> grupUyeleri(String grup) async {
  if (cloudflareGrup.hazir) {
    try {
      final rows = await cloudflareGrup.uyeler(grup);
      return rows.map(_uye).toList();
    } catch (_) {
      // Sağlık/erişim sorunu halinde mevcut Supabase grup servisi geri dönüş yoludur.
    }
  }
  final l = await sunucu.rpc('grup_uyeleri', {'p_id': grup}) as List;
  return [for (final u in l) _uye(Map<String, dynamic>.from(u as Map))];
}

Stream<List<Uye>> grupCanliBaglan(String grup, {void Function(bool)? durum}) async* {
  if (!cloudflareGrup.hazir) return;
  final state = <String, Map<String, dynamic>>{};
  await for (final event in cloudflareGrup.canliAkis(grup)) {
    final type = event['type'];
    if (type == 'status') { durum?.call(event['connected'] == true); continue; }
    if (type == 'snapshot' && event['members'] is List) {
      state.clear();
      for (final row in (event['members'] as List).whereType<Map>()) {
        final m = Map<String, dynamic>.from(row);
        if (m['user_id'] is String) state[m['user_id'] as String] = m;
      }
    } else if (type == 'location' && event['user_id'] is String) {
      final id = event['user_id'] as String;
      final member = state.putIfAbsent(id, () => {'user_id': id, 'ad': 'Sürücü'});
      member['lat'] = event['lat']; member['lon'] = event['lon'];
      member['updated_at'] = event['updated_at']; member['yas'] = 0;
    } else if (type == 'locations' && event['locations'] is List) {
      for (final row in (event['locations'] as List).whereType<Map>()) {
        final update = Map<String, dynamic>.from(row);
        final id = update['user_id'];
        if (id is! String) continue;
        final member = state.putIfAbsent(id, () => {'user_id': id, 'ad': 'Sürücü'});
        member['lat'] = update['lat']; member['lon'] = update['lon'];
        member['updated_at'] = update['updated_at']; member['yas'] = 0;
      }
    } else if (type == 'location_removed' && event['user_id'] is String) {
      final member = state[event['user_id'] as String];
      if (member != null) { member['lat'] = null; member['lon'] = null; member['yas'] = 0; }
    }
    if (type == 'snapshot' || type == 'location' || type == 'locations' || type == 'location_removed') {
      yield state.values.map(_uye).toList();
    }
  }
}

Future<Map<String, dynamic>> grupMesajGonder(String grup, String metin) => cloudflareGrup.mesajGonder(grup, metin);
Future<List<Map<String, dynamic>>> grupMesajlariniAl(String grup, {int limit = 30, int? before}) => cloudflareGrup.mesajlariAl(grup, limit: limit, before: before);

/// Tur bittiğinde internet yoktuysa konumu sonraki açılışta siler.
Future<void> bekleyenKonumSil() async {
  final id = depo.oku('konum_silinecek');
  if (id == null || !sunucu.hazir) return;
  try {
    await konumSil(id);
    await depo.yaz('konum_silinecek', null);
  } catch (_) {}
}
