import 'package:flutter_test/flutter_test.dart';
import 'package:kadansas/destek/model.dart';

Map<String, dynamic> _h(String id, String kategori, String katman, {bool etkin = false}) =>
    {'id': id, 'ad': id, 'kategori': kategori, 'katman': katman, 'gorsel': 'asset:$id', 'etkin': etkin};

Map<String, dynamic> _durum({bool yas = false, bool acil = false}) => {
      'yas': yas,
      'acil': acil,
      'odeme_acik': true,
      'destek_acik': true,
      'etkinlik': {'id': 'e', 'ad': 'Yılbaşı', 'destek': true},
      'paketler': [
        {'id': 'middle', 'ad': 'Orta', 'fiyat_kurus': 5000, 'hediyeler': []}
      ],
      'secim_bekleyen': [
        {'id': 's', 'paket_ad': 'Orta', 'hediyeler': []}
      ],
    };

void main() {
  final gun = DateTime.utc(2027, 1, 1, 9);

  test('10 Kasım İstanbul saatine göre belirlenir', () {
    expect(onKasim(DateTime.utc(2027, 11, 9, 21)), isTrue); // İstanbul 10 Kasım 00:00
    expect(onKasim(DateTime.utc(2027, 11, 9, 20, 59)), isFalse);
    expect(onKasim(DateTime.utc(2027, 11, 10, 21)), isFalse);
  });

  test('yas ve acil kapatmada paket ve duyuru yok, ödenmiş seçim kalır', () {
    expect(DestekDurumu.fromJson(_durum(), simdi: gun).destekAcik, isTrue);
    for (final d in [
      DestekDurumu.fromJson(_durum(yas: true), simdi: gun),
      DestekDurumu.fromJson(_durum(acil: true), simdi: gun),
      DestekDurumu.fromJson(_durum(), simdi: DateTime.utc(2027, 11, 10, 9)),
    ]) {
      expect(d.destekAcik, isFalse);
      expect(d.etkinlik, isNull);
      expect(d.secimBekleyen, hasLength(1));
    }
  });

  test('İstanbul tarih yazımı gidip gelir, geçersiz tarih reddedilir', () {
    final iso = istanbuldanIso('31.12.2026 00:05')!;
    expect(iso, '2026-12-31T00:05:00+03:00');
    expect(isodanIstanbul(iso), '31.12.2026 00:05');
    expect(istanbuldanIso('31.02.2027 10:00'), isNull);
    expect(istanbuldanIso('1.1.2027 24:00'), isNull);
  });

  test('ücretsiz hediyeler ayrı bölümde', () {
    final l = hediyeListe([
      _h('a', 'profile_badge', 'starter'),
      _h('b', 'profile_badge', 'free'),
    ]);
    expect(bolumHediyeleri(l, 'Rozetler').map((h) => h.id), ['a']);
    expect(bolumHediyeleri(l, ucretsizBolumu).map((h) => h.id), ['b']);
  });

  test('fiyat yazımı, renk ve önbellek dönüşümü', () {
    expect(tlYazisi(5000), '50 TL');
    expect(tlYazisi(2550), '25,50 TL');
    expect(renkOku('#FFE9A6'), 0xFFFFE9A6);
    final h = Hediye.fromJson({..._h('a', 'profile_title', 'large', etkin: true), 'yazi_rengi': '#000102'});
    final k = Hediye.fromJson(h.toJson());
    expect(k.yaziRengi, 0xFF000102);
    expect(etkinOlan([k], 'profile_title')?.id, 'a');
  });
}
