import 'package:maplibre_gl/maplibre_gl.dart';

List<double> llJson(LatLng p) => [p.latitude, p.longitude];
LatLng llOku(dynamic v) =>
    LatLng((v[0] as num).toDouble(), (v[1] as num).toDouble());

const noktaAdlari = {
  'su': 'Su noktası',
  'tamir': 'Tamir noktası',
  'mola': 'Mola yeri',
  'manzara': 'Manzara',
  'kullanici': 'Kendi noktam',
};

/// Su, tamir, mola, manzara veya kullanıcı noktası.
class Nokta {
  final String id, tur, ad;
  final LatLng yer;
  Nokta(this.id, this.tur, this.ad, this.yer);
  Map<String, dynamic> toJson() =>
      {'id': id, 'tur': tur, 'ad': ad, 'yer': llJson(yer)};
  factory Nokta.fromJson(Map j) => Nokta(j['id'] as String, j['tur'] as String,
      j['ad'] as String, llOku(j['yer']));
}

class Talimat {
  final int sira; // çizgideki nokta numarası
  final String metin;
  final bool gecit, uDonus;
  Talimat(this.sira, this.metin, {this.gecit = false, this.uDonus = false});
  Map<String, dynamic> toJson() =>
      {'s': sira, 'm': metin, 'g': gecit, 'u': uDonus};
  factory Talimat.fromJson(Map j) => Talimat(j['s'] as int, j['m'] as String,
      gecit: j['g'] == true, uDonus: j['u'] == true);
}

class Rota {
  final String id, ad, etiket;
  final List<LatLng> cizgi;
  final List<Talimat> talimatlar;
  final double uzunluk, sure, tirmanis;
  final List<LatLng> hedefler; // başlangıç hariç duraklar ve varış
  final List<Nokta> istasyonlar;
  final List<String> uyarilar;

  Rota({
    required this.id,
    required this.ad,
    required this.cizgi,
    required this.talimatlar,
    required this.uzunluk,
    required this.sure,
    this.tirmanis = 0,
    required this.hedefler,
    this.istasyonlar = const [],
    this.etiket = '',
    this.uyarilar = const [],
  });

  Rota kopya({
    String? ad,
    String? etiket,
    List<LatLng>? hedefler,
    List<Nokta>? istasyonlar,
    List<String>? uyarilar,
  }) =>
      Rota(
        id: id,
        ad: ad ?? this.ad,
        cizgi: cizgi,
        talimatlar: talimatlar,
        uzunluk: uzunluk,
        sure: sure,
        tirmanis: tirmanis,
        hedefler: hedefler ?? this.hedefler,
        istasyonlar: istasyonlar ?? this.istasyonlar,
        etiket: etiket ?? this.etiket,
        uyarilar: uyarilar ?? this.uyarilar,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'ad': ad,
        'etiket': etiket,
        'cizgi': cizgi.map(llJson).toList(),
        'talimatlar': talimatlar.map((t) => t.toJson()).toList(),
        'uzunluk': uzunluk,
        'sure': sure,
        'tirmanis': tirmanis,
        'hedefler': hedefler.map(llJson).toList(),
        'istasyonlar': istasyonlar.map((n) => n.toJson()).toList(),
        'uyarilar': uyarilar,
      };

  factory Rota.fromJson(Map j) => Rota(
        id: j['id'] as String,
        ad: j['ad'] as String,
        etiket: (j['etiket'] ?? '') as String,
        cizgi: (j['cizgi'] as List).map(llOku).toList(),
        talimatlar: (j['talimatlar'] as List)
            .map((t) => Talimat.fromJson(t as Map))
            .toList(),
        uzunluk: (j['uzunluk'] as num).toDouble(),
        sure: (j['sure'] as num).toDouble(),
        tirmanis: ((j['tirmanis'] ?? 0) as num).toDouble(),
        hedefler: (j['hedefler'] as List).map(llOku).toList(),
        istasyonlar: ((j['istasyonlar'] ?? []) as List)
            .map((n) => Nokta.fromJson(n as Map))
            .toList(),
        uyarilar:
            ((j['uyarilar'] ?? []) as List).map((u) => u as String).toList(),
      );
}

String yeniKimlik() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
