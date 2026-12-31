import 'dart:math';

import '../core/tema.dart';
import '../ride/analiz.dart';

/// Profilde kullanılan tek sürüş özeti. Değerler yalnızca kayıtlı sürüşten gelir.
class SurusOzeti {
  const SurusOzeti({
    required this.id,
    required this.ad,
    required this.tarih,
    required this.mesafe,
    required this.sureSn,
    this.ortHiz = 0,
    this.maxHiz = 0,
    this.tirmanis = 0,
    this.kesintisizSn = 0,
    this.bantSn = 0,
    this.iz = const [],
  });

  final String id, ad;
  final DateTime tarih;
  final double mesafe; // m
  final double sureSn; // mola hariç
  final double ortHiz; // m/s, hareket süresine göre
  final double maxHiz; // m/s, GPS sıçramaları elenmiş
  final double tirmanis; // m
  final double kesintisizSn; // durmadan en uzun hareket
  final double bantSn; // en yüksek hızın 5 km/sa altına kadar olan bantta süre
  final List<List<double>> iz; // [enlem, boylam]
}

const hizBandiKmsa = 5.0;

/// En yüksek hız ile [hizBandiKmsa] altı arasında geçen toplam süre (sn).
double hizBandiSuresi(List<Ornek> o, double tepe) {
  if (tepe <= 0) return 0;
  final alt = tepe - hizBandiKmsa / 3.6;
  var toplam = 0.0;
  for (var i = 1; i < o.length; i++) {
    final once = o[i - 1], simdi = o[i];
    if (simdi.kopuk) continue;
    final dt = simdi.t - once.t;
    if (dt <= 0 || dt > 15) continue;
    final hiz = min(once.hiz, simdi.hiz);
    if (hiz >= alt && hiz <= tepe) toplam += dt;
  }
  return toplam;
}

SurusOzeti? ozetle(Map<String, dynamic> k) {
  final id = '${k['id'] ?? ''}';
  final tarih = DateTime.tryParse('${k['baslangic'] ?? ''}');
  if (id.isEmpty || tarih == null) return null;
  final mesafeM = (k['mesafe'] as num?)?.toDouble() ?? 0;
  final sure = (k['sure_s'] as num?)?.toDouble() ?? 0;
  var ornekler = const <Ornek>[];
  try {
    ornekler = Ornek.liste(k['ornekler']);
  } catch (_) {} // bozuk analiz verisi sürüşü gizlemesin
  final a = SurusAnalizi.hesapla(ornekler);
  var kesintisiz = 0.0;
  for (final d in a.dilimler) {
    if (d.hareket) kesintisiz = max(kesintisiz, d.bit - d.bas);
  }
  final iz = <List<double>>[];
  try {
    final ham = k['iz'] as List? ?? const [];
    final adim = max(1, (ham.length / 80).ceil());
    void ekle(int i) {
      final p = ham[i] as List;
      iz.add([(p[0] as num).toDouble(), (p[1] as num).toDouble()]);
    }

    for (var i = 0; i < ham.length; i += adim) {
      ekle(i);
    }
    if (ham.length > 1) ekle(ham.length - 1);
  } catch (_) {
    iz.clear();
  }
  return SurusOzeti(
    id: id,
    ad: '${k['rota_adi'] ?? 'Serbest sürüş'}',
    tarih: tarih.toLocal(),
    mesafe: mesafeM,
    sureSn: sure,
    ortHiz: a.ortHiz > 0 ? a.ortHiz : (sure > 0 ? mesafeM / sure : 0.0),
    maxHiz: a.maxHiz,
    tirmanis: a.toplamTirmanis,
    kesintisizSn: kesintisiz,
    bantSn: hizBandiSuresi(ornekler, a.maxHiz),
    iz: iz,
  );
}

class Toplam {
  const Toplam(this.sayi, this.mesafe, this.maxHiz, this.tirmanis);
  final int sayi;
  final double mesafe, maxHiz, tirmanis;

  factory Toplam.hesapla(List<SurusOzeti> l) {
    var m = 0.0, h = 0.0, t = 0.0;
    for (final s in l) {
      m += s.mesafe;
      h = max(h, s.maxHiz);
      t += s.tirmanis;
    }
    return Toplam(l.length, m, h, t);
  }
}

// ---- grafik ----
enum Aralik { gun7, gun30, ay12 }

enum Metrik { mesafe, sure, surus, hiz }

class SeriNoktasi {
  const SeriNoktasi(this.tarih, this.deger);
  final DateTime tarih;
  final double deger; // km, dakika, adet ya da km/sa
}

List<SeriNoktasi> seri(
    List<SurusOzeti> l, Aralik aralik, Metrik metrik, DateTime simdi) {
  final aylik = aralik == Aralik.ay12;
  final adet = switch (aralik) {
    Aralik.gun7 => 7,
    Aralik.gun30 => 30,
    Aralik.ay12 => 12,
  };
  final sonuc = <SeriNoktasi>[];
  for (var i = adet - 1; i >= 0; i--) {
    final gun = aylik
        ? DateTime(simdi.year, simdi.month - i, 1)
        : DateTime(simdi.year, simdi.month, simdi.day - i);
    var m = 0.0, sure = 0.0, hareket = 0.0;
    var sayi = 0;
    for (final s in l) {
      final t = s.tarih;
      final ayni = t.year == gun.year &&
          t.month == gun.month &&
          (aylik || t.day == gun.day);
      if (!ayni) continue;
      m += s.mesafe;
      sure += s.sureSn;
      if (s.ortHiz > 0) hareket += s.mesafe / s.ortHiz;
      sayi++;
    }
    sonuc.add(SeriNoktasi(
        gun,
        switch (metrik) {
          Metrik.mesafe => m / 1000,
          Metrik.sure => sure / 60,
          Metrik.surus => sayi.toDouble(),
          Metrik.hiz => hareket > 0 ? m / hareket * 3.6 : 0.0,
        }));
  }
  return sonuc;
}

// ---- başarılar ----
enum _Olcu { sayi, toplamMesafe, tekMesafe, toplamTirmanis, toplamSure, gun }

class Basari {
  const Basari(this.id, this.ad, this.aciklama, this.kategori, this.ikon,
      this.oran, this.kazanildi);
  final String id, ad, aciklama, kategori, ikon;
  final double oran; // 0..1
  final DateTime? kazanildi;
  bool get tamam => kazanildi != null;
}

const basariKategorileri = [
  'Mesafe',
  'Sürüş sayısı',
  'Tırmanış',
  'Süre',
  'Özel günler'
];

const _tanimlar = <(String, String, String, String, String, _Olcu, double)>[
  ('km10', 'İlk 10 km', 'Toplam 10 km yol al.', 'Mesafe', 'mesafe', _Olcu.toplamMesafe, 10000),
  ('km100', 'İlk 100 km', 'Toplam 100 km yol al.', 'Mesafe', 'mesafe', _Olcu.toplamMesafe, 100000),
  ('km500', '500 km', 'Toplam 500 km yol al.', 'Mesafe', 'mesafe', _Olcu.toplamMesafe, 500000),
  ('uzun30', 'Uzun sürüş', 'Tek sürüşte 30 km yap.', 'Mesafe', 'rota', _Olcu.tekMesafe, 30000),
  ('uzun100', 'Yüzlük', 'Tek sürüşte 100 km yap.', 'Mesafe', 'rota', _Olcu.tekMesafe, 100000),
  ('ilk', 'İlk sürüş', 'İlk sürüşünü tamamla.', 'Sürüş sayısı', 'bisiklet', _Olcu.sayi, 1),
  ('surus10', '10 sürüş', '10 sürüş tamamla.', 'Sürüş sayısı', 'bisiklet', _Olcu.sayi, 10),
  ('surus50', '50 sürüş', '50 sürüş tamamla.', 'Sürüş sayısı', 'bisiklet', _Olcu.sayi, 50),
  ('tirmanis100', 'İlk yokuş', 'Toplam 100 m tırman.', 'Tırmanış', 'dag', _Olcu.toplamTirmanis, 100),
  ('tirmanis1000', '1.000 m tırmanış', 'Toplam 1.000 m tırman.', 'Tırmanış', 'dag', _Olcu.toplamTirmanis, 1000),
  ('tirmanis5000', '5.000 m tırmanış', 'Toplam 5.000 m tırman.', 'Tırmanış', 'dag', _Olcu.toplamTirmanis, 5000),
  ('saat10', '10 saat', 'Toplam 10 saat sür.', 'Süre', 'sure', _Olcu.toplamSure, 36000),
  ('saat50', '50 saat', 'Toplam 50 saat sür.', 'Süre', 'sure', _Olcu.toplamSure, 180000),
  ('yilbasi', 'Yılın ilk günü', '1 Ocak günü sür.', 'Özel günler', 'ozel', _Olcu.gun, 101),
  ('cumhuriyet', 'Cumhuriyet sürüşü', '29 Ekim günü sür.', 'Özel günler', 'ozel', _Olcu.gun, 1029),
];

List<Basari> basarilar(List<SurusOzeti> surusler) {
  final sirali = [...surusler]..sort((a, b) => a.tarih.compareTo(b.tarih));
  return [
    for (final (id, ad, aciklama, kategori, ikon, olcu, hedef) in _tanimlar)
      () {
        var deger = 0.0;
        var sayi = 0;
        DateTime? tarih;
        for (final s in sirali) {
          sayi++;
          switch (olcu) {
            case _Olcu.sayi:
              deger = sayi.toDouble();
            case _Olcu.toplamMesafe:
              deger += s.mesafe;
            case _Olcu.tekMesafe:
              deger = max(deger, s.mesafe);
            case _Olcu.toplamTirmanis:
              deger += s.tirmanis;
            case _Olcu.toplamSure:
              deger += s.sureSn;
            case _Olcu.gun:
              if (s.tarih.month * 100 + s.tarih.day == hedef) deger = hedef;
          }
          if (deger >= hedef) {
            tarih = s.tarih;
            break;
          }
        }
        final oran = tarih != null
            ? 1.0
            : (olcu == _Olcu.gun ? 0.0 : (deger / hedef).clamp(0.0, 1.0).toDouble());
        return Basari(id, ad, aciklama, kategori, ikon, oran, tarih);
      }(),
  ];
}

// ---- rekorlar ----
class Rekor {
  const Rekor(this.ad, this.deger, this.aciklama, this.surus);
  final String ad, deger, aciklama;
  final SurusOzeti? surus;
}

SurusOzeti? _enBuyuk(List<SurusOzeti> l, double Function(SurusOzeti) olc) {
  SurusOzeti? en;
  for (final s in l) {
    if (olc(s) > 0 && (en == null || olc(s) > olc(en))) en = s;
  }
  return en;
}

List<Rekor> rekorlar(List<SurusOzeti> l) {
  Rekor r(String ad, double Function(SurusOzeti) olc,
      String Function(SurusOzeti) yaz, String aciklama,
      [List<SurusOzeti>? kume]) {
    final s = _enBuyuk(kume ?? l, olc);
    return Rekor(ad, s == null ? '—' : yaz(s), aciklama, s);
  }

  return [
    r('En yüksek hız', (s) => s.maxHiz, (s) => hizYazisi(s.maxHiz),
        'Art arda iki GPS ölçümüyle doğrulanır; 108 km/sa üstü sıçrama sayılır.'),
    r('Tepe hız bandında süre', (s) => s.maxHiz, (s) => saniyeYazisi(s.bantSn),
        'En yüksek hız rekorunun kırıldığı sürüşte, o hız ile ${hizBandiKmsa.round()} km/sa altı arasında geçen toplam süre.'),
    r('En uzun sürüş', (s) => s.mesafe, (s) => mesafeYazisi(s.mesafe),
        'Tek sürüşte en uzun mesafe.'),
    r('En uzun süre', (s) => s.sureSn, (s) => sureYazisi(s.sureSn),
        'Tek sürüşte en uzun süre (mola hariç).'),
    r('En fazla tırmanış', (s) => s.tirmanis, (s) => '${s.tirmanis.round()} m',
        'Tek sürüşte toplam yükseliş; küçük GPS oynamaları sayılmaz.'),
    r('En yüksek ortalama hız', (s) => s.ortHiz, (s) => hizYazisi(s.ortHiz),
        'En az 1 km süren sürüşlerde, hareket süresine göre.',
        [for (final s in l) if (s.mesafe >= 1000) s]),
    r('Kesintisiz sürüş', (s) => s.kesintisizSn,
        (s) => saniyeYazisi(s.kesintisizSn), 'Hiç durmadan en uzun hareket süresi.'),
  ];
}

// ---- yazılar ----
String hizYazisi(double ms) => ms <= 0
    ? '—'
    : '${(ms * 3.6).toStringAsFixed(1).replaceAll('.', ',')} km/sa';

String saniyeYazisi(double sn) {
  if (sn <= 0) return '—';
  final s = sn.round();
  if (s < 60) return '$s sn';
  if (s < 3600) return '${s ~/ 60} dk ${s % 60} sn';
  return sureYazisi(sn);
}

const _aylar = [
  'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz',
  'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'
];

String ayAdi(int ay) => _aylar[ay - 1];

String tarihYazisi(DateTime t, {DateTime? simdi}) {
  final n = simdi ?? DateTime.now();
  final bugun = DateTime(n.year, n.month, n.day);
  final gun = DateTime(t.year, t.month, t.day);
  if (gun == bugun) return 'Bugün';
  if (gun == DateTime(n.year, n.month, n.day - 1)) return 'Dün';
  return '${t.day} ${ayAdi(t.month)} ${t.year}';
}

// ---- profil çerçeveleri ----
class Cerceve {
  const Cerceve(this.id, this.ad, this.gorsel, this.kosul, this.gerekenMesafe,
      {this.hediye = false, this.rozet = false});
  final String id, ad, kosul;
  final bool hediye; // özel günde kazanılır, sonra kalıcıdır
  final bool rozet; // çerçeve yerine köşede küçük rozet
  final String? gorsel;
  final double gerekenMesafe; // toplam metre
  bool acik(double toplamMesafe, {bool alindi = false}) =>
      hediye ? alindi : toplamMesafe >= gerekenMesafe;
}

const cerceveler = [
  Cerceve('yok', 'Çerçevesiz', null, 'Sade görünüm', 0),
  Cerceve('yol', 'Yol', 'assets/hediyeler/starter_profile_frame_01.png',
      'Herkese açık', 0),
  Cerceve('ramazan', 'Ramazan', 'assets/hediyeler/free_ramazan_frame_01.png',
      'Ramazan hediyesi: Ramazan ayında uygulamayı aç', 0,
      hediye: true),
  Cerceve('yilbasi', 'Yılbaşı', 'assets/hediyeler/free_newyear_badge_01.png',
      'Yılbaşı hediyesi: 31 Aralık – 2 Ocak arasında uygulamayı aç', 0,
      hediye: true, rozet: true),
  Cerceve('karbon', 'Karbon', 'assets/hediyeler/middle_profile_frame_01.png',
      'Toplam 100 km ile açılır', 100000),
  Cerceve('obsidyen', 'Obsidyen',
      'assets/hediyeler/large_obsidian_frame_01.png',
      'Toplam 500 km ile açılır', 500000),
];

Cerceve cerceveBul(String id) =>
    cerceveler.firstWhere((c) => c.id == id, orElse: () => cerceveler.first);

// ---- profil alanı kuralları (sunucudaki kısıtlarla aynı) ----
String? takmaAdHatasi(String v) {
  final s = v.trim();
  if (s.isEmpty) return 'Takma ad boş olamaz.';
  if (s.length > 30) return 'Takma ad en fazla 30 karakter olabilir.';
  return null;
}

/// Boş kullanıcı adı "henüz seçilmedi" demektir.
String? kullaniciAdiHatasi(String v) {
  if (v.isEmpty) return null;
  return RegExp(r'^[a-z0-9_.]{3,20}$').hasMatch(v)
      ? null
      : 'Kullanıcı adı 3–20 karakter olmalı: küçük harf (a–z), rakam, nokta ya da alt çizgi.';
}

String? biyografiHatasi(String v) =>
    v.length > 160 ? 'Biyografi en fazla 160 karakter olabilir.' : null;
