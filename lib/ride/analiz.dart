import 'dart:math';

/// Sürüş analizi hesapları. Yalnızca saf Dart: telefonsuz test edilebilir.

const hareketEsigi = 0.8; // m/s (yaklaşık 3 km/sa); altı "duruyor" sayılır
const durusEsigiSn = 20.0; // bundan kısa beklemeler "duraklama" listesine girmez
const _hizTavani = 30.0; // m/s; üstü GPS sıçramasıdır
const _profilAdimi = 5.0; // m
const _yumusatmaYaricapi = 30.0; // m
const _egimPenceresi = 60.0; // m
const _yukseklikEsigi = 4.0; // m; altındaki iniş çıkış GPS gürültüsü sayılır

/// Sürüş sırasında alınan tek ölçüm. Koordinat içermez.
class Ornek {
  const Ornek(this.t, this.mesafe, this.hiz, this.yukseklik,
      {this.kopuk = false});

  final double t; // sürüş süresi (mola hariç), saniye
  final double mesafe; // metre
  final double hiz; // m/s
  final double? yukseklik; // metre
  final bool kopuk; // moladan ya da yeniden açılıştan sonraki ilk ölçüm

  static double _yuvarla(double v) => (v * 10).round() / 10;

  List<num?> toJson() => [
        _yuvarla(t),
        _yuvarla(mesafe),
        (hiz * 100).round() / 100,
        yukseklik == null ? null : _yuvarla(yukseklik!),
        kopuk ? 1 : 0,
      ];

  factory Ornek.fromJson(List j) => Ornek(
        (j[0] as num).toDouble(),
        (j[1] as num).toDouble(),
        (j[2] as num).toDouble(),
        (j[3] as num?)?.toDouble(),
        kopuk: j.length > 4 && j[4] == 1,
      );

  static List<Ornek> liste(dynamic j) =>
      [for (final o in (j as List? ?? const [])) Ornek.fromJson(o as List)];
}

/// Yumuşatılmış yükseklik profilindeki nokta.
class ProfilNoktasi {
  ProfilNoktasi(this.mesafe, this.yukseklik, this.egim, this.kopuk);
  final double mesafe, yukseklik;
  final double egim; // yüzde; artı = yokuş yukarı
  final bool kopuk;
}

class Tirmanis {
  Tirmanis(this.basM, this.bitM, this.kazanc, this.ortEgim, this.enDik);
  final double basM, bitM, kazanc, ortEgim, enDik;
  double get uzunluk => bitM - basM;
}

class Durus {
  Durus(this.mesafe, this.sure);
  final double mesafe; // yolun kaçıncı metresinde
  final double sure; // saniye
}

/// Zaman çizelgesindeki tek renkli dilim.
class Dilim {
  Dilim(this.bas, this.bit, this.hareket);
  final double bas;
  double bit;
  final bool hareket;
}

enum EgimBandi { inis, duz, hafif, orta, dik }

EgimBandi egimBandi(double egim) {
  if (egim < -2) return EgimBandi.inis;
  if (egim < 3) return EgimBandi.duz;
  if (egim < 6) return EgimBandi.hafif;
  if (egim < 10) return EgimBandi.orta;
  return EgimBandi.dik;
}

class SurusAnalizi {
  SurusAnalizi._();

  double hareketSn = 0, durusSn = 0;
  double hareketMesafesi = 0;
  double maxHiz = 0; // m/s
  double toplamTirmanis = 0, toplamInis = 0, enDikYokus = 0;
  final List<Durus> duruslar = [];
  final List<Dilim> dilimler = [];
  final List<ProfilNoktasi> profil = [];
  final List<Tirmanis> tirmanislar = [];
  final Map<EgimBandi, double> bantlar = {
    for (final b in EgimBandi.values) b: 0.0
  };

  double get ortHiz => hareketSn > 0 ? hareketMesafesi / hareketSn : 0;
  double get guncelEgim => profil.isEmpty ? 0 : profil.last.egim;

  factory SurusAnalizi.hesapla(List<Ornek> o) {
    final a = SurusAnalizi._();
    a._zaman(o);
    a._yukseklikler(o);
    return a;
  }

  void _zaman(List<Ornek> o) {
    var durusBasladiM = 0.0, durusBirikimi = 0.0;
    void durusBitti() {
      if (durusBirikimi >= durusEsigiSn) {
        duruslar.add(Durus(durusBasladiM, durusBirikimi));
      }
      durusBirikimi = 0;
    }

    for (var i = 1; i < o.length; i++) {
      final once = o[i - 1], simdi = o[i];
      if (simdi.kopuk) {
        durusBitti();
        continue;
      }
      final dt = simdi.t - once.t;
      if (dt <= 0) continue;
      final yol = max(0.0, simdi.mesafe - once.mesafe);
      // GPS uzun süre sustuysa anlık hıza değil, alınan yola bakılır.
      final hareket = dt <= 15
          ? simdi.hiz >= hareketEsigi
          : yol / dt >= hareketEsigi;
      // Tek ölçümlük sıçrama en yüksek hız sayılmasın.
      final ikili = min(once.hiz, simdi.hiz);
      if (ikili <= _hizTavani) maxHiz = max(maxHiz, ikili);
      hareketMesafesi += yol;
      if (hareket) {
        hareketSn += dt;
        durusBitti();
      } else {
        durusSn += dt;
        if (durusBirikimi == 0) durusBasladiM = once.mesafe;
        durusBirikimi += dt;
      }
      if (dilimler.isNotEmpty &&
          dilimler.last.hareket == hareket &&
          (once.t - dilimler.last.bit).abs() < 0.001) {
        dilimler.last.bit = simdi.t;
      } else {
        dilimler.add(Dilim(once.t, simdi.t, hareket));
      }
    }
    durusBitti();
  }

  void _yukseklikler(List<Ornek> o) {
    // Yalnızca yol alındıkça ölçüm eklenir; dururken oynayan GPS yüksekliği
    // tırmanış sayılmaz. Her mola ayrı bir parçadır.
    final parcalar = <List<Ornek>>[];
    var parca = <Ornek>[];
    var yeniParca = false;
    for (final x in o) {
      if (x.kopuk) yeniParca = true;
      if (x.yukseklik == null) continue;
      if (yeniParca && parca.isNotEmpty) {
        parcalar.add(parca);
        parca = <Ornek>[];
      }
      yeniParca = false;
      if (parca.isEmpty || x.mesafe - parca.last.mesafe >= _profilAdimi) {
        parca.add(x);
      }
    }
    if (parca.isNotEmpty) parcalar.add(parca);
    for (final p in parcalar) {
      _parcaIsle(p);
    }
  }

  void _parcaIsle(List<Ornek> p) {
    final n = p.length;
    // Önce sıçramaları at (ortanca), sonra mesafe üzerinde ortalama al.
    final ortanca = List<double>.generate(n, (i) {
      final k = [
        for (var j = max(0, i - 2); j <= min(n - 1, i + 2); j++)
          p[j].yukseklik!
      ]..sort();
      return k[k.length ~/ 2];
    });
    final h = List<double>.filled(n, 0);
    var sol = 0, sag = 0;
    var toplam = 0.0;
    for (var i = 0; i < n; i++) {
      while (sag < n && p[sag].mesafe - p[i].mesafe <= _yumusatmaYaricapi) {
        toplam += ortanca[sag++];
      }
      while (p[i].mesafe - p[sol].mesafe > _yumusatmaYaricapi) {
        toplam -= ortanca[sol++];
      }
      h[i] = toplam / (sag - sol);
    }

    final egim = List<double>.filled(n, 0);
    var geri = 0;
    for (var i = 0; i < n; i++) {
      while (geri + 1 < i &&
          p[i].mesafe - p[geri + 1].mesafe >= _egimPenceresi) {
        geri++;
      }
      final d = p[i].mesafe - p[geri].mesafe;
      if (d >= 40) {
        egim[i] = ((h[i] - h[geri]) / d * 100).clamp(-35.0, 35.0).toDouble();
      }
      profil.add(ProfilNoktasi(p[i].mesafe, h[i], egim[i], i == 0));
      if (i > 0) {
        final bant = egimBandi(egim[i]);
        bantlar[bant] = bantlar[bant]! + (p[i].mesafe - p[i - 1].mesafe);
        enDikYokus = max(enDikYokus, egim[i]);
      }
    }

    var dayanak = h.first;
    for (final y in h) {
      if (y - dayanak >= _yukseklikEsigi) {
        toplamTirmanis += y - dayanak;
        dayanak = y;
      } else if (dayanak - y >= _yukseklikEsigi) {
        toplamInis += dayanak - y;
        dayanak = y;
      }
    }

    _tirmanislariBul(p, h, egim);
  }

  /// En az 100 m uzunluk, 10 m yükseliş ve ortalama %3 eğimli yokuşlar.
  void _tirmanislariBul(List<Ornek> p, List<double> h, List<double> egim) {
    var bas = 0, tepe = 0;
    void kapat() {
      var b = bas;
      // Yokuş öncesindeki düzlüğü kırp.
      while (b < tepe) {
        var j = b + 1;
        while (j < tepe && p[j].mesafe - p[b].mesafe < 30) {
          j++;
        }
        final d = p[j].mesafe - p[b].mesafe;
        if (d <= 0 || (h[j] - h[b]) / d >= 0.015) break;
        b++;
      }
      final uzunluk = p[tepe].mesafe - p[b].mesafe;
      final kazanc = h[tepe] - h[b];
      if (uzunluk >= 100 && kazanc >= 10 && kazanc / uzunluk >= 0.03) {
        var dik = kazanc / uzunluk * 100;
        for (var i = b; i <= tepe; i++) {
          if (p[i].mesafe - p[b].mesafe >= _egimPenceresi) {
            dik = max(dik, egim[i]);
          }
        }
        tirmanislar.add(Tirmanis(p[b].mesafe, p[tepe].mesafe, kazanc,
            kazanc / uzunluk * 100, dik));
      }
    }

    for (var i = 1; i < h.length; i++) {
      if (h[i] > h[tepe]) {
        tepe = i;
      } else if (h[tepe] - h[i] > 5 || p[i].mesafe - p[tepe].mesafe > 200) {
        kapat();
        bas = i;
        tepe = i;
      }
      if (h[i] <= h[bas]) {
        // Henüz yükselmeye başlamadı.
        if (tepe == bas) {
          bas = i;
          tepe = i;
        }
      }
    }
    kapat();
  }
}
