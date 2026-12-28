/// Destek sisteminin saf veri sınıfları ve kuralları (Flutter'a bağlı değil, test edilir).
library;

class Hediye {
  Hediye.fromJson(Map j)
      : id = '${j['id']}',
        ad = '${j['ad'] ?? ''}',
        aciklama = '${j['aciklama'] ?? ''}',
        kategori = '${j['kategori'] ?? ''}',
        katman = '${j['katman'] ?? ''}',
        gorsel = '${j['gorsel'] ?? ''}',
        ekran = '${j['ekran'] ?? ''}',
        yaziRengi = renkOku('${j['yazi_rengi'] ?? ''}'),
        etkin = j['etkin'] == true,
        vitrinde = j['vitrinde'] == true,
        sahip = j['sahip'] == true;

  final String id, ad, aciklama, kategori, katman, gorsel, ekran;
  final int yaziRengi;
  final bool etkin, vitrinde, sahip;

  bool get ucretsiz => katman == 'free';

  Map<String, dynamic> toJson() => {
        'id': id, 'ad': ad, 'aciklama': aciklama, 'kategori': kategori,
        'katman': katman, 'gorsel': gorsel, 'ekran': ekran,
        'yazi_rengi': '#${(yaziRengi & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        'etkin': etkin, 'vitrinde': vitrinde,
      };
}

int renkOku(String s) {
  final n = s.length == 7 ? int.tryParse(s.substring(1), radix: 16) : null;
  return 0xFF000000 | (n ?? 0x171717);
}

List<Hediye> hediyeListe(Object? l) =>
    [for (final e in (l as List? ?? const [])) Hediye.fromJson(e as Map)];

class Paket {
  Paket.fromJson(Map j)
      : id = '${j['id']}',
        ad = '${j['ad']}',
        aciklama = '${j['aciklama'] ?? ''}',
        fiyatKurus = (j['fiyat_kurus'] as num).toInt(),
        fiyatOnayli = j['fiyat_onayli'] == true,
        alinabilir = j['alinabilir'] == true,
        hediyeler = hediyeListe(j['hediyeler']);
  final String id, ad, aciklama;
  final int fiyatKurus;
  final bool fiyatOnayli, alinabilir;
  final List<Hediye> hediyeler;
}

class Etkinlik {
  Etkinlik.fromJson(Map j)
      : id = '${j['id']}',
        ad = '${j['ad']}',
        aciklama = '${j['aciklama'] ?? ''}',
        gorsel = j['gorsel'] as String?,
        destek = j['destek'] == true,
        ucretsiz = j['ucretsiz'] == true;
  final String id, ad, aciklama;
  final String? gorsel;
  final bool destek, ucretsiz;
}

class UcretsizHediye {
  UcretsizHediye.fromJson(Map j)
      : hediye = Hediye.fromJson(j),
        etkinlikId = '${j['etkinlik_id']}',
        etkinlikAd = '${j['etkinlik_ad']}',
        alindi = j['alindi'] == true;
  final Hediye hediye;
  final String etkinlikId, etkinlikAd;
  final bool alindi;
}

class BekleyenSecim {
  BekleyenSecim.fromJson(Map j)
      : id = '${j['id']}',
        paketAd = '${j['paket_ad']}',
        hediyeler = hediyeListe(j['hediyeler']);
  final String id, paketAd;
  final List<Hediye> hediyeler;
}

class Islem {
  Islem.fromJson(Map j)
      : paketAd = '${j['paket_ad']}',
        tutarKurus = (j['tutar_kurus'] as num).toInt(),
        durum = '${j['durum']}',
        tarih = DateTime.tryParse('${j['tarih']}');
  final String paketAd, durum;
  final int tutarKurus;
  final DateTime? tarih;
}

/// Sunucudan gelen anlık durum. Etkinlik ve paketler telefonda saklanmaz:
/// kapatılan bir etkinlik eski önbellekten tekrar görünmesin.
class DestekDurumu {
  const DestekDurumu({
    this.odemeAcik = false,
    this.yonetici = false,
    this.etkinlik,
    this.paketler = const [],
    this.ucretsiz = const [],
    this.secimBekleyen = const [],
    this.islemler = const [],
  });

  factory DestekDurumu.fromJson(Map j, {DateTime? simdi}) {
    final yas = j['yas'] == true || onKasim(simdi ?? DateTime.now());
    final kapali = yas || j['acil'] == true;
    final e = j['etkinlik'];
    return DestekDurumu(
      odemeAcik: j['odeme_acik'] == true,
      yonetici: j['yonetici'] == true,
      etkinlik: kapali || e is! Map ? null : Etkinlik.fromJson(e),
      paketler: kapali || j['destek_acik'] != true
          ? const []
          : [for (final p in j['paketler'] as List? ?? const []) Paket.fromJson(p as Map)],
      ucretsiz: yas
          ? const []
          : [for (final u in j['ucretsiz'] as List? ?? const []) UcretsizHediye.fromJson(u as Map)],
      secimBekleyen: [for (final s in j['secim_bekleyen'] as List? ?? const []) BekleyenSecim.fromJson(s as Map)],
      islemler: [for (final i in j['islemler'] as List? ?? const []) Islem.fromJson(i as Map)],
    );
  }

  final bool odemeAcik, yonetici;
  final Etkinlik? etkinlik;
  final List<Paket> paketler;
  final List<UcretsizHediye> ucretsiz;
  final List<BekleyenSecim> secimBekleyen;
  final List<Islem> islemler;

  bool get destekAcik => paketler.isNotEmpty;
}

/// Türkiye saati yıl boyu UTC+3'tür.
DateTime istanbulSaati(DateTime t) => t.toUtc().add(const Duration(hours: 3));

/// 10 Kasım: sunucudan bağımsız, uygulamada da kapalı.
bool onKasim(DateTime t) {
  final i = istanbulSaati(t);
  return i.month == 11 && i.day == 10;
}

String tlYazisi(int kurus) => kurus % 100 == 0
    ? '${kurus ~/ 100} TL'
    : '${(kurus / 100).toStringAsFixed(2).replaceAll('.', ',')} TL';

/// '31.12.2026 09:30' (İstanbul) -> '2026-12-31T09:30:00+03:00'. Geçersizse null.
String? istanbuldanIso(String s) {
  final m = RegExp(r'^\s*(\d{1,2})\.(\d{1,2})\.(\d{4})\s+(\d{1,2}):(\d{2})\s*$').firstMatch(s);
  if (m == null) return null;
  final v = [for (var i = 1; i <= 5; i++) int.parse(m.group(i)!)];
  final t = DateTime.utc(v[2], v[1], v[0], v[3], v[4]);
  if (t.day != v[0] || t.month != v[1] || v[3] > 23 || v[4] > 59) return null;
  return '${_iki(v[2])}-${_iki(v[1])}-${_iki(v[0])}T${_iki(v[3])}:${_iki(v[4])}:00+03:00';
}

String isodanIstanbul(String? iso) {
  final t = DateTime.tryParse(iso ?? '');
  if (t == null) return '';
  final i = istanbulSaati(t);
  return '${_iki(i.day)}.${_iki(i.month)}.${i.year} ${_iki(i.hour)}:${_iki(i.minute)}';
}

String _iki(int n) => n.toString().padLeft(2, '0');

const koleksiyonBolumleri = <String, List<String>>{
  'Profil süsleri': ['profile_frame', 'profile_card_theme', 'profile_banner', 'profile_signature', 'profile_plate', 'collection_display'],
  'Rozetler': ['profile_badge'],
  'Unvanlar': ['profile_title'],
  'Rota ve sürüş tasarımları': ['route_share_template', 'ride_summary_theme', 'route_stamp'],
  'Albüm ve grup tasarımları': ['album_cover', 'group_emblem', 'group_cover'],
};
const ucretsizBolumu = 'Ücretsiz özel gün hediyeleri';

/// Ücretsiz hediyeler her zaman ayrı bölümde durur.
List<Hediye> bolumHediyeleri(List<Hediye> envanter, String bolum) => bolum == ucretsizBolumu
    ? envanter.where((h) => h.ucretsiz).toList()
    : envanter.where((h) => !h.ucretsiz && koleksiyonBolumleri[bolum]!.contains(h.kategori)).toList();

Hediye? etkinOlan(List<Hediye> susler, String kategori) {
  for (final h in susler) {
    if (h.etkin && h.kategori == kategori) return h;
  }
  return null;
}

const iller = [
  'Adana', 'Adıyaman', 'Afyonkarahisar', 'Ağrı', 'Aksaray', 'Amasya', 'Ankara', 'Antalya', 'Ardahan', 'Artvin',
  'Aydın', 'Balıkesir', 'Bartın', 'Batman', 'Bayburt', 'Bilecik', 'Bingöl', 'Bitlis', 'Bolu', 'Burdur', 'Bursa',
  'Çanakkale', 'Çankırı', 'Çorum', 'Denizli', 'Diyarbakır', 'Düzce', 'Edirne', 'Elazığ', 'Erzincan', 'Erzurum',
  'Eskişehir', 'Gaziantep', 'Giresun', 'Gümüşhane', 'Hakkari', 'Hatay', 'Iğdır', 'Isparta', 'İstanbul', 'İzmir',
  'Kahramanmaraş', 'Karabük', 'Karaman', 'Kars', 'Kastamonu', 'Kayseri', 'Kilis', 'Kırıkkale', 'Kırklareli',
  'Kırşehir', 'Kocaeli', 'Konya', 'Kütahya', 'Malatya', 'Manisa', 'Mardin', 'Mersin', 'Muğla', 'Muş', 'Nevşehir',
  'Niğde', 'Ordu', 'Osmaniye', 'Rize', 'Sakarya', 'Samsun', 'Şanlıurfa', 'Siirt', 'Sinop', 'Sivas', 'Şırnak',
  'Tekirdağ', 'Tokat', 'Trabzon', 'Tunceli', 'Uşak', 'Van', 'Yalova', 'Yozgat', 'Zonguldak',
];
