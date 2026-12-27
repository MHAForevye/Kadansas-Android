import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';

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
  final String ad;
  final LatLng konum;
  Yer(this.ad, this.konum);
}

/// Adres arama. Yalnızca kullanıcı "ara"ya basınca çağrılır.
Future<List<Yer>> yerAra(String metin, LatLng? yakin) async {
  final r = await http.get(
    Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': metin,
      'format': 'jsonv2',
      'limit': '6',
      'accept-language': 'tr',
      if (yakin != null)
        'viewbox': '${(yakin.longitude - 0.3).toStringAsFixed(1)},'
            '${(yakin.latitude + 0.3).toStringAsFixed(1)},'
            '${(yakin.longitude + 0.3).toStringAsFixed(1)},'
            '${(yakin.latitude - 0.3).toStringAsFixed(1)}',
    }),
    headers: {'User-Agent': uygulamaKimligi},
  ).timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw const Hata('Arama şu an yapılamıyor.');
  return [
    for (final y in jsonDecode(utf8.decode(r.bodyBytes)) as List)
      Yer(
        y['display_name'] as String,
        LatLng(double.parse(y['lat'] as String),
            double.parse(y['lon'] as String)),
      )
  ];
}
