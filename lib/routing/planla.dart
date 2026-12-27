import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/tema.dart';
import '../crossings/gecit.dart';
import '../map/osm.dart';
import '../privacy/gizlilik.dart';
import 'brouter.dart';
import 'model.dart';

/// Web sürümüyle aynı BRouter profil ve seçeneklerini kullanır.
/// Sakin: trekking + avoid_unsafe; az yokuş: trekking + consider_elevation.
String brouterProfilTercihi(String yol) => yol == 'kisa' ? 'shortest' : 'trekking';

// Web sürümünde profile:allow_steps yalnızca 'asla' seçiminde kapatılır.
bool brouterMerdivensizTercihi(String kopru) => kopru == 'asla';

Map<String, String> brouterEkTercihleri(String yol,
        {required bool merdivensiz}) => {
      if (yol == 'sakin') 'profile:avoid_unsafe': '1',
      if (yol == 'duz') 'profile:consider_elevation': '1',
      if (merdivensiz) 'profile:allow_steps': '0',
    };

String _profil() => brouterProfilTercihi(depo.yolTercihi);

Map<String, String> _ekler(bool merdivensiz) =>
    brouterEkTercihleri(depo.yolTercihi, merdivensiz: merdivensiz);

Future<Rota> _hesapla(List<LatLng> noktalar,
    {int secenek = 0,
    double? basYonu,
    List<LatLng> yasaklar = const [],
    bool? merdivensiz}) async {
  final ms = merdivensiz ?? brouterMerdivensizTercihi(depo.kopru);
  // Tercih parametreleri hata halinde sessizce kaldırılmaz; aksi halde web ve
  // Android aynı tercihte farklı rota verebilir.
  return brouter(noktalar,
      profil: _profil(),
      secenek: secenek,
      basYonu: basYonu,
      yasaklar: yasaklar,
      ekler: _ekler(ms));
}

/// Rota bir köprünün iki ucundan da geçiyorsa o köprü kullanılıyor demektir.
List<LatLng> _kullanilanKopruUclari(Rota r, List<List<LatLng>> kopruler) {
  final uclar = <LatLng>[];
  for (final k in kopruler) {
    final orta = k[k.length ~/ 2];
    if (enYakin(k.first, r.cizgi).uzaklik < 12 &&
        enYakin(k.last, r.cizgi).uzaklik < 12 &&
        enYakin(orta, r.cizgi).uzaklik < 12) {
      uclar.addAll([k.first, k.last]);
    }
  }
  return uclar;
}

/// A rotası + yaya geçidinden yürüme + B rotası.
Rota _birlestir(Rota a, Rota b, LatLng karsi, String metin) {
  final kayma = a.cizgi.length;
  final yurume = mesafe(a.cizgi.last, karsi);
  return Rota(
    id: yeniKimlik(),
    ad: b.ad,
    cizgi: [...a.cizgi, ...b.cizgi],
    talimatlar: [
      ...a.talimatlar,
      Talimat(a.cizgi.length - 1, metin, gecit: true),
      for (final t in b.talimatlar)
        Talimat(t.sira + kayma, t.metin, gecit: t.gecit, uDonus: t.uDonus),
    ],
    uzunluk: a.uzunluk + b.uzunluk + yurume,
    sure: a.sure + b.sure + 30,
    tirmanis: a.tirmanis + b.tirmanis,
    hedefler: b.hedefler,
    istasyonlar: b.istasyonlar,
    etiket: 'Yaya geçidinden',
  );
}

const gecitAnonsu =
    'Dur, bisikletten in ve yaya geçidinden yürüyerek geç';

/// Kaydedilmiş bir rotaya katılmak için: önce başlangıcına git, sonra sürdür.
Rota rotayaEkle(Rota yaklasma, Rota asil) {
  final kayma = yaklasma.cizgi.length;
  return Rota(
    id: asil.id,
    ad: asil.ad,
    cizgi: [...yaklasma.cizgi, ...asil.cizgi],
    talimatlar: [
      ...yaklasma.talimatlar,
      for (final t in asil.talimatlar)
        Talimat(t.sira + kayma, t.metin, gecit: t.gecit, uDonus: t.uDonus),
    ],
    uzunluk: yaklasma.uzunluk + asil.uzunluk,
    sure: yaklasma.sure + asil.sure,
    tirmanis: yaklasma.tirmanis + asil.tirmanis,
    hedefler: asil.hedefler,
    istasyonlar: asil.istasyonlar,
  );
}

/// Yakındaki geçitlerden (önce topluluk, sonra OSM) geçen alternatif.
Future<Rota?> gecitliRota(LatLng bas, List<LatLng> hedefler,
    {double? basYonu}) async {
  final adaylar = <GecitYeri>[];
  try {
    final s = sinirlar([bas], pay: 0.003);
    for (final g in await gecitleriGetir(s)) {
      if (g.rotadaKullanilir && mesafe(bas, g.yer) < 200) {
        adaylar.add(GecitYeri(g.yer, g.yer));
      }
    }
  } catch (_) {}
  try {
    adaylar.addAll(await osmGecitleri(bas));
  } catch (_) {}
  if (adaylar.isEmpty) return null;
  double uzak(GecitYeri g) {
    final x = mesafe(bas, g.a), y = mesafe(bas, g.b);
    return x < y ? x : y;
  }

  adaylar.sort((x, y) => uzak(x).compareTo(uzak(y)));
  Rota? en;
  for (final g in adaylar.take(2)) {
    final yakinA = mesafe(bas, g.a) <= mesafe(bas, g.b);
    final giris = yakinA ? g.a : g.b;
    final cikis = yakinA ? g.b : g.a;
    if (evde(giris) || evde(cikis)) continue;
    try {
      final a = await _hesapla([bas, giris], basYonu: basYonu);
      final b = await _hesapla([cikis, ...hedefler]);
      final r = _birlestir(a, b, cikis, gecitAnonsu);
      if (en == null || r.sure < en.sure) en = r;
    } catch (_) {}
  }
  return en;
}

bool _uDonuslu(Rota r) => r.talimatlar.any((t) => t.uDonus);

/// Rotanın başı gidiş yönünün tersine mi, ya da hemen U dönüşü mü istiyor?
bool _geriGerekiyor(Rota r, double? yonu) {
  if (r.talimatlar
      .any((t) => t.uDonus && cizgiUzunlugu(r.cizgi, 0, t.sira) < 200)) {
    return true;
  }
  return yonu != null && ilkYonFarki(r, yonu) > 135;
}

/// Gidiş yönü ile rotanın ilk 25 metresi arasındaki açı.
double ilkYonFarki(Rota r, double yonu) {
  final c = r.cizgi;
  var i = 1;
  while (i < c.length - 1 && mesafe(c.first, c[i]) < 25) {
    i++;
  }
  return aciFarki(yonu, yon(c.first, c[i])).abs();
}

/// Rota seçeneklerini tercihlere göre hazırlar.
/// [kopruluSor] yalnızca "asla" seçiliyken köprüsüz yol yoksa çağrılır:
/// kural sessizce çiğnenmez.
Future<List<Rota>> planla(
  LatLng bas,
  List<LatLng> hedefler, {
  required Future<bool> Function() kopruluSor,
  double? basYonu,
  int secenekSayisi = 3,
  List<Nokta> istasyonlar = const [],
  bool hizli = false, // sürüş sırasında: yeni rota 10 sn içinde gelmeli
}) async {
  if (hedefler.isEmpty) throw const Hata('Önce bir hedef seç.');
  final evdenCikis = evde(bas);
  final ilk = disariTasi(bas, hedefler.first);
  final noktalar = <LatLng>[];
  for (var i = 0; i < hedefler.length; i++) {
    if (i < hedefler.length - 1) {
      if (!evde(hedefler[i])) noktalar.add(hedefler[i]);
    } else {
      noktalar.add(disariTasi(hedefler[i], ilk));
    }
  }
  final yonu = evdenCikis ? null : basYonu;

  var rotalar = <Rota>[];
  var kopruSorulduVeKabul = false;
  Object? ilkHata;
  for (var i = 0; i < secenekSayisi; i++) {
    try {
      final r = await _hesapla([ilk, ...noktalar], secenek: i, basYonu: yonu);
      if (!rotalar.any((x) => (x.uzunluk - r.uzunluk).abs() < 30)) {
        rotalar.add(r);
      }
    } catch (e) {
      ilkHata ??= e;
      if (i == 0) break;
    }
  }
  if (rotalar.isEmpty) {
    if (depo.kopru == 'asla' && await kopruluSor()) {
      kopruSorulduVeKabul = true;
      rotalar = [
        await _hesapla([ilk, ...noktalar],
            basYonu: yonu, merdivensiz: false)
      ];
    } else {
      throw ilkHata ?? const Hata('Rota bulunamadı.');
    }
  }

  // Köprü ve üst geçit tercihi
  final kopruBak = hizli ? depo.kopru == 'asla' : depo.kopru != 'sorun_degil';
  if (kopruBak && !kopruSorulduVeKabul) {
    List<List<LatLng>>? kopruler;
    try {
      kopruler = await yayaKopruleri(
          sinirlar([for (final r in rotalar) ...r.cizgi]));
    } catch (_) {}
    if (kopruler == null) {
      rotalar = [
        for (final r in rotalar)
          r.kopya(uyarilar: ['Üst geçit kontrolü yapılamadı'])
      ];
    } else {
      final yeni = <Rota>[];
      final koprululer = <Rota>[];
      for (final r in rotalar) {
        final uclar = _kullanilanKopruUclari(r, kopruler);
        if (uclar.isEmpty) {
          yeni.add(r);
          continue;
        }
        Rota? kopruzsuz;
        try {
          final k = await _hesapla([ilk, ...noktalar],
              basYonu: yonu, yasaklar: uclar);
          if (_kullanilanKopruUclari(k, kopruler).isEmpty) kopruzsuz = k;
        } catch (_) {}
        final isaretli = r.kopya(uyarilar: ['Üst geçit veya yaya köprüsü var']);
        if (kopruzsuz != null &&
            (depo.kopru == 'asla' || kopruzsuz.uzunluk <= r.uzunluk * 1.25)) {
          yeni.add(kopruzsuz.kopya(etiket: 'Köprüsüz'));
        } else if (depo.kopru == 'olmasin') {
          yeni.add(isaretli);
        } else {
          koprululer.add(isaretli);
        }
      }
      if (yeni.isEmpty) {
        if (!await kopruluSor()) {
          throw const Hata('Köprüsüz yol bulunamadı.');
        }
        yeni.addAll(koprululer);
      }
      rotalar = yeni;
    }
  }

  // Yaya geçidi tercihi: dönmek veya dolanmak yerine karşıya yürümek
  final gecitBak = depo.gecis == 'gecit' &&
      (!hizli || _geriGerekiyor(rotalar.first, yonu));
  if (gecitBak) {
    final g = await gecitliRota(ilk, noktalar, basYonu: yonu);
    if (g != null) {
      final ana = rotalar.first;
      final dahaIyi = g.sure < ana.sure - 20 ||
          (_uDonuslu(ana) &&
              !_uDonuslu(g) &&
              g.uzunluk < ana.uzunluk + 300);
      if (dahaIyi) rotalar.insert(0, g);
    }
  }

  return [
    for (final r in rotalar)
      r.kopya(istasyonlar: istasyonlar, hedefler: List.of(noktalar))
  ];
}
