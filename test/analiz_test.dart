import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kadansas/core/metin.dart';
import 'package:kadansas/ride/analiz.dart';

/// 2 saniyede bir ölçüm üretir. [egim] yüzdedir.
void surus(List<Ornek> o, int adet, double hiz,
    {double egim = 0, double gurultu = 0, bool kopuk = false}) {
  final r = Random(7);
  var t = o.isEmpty ? 0.0 : o.last.t;
  var m = o.isEmpty ? 0.0 : o.last.mesafe;
  var h = o.isEmpty ? 900.0 : o.last.yukseklik!;
  for (var i = 0; i < adet; i++) {
    t += 2;
    m += hiz * 2;
    h += hiz * 2 * egim / 100;
    o.add(Ornek(t, m, hiz, h, kopuk: kopuk && i == 0));
  }
  if (gurultu > 0) {
    for (var i = o.length - adet; i < o.length; i++) {
      final x = o[i];
      o[i] = Ornek(x.t, x.mesafe, x.hiz,
          x.yukseklik! + (r.nextDouble() - 0.5) * gurultu,
          kopuk: x.kopuk);
    }
  }
}

void main() {
  test('Gürültülü düz yol tırmanış sayılmaz', () {
    final o = <Ornek>[];
    surus(o, 500, 5, gurultu: 8);
    final a = SurusAnalizi.hesapla(o);
    expect(a.toplamTirmanis, lessThan(12));
    expect(a.tirmanislar, isEmpty);
  });

  test('Yüzde 6 yokuş: yükseliş, eğim ve tek tırmanış bulunur', () {
    final o = <Ornek>[];
    surus(o, 50, 5); // 500 m düz
    surus(o, 100, 5, egim: 6, gurultu: 3); // 1 km yokuş
    surus(o, 50, 5); // 500 m düz
    final a = SurusAnalizi.hesapla(o);
    expect(a.toplamTirmanis, closeTo(60, 8));
    expect(a.tirmanislar.length, 1);
    expect(a.tirmanislar.single.ortEgim, closeTo(6, 1));
    expect(a.tirmanislar.single.uzunluk, closeTo(1000, 150));
  });

  test('İki yokuş arasında iniş varsa iki ayrı tırmanış olur', () {
    final o = <Ornek>[];
    surus(o, 60, 5, egim: 5);
    surus(o, 60, 5, egim: -5);
    surus(o, 60, 5, egim: 8);
    final a = SurusAnalizi.hesapla(o);
    expect(a.tirmanislar.length, 2);
    expect(a.toplamInis, closeTo(30, 8));
  });

  test('Duruş süresi ve sayısı; dururken yükseklik oynaması sayılmaz', () {
    final o = <Ornek>[];
    surus(o, 60, 5);
    var t = o.last.t;
    for (var i = 0; i < 30; i++) {
      t += 2;
      o.add(Ornek(t, o.last.mesafe, 0, 900.0 + (i.isEven ? 10 : -10)));
    }
    surus(o, 60, 5);
    final a = SurusAnalizi.hesapla(o);
    expect(a.durusSn, closeTo(60, 0.1));
    expect(a.duruslar.length, 1);
    expect(a.duruslar.single.sure, closeTo(60, 0.1));
    expect(a.duruslar.single.mesafe, closeTo(600, 1));
    expect(a.hareketSn, closeTo(238, 0.1));
    expect(a.maxHiz, 5);
    expect(a.toplamTirmanis, lessThan(1));
  });

  test('Mola sırasında alınan yol ve yükseklik farkı hesaba katılmaz', () {
    final o = <Ornek>[];
    surus(o, 50, 5);
    final son = o.last;
    o.add(Ornek(son.t + 1, son.mesafe + 3000, 5, 1100, kopuk: true));
    surus(o, 50, 5);
    final a = SurusAnalizi.hesapla(o);
    expect(a.hareketMesafesi, closeTo(990, 1));
    expect(a.toplamTirmanis, lessThan(1));
  });

  test('Tek GPS sıçraması en yüksek hızı bozmaz; JSON dönüşümü korunur', () {
    final o = <Ornek>[];
    surus(o, 20, 4);
    o.add(Ornek(o.last.t + 2, o.last.mesafe + 8, 25, null));
    o.add(Ornek(o.last.t + 2, o.last.mesafe + 8, 4, 900));
    final a = SurusAnalizi.hesapla(o);
    expect(a.maxHiz, 4);
    final k = Ornek.liste([for (final x in o) x.toJson()]);
    expect(k.length, o.length);
    expect(k[20].yukseklik, isNull);
  });

  test('Boş ve tek ölçümlü sürüş çökmez', () {
    expect(SurusAnalizi.hesapla(const []).ortHiz, 0);
    expect(
        SurusAnalizi.hesapla(const [Ornek(1, 0, 0, 900)]).tirmanislar, isEmpty);
  });

  test('Kayıtlı nokta araması Türkçe harfleri tanır', () {
    expect(eslesir('İstasyon Çeşmesi', 'istasyon cesme'), isTrue);
    expect(eslesir('IŞIKLAR Parkı', 'ışıklar'), isTrue);
    expect(eslesir('Annemin evi', 'okul'), isFalse);
    expect(eslesir('Annemin evi', '  '), isFalse);
  });
}
