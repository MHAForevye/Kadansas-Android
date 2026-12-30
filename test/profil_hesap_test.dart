import 'package:flutter_test/flutter_test.dart';
import 'package:kadansas/profil/hesap.dart';

SurusOzeti _s(String id, DateTime t, double m, {double sure = 3600}) =>
    SurusOzeti(id: id, ad: 'Deneme', tarih: t, mesafe: m, sureSn: sure);

void main() {
  final simdi = DateTime(2026, 12, 30, 12);
  final surusler = [
    _s('b', DateTime(2026, 12, 30, 9), 12000),
    _s('a', DateTime(2026, 12, 28, 9), 3000),
  ];

  test('toplamlar sürüşlerden hesaplanır', () {
    final t = Toplam.hesapla(surusler);
    expect(t.sayi, 2);
    expect(t.mesafe, 15000);
  });

  test('grafik boş günleri sıfır bırakır', () {
    final s = seri(surusler, Aralik.gun7, Metrik.mesafe, simdi);
    expect(s.length, 7);
    expect(s.last.deger, 12);
    expect(s[5].deger, 0);
    expect(s[4].deger, 3);
    expect(seri(surusler, Aralik.ay12, Metrik.surus, simdi).last.deger, 2);
  });

  test('başarı ancak hedefe ulaşınca kazanılır', () {
    final b = {for (final x in basarilar(surusler)) x.id: x};
    expect(b['ilk']!.kazanildi, DateTime(2026, 12, 28, 9));
    expect(b['km10']!.kazanildi, DateTime(2026, 12, 30, 9));
    expect(b['km100']!.tamam, isFalse);
  });

  test('ölçüm örneği olmayan kayıtta ortalama hız süreden bulunur', () {
    final o = ozetle({
      'id': 'x',
      'baslangic': '2026-12-30T09:00:00',
      'mesafe': 3600,
      'sure_s': 720,
    })!;
    expect(o.ortHiz, 5);
    expect(o.maxHiz, 0);
  });

  test('kullanıcı adı kuralı', () {
    expect(kullaniciAdiHatasi(''), isNull);
    expect(kullaniciAdiHatasi('pedal_35'), isNull);
    expect(kullaniciAdiHatasi('ab'), isNotNull);
    expect(kullaniciAdiHatasi('Boşluk var'), isNotNull);
  });
}
