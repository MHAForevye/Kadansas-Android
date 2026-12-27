import 'dart:convert';

import '../core/depo.dart';

import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/geo.dart';
import '../core/tema.dart';
import 'model.dart';

/// BRouter'ın herkese açık sunucusundan rota ister.
Future<Rota> brouter(
  List<LatLng> noktalar, {
  required String profil,
  int secenek = 0,
  double? basYonu,
  List<LatLng> yasaklar = const [],
  Map<String, String> ekler = const {},
}) async {
  final sorgu = <String, String>{
    'lonlats': noktalar
        .map((p) =>
            '${p.longitude.toStringAsFixed(6)},${p.latitude.toStringAsFixed(6)}')
        .join('|'),
    'profile': profil,
    'alternativeidx': '$secenek',
    'format': 'geojson',
    'timode': '2',
    if (basYonu != null) 'heading': '${basYonu.round()}',
    if (yasaklar.isNotEmpty)
      'nogos': yasaklar
          .map((p) => '${p.longitude},${p.latitude},8')
          .join('|'),
    ...ekler,
  };
  final signature = jsonEncode(sorgu);
  final key = _rotaOnbellekAnahtari(signature);
  Map<String, dynamic>? cached;
  try {
    final raw = depo.oku('brouter_onbellek');
    if (raw != null) {
      final all = jsonDecode(raw) as Map;
      final row = all[key];
      if (row is Map && row['query'] == signature && row['rota'] is Map) {
        cached = Map<String, dynamic>.from(row);
        final t = (cached['t'] as num?)?.toInt() ?? 0;
        if (DateTime.now().millisecondsSinceEpoch - t < 7 * 86400000) {
          return Rota.fromJson(Map<String, dynamic>.from(cached['rota'] as Map));
        }
      }
    }
  } catch (_) { cached = null; }

  try {
    final r = await http.get(Uri.https('brouter.de', '/brouter', sorgu),
        headers: {'User-Agent': uygulamaKimligi})
        .timeout(const Duration(seconds: 30));
    final govde = utf8.decode(r.bodyBytes, allowMalformed: true);
    if (r.statusCode != 200 || !govde.trimLeft().startsWith('{')) {
      throw const Hata('Bu noktalar arasında rota bulunamadı.');
    }
    final rota = rotaCoz(jsonDecode(govde) as Map, noktalar.sublist(1));
    try {
      final raw = depo.oku('brouter_onbellek');
      final all = raw == null ? <String, dynamic>{} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      all[key] = {'query': signature, 't': DateTime.now().millisecondsSinceEpoch, 'rota': rota.toJson()};
      final rows = all.entries.toList()..sort((a, b) => ((b.value['t'] as num?) ?? 0).compareTo((a.value['t'] as num?) ?? 0));
      await depo.yaz('brouter_onbellek', jsonEncode(Map.fromEntries(rows.take(10))));
    } catch (_) { /* önbellek yazılamazsa rota yine kullanılabilir */ }
    return rota;
  } catch (_) {
    // Süresi geçmiş rota yalnızca ağ/servis hatasında son çare olarak kullanılır.
    if (cached != null) {
      try { return Rota.fromJson(Map<String, dynamic>.from(cached['rota'] as Map)); }
      catch (_) { /* bozuk önbellek */ }
    }
    rethrow;
  }
}

String _rotaOnbellekAnahtari(String value) {
  // Deterministik FNV-1a; kayıt içinde ayrıca tam sorgu karşılaştırılır.
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(value)) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

Rota rotaCoz(Map j, List<LatLng> hedefler) {
  final ozellik = (j['features'] as List).first as Map;
  final koord = (ozellik['geometry'] as Map)['coordinates'] as List;
  final cizgi = <LatLng>[
    for (final c in koord)
      LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())
  ];
  if (cizgi.length < 2) throw const Hata('Rota çok kısa.');
  final o = ozellik['properties'] as Map;
  double sayi(String a) => double.tryParse('${o[a]}') ?? 0;

  var talimatlar = <Talimat>[];
  final ipuclari = o['voicehints'];
  if (ipuclari is List) {
    for (final h in ipuclari) {
      final t = _ipucu(h as List, cizgi.length);
      if (t != null) talimatlar.add(t);
    }
  }
  if (ipuclari == null) talimatlar = geometridenTalimat(cizgi);

  final uzunluk =
      sayi('track-length') > 0 ? sayi('track-length') : cizgiUzunlugu(cizgi);
  return Rota(
    id: yeniKimlik(),
    ad: 'Rota',
    cizgi: cizgi,
    talimatlar: talimatlar,
    uzunluk: uzunluk,
    sure: sayi('total-time') > 0 ? sayi('total-time') : uzunluk / 4.2,
    tirmanis: sayi('filtered ascend'),
    hedefler: hedefler,
  );
}

// BRouter ipucu: [nokta, komut, kavşak çıkışı, sonrakine mesafe, açı]
Talimat? _ipucu(List h, int uzunluk) {
  if (h.length < 5) return null;
  final sira = (h[0] as num).toInt();
  if (sira <= 0 || sira >= uzunluk) return null;
  final komut = (h[1] as num).toInt();
  final cikis = (h[2] as num).toInt();
  final aci = (h[4] as num).toDouble();
  if (cikis != 0) {
    return Talimat(sira, 'Döner kavşakta ${cikis.abs()}. çıkıştan çık');
  }
  return _acidan(sira, aci, komut);
}

Talimat? _acidan(int sira, double aci, [int komut = 0]) {
  if (aci.abs() >= 160) {
    return Talimat(sira, 'Uygun yerde geri dön', uDonus: true);
  }
  if (aci <= -110) return Talimat(sira, 'Keskin sola dön');
  if (aci <= -45) return Talimat(sira, 'Sola dön');
  if (aci <= -20) return Talimat(sira, 'Hafif sola dön');
  if (aci >= 110) return Talimat(sira, 'Keskin sağa dön');
  if (aci >= 45) return Talimat(sira, 'Sağa dön');
  if (aci >= 20) return Talimat(sira, 'Hafif sağa dön');
  if (komut == 8) return Talimat(sira, 'Soldan devam et');
  if (komut == 9) return Talimat(sira, 'Sağdan devam et');
  return null;
}

/// İpucu olmayan çizgiler (kaydedilen izler) için dönüşleri çizgiden bulur.
List<Talimat> geometridenTalimat(List<LatLng> c) {
  final s = <Talimat>[];
  var sonEklenen = -1000.0;
  var yol = 0.0;
  for (var i = 1; i < c.length - 1; i++) {
    yol += mesafe(c[i - 1], c[i]);
    var a = i - 1;
    while (a > 0 && mesafe(c[a], c[i]) < 15) {
      a--;
    }
    var b = i + 1;
    while (b < c.length - 1 && mesafe(c[i], c[b]) < 15) {
      b++;
    }
    final aci = aciFarki(yon(c[a], c[i]), yon(c[i], c[b]));
    if (aci.abs() >= 55 && yol - sonEklenen > 30) {
      final t = _acidan(i, aci);
      if (t != null) {
        s.add(t);
        sonEklenen = yol;
      }
    }
  }
  return s;
}

/// Kayıtlı bir çizgiden (iz veya paylaşılan rota) yönlendirilebilir rota.
Rota cizgidenRota(String ad, List<LatLng> cizgi) {
  final u = cizgiUzunlugu(cizgi);
  return Rota(
    id: yeniKimlik(),
    ad: ad,
    cizgi: cizgi,
    talimatlar: geometridenTalimat(cizgi),
    uzunluk: u,
    sure: u / 4.2,
    hedefler: [cizgi.last],
  );
}
