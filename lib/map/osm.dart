import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/geo.dart';
import '../core/metin.dart';
import '../core/tema.dart';
import '../routing/model.dart';

/// OpenStreetMap servisleri (Overpass ve Nominatim).

Future<List> _overpass(String sorgu) async {
  final r = await http.post(
    Uri.parse('https://overpass-api.de/api/interpreter'),
    headers: {'User-Agent': uygulamaKimligi},
    body: {'data': '[out:json][timeout:20];$sorgu'},
  ).timeout(const Duration(seconds: 25));
  if (r.statusCode != 200) {
    throw const Hata('Harita verisi alınamadı, biraz sonra tekrar dene.');
  }
  return (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['elements'] as List;
}

// Kutuyu dışa doğru yuvarlar; tam konum sorguda görünmesin.
String _kutu(LatLngBounds s) {
  String asagi(double v) => ((v * 100).floor() / 100).toStringAsFixed(2);
  String yukari(double v) => ((v * 100).ceil() / 100).toStringAsFixed(2);
  return '(${asagi(s.southwest.latitude)},${asagi(s.southwest.longitude)},'
      '${yukari(s.northeast.latitude)},${yukari(s.northeast.longitude)})';
}

Future<List<Nokta>> istasyonlariGetir(LatLngBounds s) async {
  final kutu = _kutu(s);
  final e = await _overpass('(node["amenity"="drinking_water"]$kutu;'
      'node["amenity"="bicycle_repair_station"]$kutu;);out body 200;');
  return [
    for (final n in e)
      _istasyon(n as Map),
  ];
}

Nokta _istasyon(Map n) {
  final etiket = (n['tags'] ?? {}) as Map;
  final tur = etiket['amenity'] == 'drinking_water' ? 'su' : 'tamir';
  return Nokta(
    'osm${n['id']}',
    tur,
    (etiket['name'] ?? noktaAdlari[tur]!) as String,
    LatLng((n['lat'] as num).toDouble(), (n['lon'] as num).toDouble()),
  );
}

/// Bir yaya geçidi: a'da inilir, b'den devam edilir (nokta geçitte a = b).
class GecitYeri {
  final LatLng a, b;
  GecitYeri(this.a, this.b);
}

LatLng _ll(Map m) =>
    LatLng((m['lat'] as num).toDouble(), (m['lon'] as num).toDouble());

Future<List<GecitYeri>> osmGecitleri(LatLng p, {int yaricap = 200}) async {
  final cevre = '(around:$yaricap,${p.latitude},${p.longitude})';
  final e = await _overpass('(node["highway"="crossing"]$cevre;'
      'way["footway"="crossing"]$cevre;);out geom 60;');
  final s = <GecitYeri>[];
  for (final n in e) {
    final m = n as Map;
    if (m['type'] == 'node') {
      s.add(GecitYeri(_ll(m), _ll(m)));
    } else {
      final g = m['geometry'] as List?;
      if (g != null && g.length > 1) {
        s.add(GecitYeri(_ll(g.first as Map), _ll(g.last as Map)));
      }
    }
  }
  return s;
}

/// Yaya köprüsü ve üst geçitler.
Future<List<List<LatLng>>> yayaKopruleri(LatLngBounds s) async {
  final e = await _overpass('way["bridge"]["bridge"!="no"]'
      '["highway"~"^(footway|steps|path|pedestrian)\$"]${_kutu(s)};out geom 150;');
  return [
    for (final w in e)
      if ((w as Map)['geometry'] is List)
        [for (final g in w['geometry'] as List) _ll(g as Map)]
  ];
}

class Yer {
  final String ad, adres;
  final LatLng konum;
  final Nokta? kayit; // kullanıcının kaydettiği noktaysa
  Yer(this.ad, this.konum, [this.adres = '', this.kayit]);
}

/// Kayıtlı noktalardan sorguyla eşleşenler, yakından uzağa.
List<Yer> kayitliYerler(String metin, List<Nokta> noktalar, LatLng? ben) {
  final bulunan = [
    for (final n in noktalar)
      if (eslesir('${n.ad} ${noktaAdlari[n.tur] ?? ''}', metin))
        Yer(n.ad, n.yer, 'Kayıtlı noktan', n)
  ];
  if (ben != null) {
    bulunan.sort(
        (a, b) => mesafe(ben, a.konum).compareTo(mesafe(ben, b.konum)));
  }
  return bulunan;
}

/// Kayıtlı noktalar her zaman en üstte; aynı yer ikinci kez gösterilmez.
List<Yer> kayitlilarOnce(List<Yer> kayitli, List<Yer> internet) => [
      ...kayitli,
      for (final y in internet)
        if (!kayitli.any((k) =>
            sade(k.ad) == sade(y.ad) && mesafe(k.konum, y.konum) < 150))
          y,
    ];

// Tam konum gitmesin: yaklaşık 1 km'ye yuvarlanır.
LatLng? _yuvarlak(LatLng? p) => p == null
    ? null
    : LatLng(double.parse(p.latitude.toStringAsFixed(2)),
        double.parse(p.longitude.toStringAsFixed(2)));

/// Yazarken öneri. Yalnızca Photon kullanılır: Nominatim'in kuralları
/// harf harf arama yapılmasına izin vermez.
Future<List<Yer>> oneriGetir(String metin, LatLng? yakin) async =>
    _sirala(await _photon(metin, _yuvarlak(yakin), adet: 8), yakin);

const _yakinMetre = 15000.0; // ilçe ölçeği
const _yakinDerece = 0.15;

/// Tam arama: kullanıcı klavyede "ara"ya basınca çağrılır.
/// Yakındaki sonuçlar en üstte, yakından uzağa dizilir.
Future<List<Yer>> yerAra(String metin, LatLng? yakin) async {
  final merkez = _yuvarlak(yakin);

  // Servislerden biri çalışmazsa diğerlerinin sonucu yine gösterilir.
  Future<List<Yer>?> dene(Future<List<Yer>> Function() istek) async {
    try {
      return await istek();
    } catch (_) {
      return null;
    }
  }

  final cevaplar = await Future.wait([
    if (merkez != null)
      dene(() => _photon(metin, merkez, yalnizYakin: true)),
    dene(() => _nominatim(metin, merkez)),
    dene(() => _photon(metin, merkez)),
  ]);
  if (cevaplar.every((c) => c == null)) {
    throw const Hata('Arama şu an yapılamıyor.');
  }
  return _sirala([for (final c in cevaplar) ...?c], yakin);
}

/// Photon: yarım ve hatalı yazımı da bulur.
Future<List<Yer>> _photon(String metin, LatLng? merkez,
    {bool yalnizYakin = false, int adet = 15}) async {
  final r = await http.get(
    Uri.https('photon.komoot.io', '/api/', {
      'q': metin,
      'limit': '$adet',
      if (merkez != null) ...{
        'lat': merkez.latitude.toStringAsFixed(2),
        'lon': merkez.longitude.toStringAsFixed(2),
        'location_bias_scale': '0.1',
      },
      if (merkez != null && yalnizYakin)
        'bbox': '${(merkez.longitude - _yakinDerece).toStringAsFixed(2)},'
            '${(merkez.latitude - _yakinDerece).toStringAsFixed(2)},'
            '${(merkez.longitude + _yakinDerece).toStringAsFixed(2)},'
            '${(merkez.latitude + _yakinDerece).toStringAsFixed(2)}',
    }),
    headers: {'User-Agent': uygulamaKimligi},
  ).timeout(const Duration(seconds: 10));
  if (r.statusCode != 200) throw const Hata('Arama şu an yapılamıyor.');
  final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
  final sonuc = <Yer>[];
  for (final f in j['features'] as List) {
    final m = f as Map;
    final o = m['properties'] as Map;
    final k = (m['geometry'] as Map)['coordinates'] as List;
    final sokak =
        [o['street'], o['housenumber']].whereType<String>().join(' ');
    final ad = (o['name'] as String?) ?? sokak;
    if (ad.isEmpty) continue;
    final adres = <String>{
      for (final a in const ['district', 'city', 'county', 'state'])
        if (o[a] is String && o[a] != ad) o[a] as String
    }.join(', ');
    sonuc.add(Yer(ad,
        LatLng((k[1] as num).toDouble(), (k[0] as num).toDouble()), adres));
  }
  return sonuc;
}

Future<List<Yer>> _nominatim(String metin, LatLng? merkez) async {
  final r = await http.get(
    Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': metin,
      'format': 'jsonv2',
      'limit': '10',
      'accept-language': 'tr',
      if (merkez != null)
        'viewbox': '${(merkez.longitude - _yakinDerece).toStringAsFixed(2)},'
            '${(merkez.latitude + _yakinDerece).toStringAsFixed(2)},'
            '${(merkez.longitude + _yakinDerece).toStringAsFixed(2)},'
            '${(merkez.latitude - _yakinDerece).toStringAsFixed(2)}',
    }),
    headers: {'User-Agent': uygulamaKimligi},
  ).timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw const Hata('Arama şu an yapılamıyor.');
  final sonuc = <Yer>[];
  for (final y in jsonDecode(utf8.decode(r.bodyBytes)) as List) {
    final m = y as Map;
    final parcalar = (m['display_name'] as String).split(', ');
    sonuc.add(Yer(
      parcalar.first,
      LatLng(double.parse(m['lat'] as String),
          double.parse(m['lon'] as String)),
      parcalar.skip(1).take(3).join(', '),
    ));
  }
  return sonuc;
}

/// Aynı yeri bir kez gösterir; yakındakileri öne alır.
List<Yer> _sirala(List<Yer> hepsi, LatLng? ben) {
  final tek = <Yer>[];
  for (final y in hepsi) {
    final ayni = tek.any((x) =>
        x.ad.toLowerCase() == y.ad.toLowerCase() &&
        mesafe(x.konum, y.konum) < 150);
    if (!ayni) tek.add(y);
  }
  if (ben == null) return tek.take(12).toList();
  final yakin = tek
      .where((y) => mesafe(ben, y.konum) <= _yakinMetre)
      .toList()
    ..sort((a, b) => mesafe(ben, a.konum).compareTo(mesafe(ben, b.konum)));
  final uzak = tek.where((y) => mesafe(ben, y.konum) > _yakinMetre);
  return [...yakin.take(10), ...uzak.take(6)];
}
